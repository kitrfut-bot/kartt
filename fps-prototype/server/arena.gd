extends Node3D
## One authority per room, under its own World3D. Clients send buttons, never results.

signal snapshot(state: Dictionary)
signal effect(event: Dictionary)
signal finished

const Human := preload("res://server/server_actor.gd")
const Phase := RoundSimulation.Phase
const SNAPSHOT_HZ := 15
var sim := RoundSimulation.new()
var level := Level.new()
var _actors := {}
var _empty_slots := {}
var _fill := false
var _names := {}
var _finishes := {}
var _credit := {}
var _peers := {}
var _humans := {}
var _ready_buy := {}
var _round_root: Node3D
var _clock := 0.0
var _network_clock := 0.0
var _generation := 0
var _sent_end := false

func setup(rules: PracticeRules, fill: bool, players: Array) -> void:
	_fill = fill
	var counts := [0, 0]
	for member in players:
		var team := int(member.team)
		var k := RoundSimulation.actor_id(team, counts[team])
		counts[team] += 1
		_peers[int(member.id)] = k
		_names[k] = member.name
		_finishes[k] = member.get("evo", {})
	level.map_id = rules.map_id
	level.simulation_only = true
	add_child(level)
	sim.start(rules)
	_spawn_round()

func _spawn_round() -> void:
	_generation += 1
	_ready_buy.clear()
	_credit.clear()
	_actors.clear()
	_humans.clear()
	if _round_root:
		remove_child(_round_root)
		_round_root.queue_free()
	_round_root = Node3D.new()
	add_child(_round_root)
	for k in sim.coins:
		if _empty_slots.has(k):
			_actors[k] = null
			continue
		var team := int(k >= RoundSimulation.SLOTS)
		var slot := k % RoundSimulation.SLOTS
		var point: Vector3 = (level.blue_spawns if team == 0 else level.red_spawns)[slot]
		var actor: Combatant
		if k in _peers.values():
			var controller := Human.new()
			_humans[k] = controller
			controller.spawn(_round_root, sim.rules, team, point)
			var body := controller.body
			actor = body
			body.weapons.shot_fired.connect(func(origin, radius): Bot.alert_bots(body, origin, radius))
			body.weapons.traced.connect(_shot.bind(k))
			body.died.connect(_player_died.bind(body, k))
			controller.gear.launched.connect(_launched.bind(k))
			controller.gear.blasted.connect(_blast)
		else:
			var bot: Bot = MatchManager.BOT_SCENE.instantiate()
			bot.rules = sim.rules
			bot.in_match = true
			bot.team = team
			bot.slot = slot
			bot.bot_name = "BOT %s%d" % ["B" if team == 0 else "R", slot + 1]
			_names[k] = bot.bot_name
			bot.position = point
			bot.rotation.y = 0.0 if team == 0 else PI
			bot.initial_state = Bot.State.SEARCH
			bot.initial_goal = Vector3(randf_range(-7, 7), 0, randf_range(-4, 4))
			MatchManager.shop_for_bot(sim, bot)
			_round_root.add_child(bot)
			bot.died.connect(_bot_died.bind(k))
			bot.fired.connect(_shot.bind(k))
			actor = bot
		_actors[k] = actor
		actor.set_meta("slot_id", k)
		actor.hurt.connect(_hurt.bind(k))
		actor.revived.connect(_revived.bind(k))

## A temporary disconnect keeps its seat. Only explicit leave or grace expiry reaches here.
func retire(id: int) -> void:
	if not _peers.has(id):
		return
	var k: int = _peers[id]
	_peers.erase(id)
	_ready_buy.erase(k)
	_humans.erase(k)
	_finishes.erase(k)
	var body: Player = _actors[k]
	body.dead = true
	body.health = 0
	body.collision_layer = 0
	body.get_node("HitHead").collision_layer = 0
	body.get_node("HitBody").collision_layer = 0
	if not _fill:
		_empty_slots[k] = true
		var team := int(k >= RoundSimulation.SLOTS)
		if not _peers.values().any(func(other): return int(other >= RoundSimulation.SLOTS) == team):
			sim.winner = 1 - team
			sim.score[sim.winner] = sim.rules.rounds_to_win
			sim.phase = Phase.MATCH_END
			_update_phase()
			return
	if sim.phase == Phase.BUY and _ready_buy.size() == _humans.size():
		sim.ready_up()
		_update_phase()

func accept_frame(id: int, frame: Dictionary) -> void:
	if not _peers.has(id) or sim.phase not in [Phase.LIVE, Phase.BUY]:
		return
	var k: int = _peers[id]
	var actor: Human = _humans[k]
	if sim.phase == Phase.LIVE:
		actor.accept(frame)
	elif frame.get("buy") is String and frame.buy.length() <= 16 and not _ready_buy.has(k):
		var item := StringName(frame.buy)
		if sim.buy(k, item):
			for purchased in (sim.gear[k] if item == &"rebuy" else [item]):
				actor.equip(purchased)
	elif frame.get("ready") is bool and frame.ready:
		_ready_buy[k] = true
		if _ready_buy.size() == _humans.size():
			sim.ready_up()
			_update_phase()

func _physics_process(dt: float) -> void:
	if sim.phase == Phase.IDLE or _sent_end:
		return
	if sim.phase == Phase.LIVE:
		for human in _humans.values():
			human.tick(dt)
	_clock += dt
	while _clock >= 1.0 / RoundSimulation.HZ:
		_clock -= 1.0 / RoundSimulation.HZ
		var counts := [0, 0]
		var hp := [0.0, 0.0]
		for actor in _actors.values():
			if is_instance_valid(actor) and actor.is_standing():
				counts[actor.team] += 1
				hp[actor.team] += actor.hp()
		var before := sim.phase
		sim.tick(counts[0], counts[1], hp[0], hp[1])
		if sim.phase != before:
			_update_phase()
	_network_clock += dt
	if _network_clock >= 1.0 / SNAPSHOT_HZ or sim.phase == Phase.MATCH_END:
		_network_clock = fmod(_network_clock, 1.0 / SNAPSHOT_HZ)
		snapshot.emit(state())
		if sim.phase == Phase.MATCH_END:
			_sent_end = true
			finished.emit()

func _update_phase() -> void:
	if sim.phase == Phase.BUY:
		_spawn_round()
	for actor in _actors.values():
		if is_instance_valid(actor):
			actor.frozen = sim.phase != Phase.LIVE
	for human in _humans.values():
		human.gear.active = sim.phase == Phase.LIVE
		if not human.gear.active:
			human.body.heal_progress = 0.0
	_network_clock = 1.0 / SNAPSHOT_HZ

func _shot(point: Vector3, key: int) -> void:
	effect.emit({"type":"shot", "key":key, "end":_vec(point)})

func _launched(id: int, origin: Vector3, velocity: Vector3, fuse: float, key: int) -> void:
	effect.emit({"type":"throw", "key":key, "id":id, "p":_vec(origin), "v":_vec(velocity), "time":fuse})

func _blast(id: int, center: Vector3) -> void:
	effect.emit({"type":"blast", "id":id, "p":_vec(center)})

func _hurt(attacker: Combatant, amount: float, head: bool, down: bool, source: StringName, key: int) -> void:
	var by := _key(attacker)
	var gun := &""
	if source == &"bullet" and is_instance_valid(attacker):
		gun = attacker.weapons.current().id if attacker is Player else attacker.weapon_id
	var level: int = _finishes.get(by, {}).get(gun, 0)
	# A bleed-out keeps the finish used for the knock, even after switching.
	if down or not _actors[key].knocked:
		_credit[key] = {"gun":gun, "evo":level}
	sim.record_damage(by, key, amount, down)
	effect.emit({"type":"hit", "key":key, "by":by, "amount":ceili(amount), "head":head, "down":down,
		"gun":gun, "evo":level})

func _revived(helper: Combatant, key: int) -> void:
	_credit.erase(key)
	effect.emit({"type":"revived", "key":key, "by":_key(helper)})

func _player_died(killer: Combatant, body: Player, key: int) -> void:
	_bot_died(body, body.last_head, killer, key)

func _bot_died(actor: Combatant, head: bool, killer: Combatant, key: int) -> void:
	var by := _key(killer)
	sim.record_kill(by, key, head)
	var credit: Dictionary = _credit.get(key, {})
	var last := not _actors.values().any(func(other):
		return is_instance_valid(other) and other.team == actor.team and other.is_standing())
	effect.emit({"type":"death", "key":key, "by":by, "head":head, "last":last, "point":_vec(actor.global_position),
		"gun":credit.get("gun", &""), "evo":credit.get("evo", 0)})

static func _key(actor: Combatant) -> int:
	return actor.get_meta("slot_id", -1) if is_instance_valid(actor) else -1

static func _vec(v: Vector3) -> Array:
	return [snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)]

func state() -> Dictionary:
	var rows := []
	var flights := []
	for k in sim.coins:
		var a: Combatant = _actors[k] if is_instance_valid(_actors[k]) else null
		var alive := a != null and a.is_alive()
		var row := {"k":k, "peer":_peers.find_key(k) if _humans.has(k) else -1, "name":_names[k],
			"p":_vec(a.position if a else Vector3.ZERO), "yaw":a.rotation.y if a else 0.0,
			"v":_vec(a.velocity if alive else Vector3.ZERO), "hp":a.health if alive else 0,
			"vest":a.armor if alive else 0, "down":alive and a.knocked,
			"revive":a.revive_progress if alive else 0, "target":_key(a.revive_target) if alive else -1}
		if _humans.has(k):
			var c: Human = _humans[k]
			var w := c.body.weapons
			row.merge({"ack":c.ack, "view_yaw":c.body._yaw, "pitch":c.body._pitch,
				"stance":c.body.stance, "lean":c.body.lean_amount, "vault":c.body.vault_progress,
				"weapon":str(w.current().id), "evo":_finishes[k].get(w.current().id, 0), "ads":w.ads_amount,
				"unarmed":w.unarmed, "medkits":c.body.medkits, "heal":c.body.heal_progress,
				"mag":w.mag(), "reserve":w.reserve(), "reload":w._reload_left if w.is_reloading() else 0,
				"bleed":a.bleed_left, "coins":sim.coins[k], "gear":sim.gear[k], "grenades":c.gear.grenades,
				"ready":_ready_buy.has(k), "rebuy":sim.rebuy_cost(k), "kills":sim.stat(k, "kills"),
				"heads":sim.stat(k, "headshots")})
			for orb in c.gear._orbs:
				flights.append([orb.id, _vec(orb.point), _vec(orb.travel), orb.remaining])
		elif a is Bot:
			row.weapon = str(a.weapon_id)
			row.reload = a._reload_left
		rows.append(row)
	var data := {"phase":sim.phase, "round":sim.round_no, "generation":_generation, "score":sim.score,
		"winner":sim.winner, "left":sim.ticks_left, "actors":rows, "flights":flights}
	if sim.phase in [Phase.ROUND_END, Phase.MATCH_END]:
		var report := sim.report(sim.phase == Phase.MATCH_END)
		for i in report.size():
			report[i].name = _names[sim.coins.keys()[i]]
		data.report = report
	return data
