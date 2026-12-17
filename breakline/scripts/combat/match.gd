extends Node

signal updated(state: Dictionary)
signal effect(event: Dictionary)
signal finished(winner: int)
signal rejected(id: String, message: String)

const Space := preload("res://scripts/combat/combat_space.gd")
const Fighter := preload("res://scripts/combat/fighter.gd")
const ServerPlayer := preload("res://scenes/players/server_player.tscn")
const Catalog := preload("res://scripts/weapons/catalog.gd")
const Weapon := preload("res://scripts/weapons/weapon.gd")
const BUY_SECONDS := 10.0
const LIVE_SECONDS := 90.0
const RESULT_SECONDS := 4.0
const FINAL_SECONDS := 5.0
const SNAPSHOT_PERIOD := 1.0 / 20.0
const REVIVE_RANGE := 2.5

var world := Space.new()
var settings: Dictionary
var fighters := {}
var phase := ""
var remaining := 0.0
var round_number := 0
var score := [0, 0]
var winner := -1
var _until_snapshot := SNAPSHOT_PERIOD

func setup(rules: Dictionary, players: Array) -> void:
	settings = rules.duplicate()
	add_child(world)
	world.setup(settings.map)
	for player in players:
		var fighter: Fighter = ServerPlayer.instantiate()
		world.add_child(fighter)
		fighter.setup(player, settings)
		fighters[fighter.id] = fighter
	_begin_round()
	_publish()

func frame(id: String, data: Dictionary) -> void:
	if not fighters.has(id) or phase not in ["buy", "live"]:
		return
	var fighter: Fighter = fighters[id]
	if fighter.online and fighter.status != "out":
		fighter.accept(data, phase == "live")

func command(id: String, op: String, data: Dictionary) -> void:
	if not fighters.has(id):
		return
	var fighter: Fighter = fighters[id]
	if not fighter.online or fighter.status != "up" or phase not in ["buy", "live"]:
		rejected.emit(id, "Cannot change equipment now.")
		return
	var code = data.get("id")
	if not code is String or Catalog.get_weapon(code) == null:
		rejected.emit(id, "Unknown weapon.")
		return
	var weapon: Weapon = Catalog.get_weapon(code)
	match op:
		"match_buy":
			if phase != "buy":
				rejected.emit(id, "The shop is closed.")
			elif fighter.stock.has(code):
				rejected.emit(id, "Already in your loadout.")
			elif fighter.coins < weapon.cost:
				rejected.emit(id, "Not enough match coins.")
			else:
				fighter.coins -= weapon.cost
				fighter.acquire(code)
		"switch":
			if not fighter.stock.has(code):
				rejected.emit(id, "Weapon not in your loadout.")
			elif fighter.weapon != weapon:
				_interrupt(fighter)
				fighter.weapon = weapon
				fighter.bloom = 0.0
				fighter.reload_left = 0.0
				if phase == "live":
					fighter.delay = maxf(fighter.delay, 0.25)
		_:
			rejected.emit(id, "Unknown match action.")

func set_online(id: String, online: bool) -> void:
	if fighters.has(id):
		var fighter: Fighter = fighters[id]
		fighter.online = online
		fighter.clear_input()
		if not online and not fighter.revive_target.is_empty():
			_interrupt(fighter)

func remove_player(id: String) -> void:
	if not fighters.has(id):
		return
	var fighter: Fighter = fighters[id]
	_interrupt(fighter)
	fighters.erase(id)
	fighter.queue_free()
	if phase == "final":
		return
	for other: Fighter in fighters.values():
		if other.team == fighter.team:
			return
	_end_round(1 - fighter.team if not fighters.is_empty() else -1, true)

func _begin_round() -> void:
	round_number += 1
	winner = -1
	phase = "buy"
	remaining = BUY_SECONDS
	world.clear_equipment()
	var slots := [0, 0]
	for fighter: Fighter in fighters.values():
		var spawn: Vector3 = world.arena.spawn_point(fighter.team, slots[fighter.team])
		slots[fighter.team] += 1
		fighter.respawn(spawn, settings)

func _physics_process(delta: float) -> void:
	if phase.is_empty():
		return
	var previous := phase
	remaining = maxf(0.0, remaining - delta)
	match phase:
		"buy":
			for fighter: Fighter in fighters.values():
				fighter.tick(delta)
			if remaining == 0.0:
				phase = "live"
				remaining = LIVE_SECONDS
		"live":
			_simulate(delta)
		"result":
			if remaining == 0.0:
				_begin_round()
		"final":
			if remaining == 0.0:
				set_physics_process(false)
				finished.emit(winner)
				return
	_until_snapshot = 0.0 if phase != previous else _until_snapshot - delta
	if _until_snapshot <= 0.000001:
		_until_snapshot += SNAPSHOT_PERIOD
		_publish()

func _publish() -> void:
	var players := {}
	for fighter: Fighter in fighters.values():
		players[fighter.id] = fighter.snapshot()
	updated.emit({
		"phase": phase, "time": remaining, "round": round_number, "score": score.duplicate(),
		"winner": winner, "players": players, "walls": world.walls(), "grenades": world.grenades(),
	})

func _simulate(delta: float) -> void:
	var roster := fighters.values()
	# Update every body before tracing shots for this tick.
	for fighter: Fighter in roster:
		if fighter.status == "out":
			continue
		if fighter.tick(delta):
			effect.emit({"type": "jump", "id": fighter.id, "pos": fighter.position})
		if fighter.status == "down":
			fighter.bleed -= delta
		if fighter.position.y < -8.0 or (fighter.status == "down" and fighter.bleed <= 0.0):
			_eliminate(fighter, fighter.knocked_by, false, 0)
	for item in world.advance(delta):
		_explode(item)
	# Resolve simultaneous shots together rather than favoring roster order.
	var shots := []
	for fighter: Fighter in roster:
		if fighter.status == "up" and fighter.online:
			_act(fighter, shots)
	for shot in shots:
		for target in shot.impacts:
			if fighters[target].status != "out":
				var impact: Dictionary = shot.impacts[target]
				_damage(shot.id, fighters[target], impact.damage, impact.head, impact.pos)
	for fighter: Fighter in roster:
		if fighter.status == "up" and fighter.online:
			_try_revive(fighter, delta)
		fighter.consume_actions()
	_check_round()

func _act(fighter: Fighter, shots: Array) -> void:
	if fighter.reload_left > 0.0:
		return
	var gun := fighter.weapon
	var clip: Dictionary = fighter.stock[gun.id]
	if fighter.reload_pressed and clip.ammo < gun.magazine and clip.reserve != 0:
		_reload(fighter)
		return
	if fighter.delay > 0.0:
		return
	if fighter.wall and fighter.walls != 0:
		if world.deploy(fighter):
			if fighter.walls > 0:
				fighter.walls -= 1
			fighter.delay = 0.85
			effect.emit({"type": "wall", "id": fighter.id, "pos": world.barriers.back().pos})
		return
	if fighter.grenade and fighter.grenades != 0:
		if fighter.grenades > 0:
			fighter.grenades -= 1
		world.throw_grenade(fighter)
		fighter.delay = 0.9
		effect.emit({"type": "grenade", "id": fighter.id, "pos": fighter.eye()})
		return
	if not fighter.firing:
		return
	if clip.ammo == 0:
		if clip.reserve != 0:
			_reload(fighter)
		return
	clip.ammo -= 1
	fighter.delay += gun.interval
	var shot := world.shoot(fighter, settings.head_only)
	shot.id = fighter.id
	shots.append(shot)
	fighter.bloom = minf(gun.recoil * 2.0, fighter.bloom + gun.recoil)
	effect.emit({
		"type": "shot", "id": fighter.id, "pos": fighter.eye(), "weapon": gun.id, "end": shot.end,
	})

func _reload(fighter: Fighter) -> void:
	fighter.reload_left = fighter.weapon.reload_time
	effect.emit({"type": "reload", "id": fighter.id, "weapon": fighter.weapon.id, "pos": fighter.eye()})

func _explode(item: Dictionary) -> void:
	effect.emit({"type": "explosion", "id": item.id, "pos": item.pos})
	if settings.head_only or not fighters.has(item.id):
		return
	for target: Fighter in fighters.values():
		if target.status == "out" or target.team == fighters[item.id].team:
			continue
		var center := target.position.lerp(target.eye(), 0.55)
		var distance := center.distance_to(item.pos)
		if distance < 6.5 and world.visible_between(item.pos, center):
			_damage(item.id, target, ceili(145.0 * (1.0 - distance / 6.5)), false, center)

func _damage(source: String, target: Fighter, amount: int, head: bool, point: Vector3) -> void:
	_interrupt(target)
	target.hurt_delay = 0.45
	var damage := mini(target.hp, amount)
	target.hp -= damage
	effect.emit({
		"type": "hit", "id": source, "target": target.id, "damage": damage, "head": head, "pos": point,
	})
	if target.hp > 0:
		return
	if target.status == "up":
		for ally: Fighter in fighters.values():
			if ally != target and ally.team == target.team and ally.status == "up":
				target.knock(source)
				effect.emit({
					"type": "knock", "id": source, "target": target.id,
					"damage": damage, "head": head, "pos": point,
				})
				return
	_eliminate(target, source, head, damage)

func _eliminate(target: Fighter, source: String, head: bool, damage: int) -> void:
	_interrupt(target)
	target.eliminate()
	if fighters.has(source):
		fighters[source].kills += 1
		fighters[source].coins += 200
	effect.emit({
		"type": "kill", "id": source, "target": target.id,
		"damage": damage, "head": head, "pos": target.eye(),
	})

func _interrupt(fighter: Fighter) -> void:
	var partner := fighter.revive_target if fighter.status == "up" else fighter.reviver
	if fighters.has(partner):
		fighters[partner].progress = 0.0
		fighters[partner].revive_target = ""
		fighters[partner].reviver = ""
	fighter.progress = 0.0
	fighter.revive_target = ""
	fighter.reviver = ""

func _try_revive(helper: Fighter, delta: float) -> void:
	if not helper.helping or helper.firing or helper.jump or helper.delay > 0.0 \
			or helper.hurt_delay > 0.0 or helper.reload_left > 0.0:
		if not helper.revive_target.is_empty():
			_interrupt(helper)
		return
	var target: Fighter
	var nearest := REVIVE_RANGE
	for ally: Fighter in fighters.values():
		if ally.team != helper.team or ally.status != "down" or ally.hurt_delay > 0.0:
			continue
		if not ally.reviver.is_empty() and ally.reviver != helper.id:
			continue
		var distance := helper.position.distance_to(ally.position)
		if distance <= nearest and world.visible_between(helper.eye(), ally.eye()):
			target = ally
			nearest = distance
	if target == null or target.id != helper.revive_target:
		_interrupt(helper)
	if target == null:
		return
	helper.revive_target = target.id
	target.reviver = helper.id
	helper.progress = minf(1.0, helper.progress + delta / settings.revive)
	target.progress = helper.progress
	if helper.progress >= 1.0:
		_interrupt(helper)
		target.recover()
		effect.emit({"type": "revive", "id": helper.id, "target": target.id, "pos": target.eye()})

func _check_round() -> void:
	# On timeout compare standing players first, then their remaining health.
	var strength := [0, 0]
	for fighter: Fighter in fighters.values():
		if fighter.status == "up":
			strength[fighter.team] += 1000 + fighter.hp
	if strength[0] > 0 and strength[1] > 0 and remaining > 0.0:
		return
	for fighter: Fighter in fighters.values():
		if fighter.status == "down" and strength[fighter.team] == 0:
			_eliminate(fighter, fighter.knocked_by, false, 0)
	_end_round(_leader(strength))

func _leader(values: Array) -> int:
	if values[0] == values[1]:
		return -1
	return 0 if values[0] > values[1] else 1

func _end_round(result: int, forfeit := false) -> void:
	winner = result
	if result >= 0 and phase != "result":
		score[result] += 1
	for fighter: Fighter in fighters.values():
		_interrupt(fighter)
		fighter.clear_input()
		if phase != "result":
			fighter.coins += 500 if fighter.team == result else 300
	if forfeit or round_number >= settings.rounds or absi(score[0] - score[1]) > settings.rounds - round_number:
		phase = "final"
		remaining = FINAL_SECONDS
		if not forfeit:
			winner = _leader(score)
	else:
		phase = "result"
		remaining = RESULT_SECONDS
