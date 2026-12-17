class_name MatchManager
extends Node
## Adapts offline practice to the arena and HUD.

signal buy_menu_changed(open: bool)
signal match_ended(victory: bool)
signal summary_started

const Bloom := preload("res://scripts/frost_bloom.gd")
const Phase := RoundSimulation.Phase
const ROUND_END_TIME := RoundSimulation.SUMMARY_SECONDS
const BOT_SCENE := preload("res://scenes/bot.tscn")
const BOT_WEIGHTS := {&"rifle": 4.0, &"smg": 3.0, &"sniper": 2.0, &"m590": 1.0, &"m1887": 1.0, &"mag7": 1.0}

var sim := RoundSimulation.new()
var field_gear: FieldGear
var rules: PracticeRules:
	get: return sim.rules
var phase: int:
	get: return sim.phase
var round_no: int:
	get: return sim.round_no
var score: Array[int]:
	get: return sim.score
var player_coins: int:
	get: return sim.coins.get(0, 0)
var player_kills: int:
	get: return sim.stat(0, "kills")
var player_headshots: int:
	get: return sim.stat(0, "headshots")
var time_left: float:
	get: return float(sim.ticks_left) / RoundSimulation.HZ
var _owned: Array[StringName]:
	get: return sim.gear[RoundSimulation.HUMAN]
var _elapsed := 0.0
var _last_hit := {}
var _last_notice := ""

var _player: Player
var _level: Level
var _hud: HUD
var _bots_root: Node3D

func setup(player: Player, level: Level, hud: HUD, bots_root: Node3D) -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE       # the clock must stop while the game is paused
	_player = player
	_level = level
	_hud = hud
	_bots_root = bots_root
	field_gear = FieldGear.new()
	_bots_root.get_parent().add_child(field_gear)
	field_gear.setup(player)
	field_gear.changed.connect(hud.set_charges)
	player.died.connect(_on_player_died)
	player.weapons.body_blocked.connect(_on_body_blocked)
	_bind_actor(player)
	hud.buy_requested.connect(try_buy)
	hud.ready_requested.connect(ready_up)

# ------------------------------------------------------------------ match and round flow

func start_match() -> void:
	sim.start(Settings.practice)
	_elapsed = 0.0
	start_round()

func start_round() -> void:
	_clear_bots()
	_last_hit.clear()
	_last_notice = ""
	_hud.clear_feed()
	field_gear.active = false
	field_gear.reset(rules.grenades)
	_player.rules = rules
	_player.configure_view()
	_player.reset_for_round(_level.blue_spawns[0], 0.0)
	for slot in range(1, rules.blue_size):
		_spawn_bot(Bot.TEAM_BLUE, slot)
	for slot in rules.red_size:
		_spawn_bot(Bot.TEAM_RED, slot)
	_hud.set_round(round_no, rules.rounds_to_win)
	_hud.set_timer_text("BUY   %d" % rules.buy_time)
	_hud.set_match_score(score[0], score[1])
	_hud.set_coins(player_coins)
	_refresh_alive()
	_hud.show_message("ROUND %d" % round_no, 1.6)
	SFX.play(&"round_start", -6.0)
	open_buy_menu()

func ready_up() -> void:
	if phase == Phase.BUY:
		sim.ready_up()
		_begin_live()

func _begin_live() -> void:
	field_gear.active = true
	_player.frozen = false
	for b in _bots():
		b.frozen = false
	close_buy_menu()
	_hud.show_message("FIGHT!", 1.2, Color(1.0, 0.85, 0.3))
	SFX.play(&"round_live", -6.0)
	SFX.play(&"voice_live")

func _physics_process(delta: float) -> void:
	if phase in [Phase.IDLE, Phase.MATCH_END]:
		return
	_elapsed += delta
	const STEP := 1.0 / RoundSimulation.HZ
	while _elapsed >= STEP:
		_elapsed -= STEP
		_step()

func _step() -> void:
	var before := phase
	var seconds := ceili(time_left)
	var blue := 0
	var red := 0
	var blue_hp := 0.0
	var red_hp := 0.0
	if phase == Phase.LIVE:
		_update_spectate()
		_rescue_display()
		if _player.is_standing():
			blue = 1
			blue_hp = _player.hp()
		for bot in _bots():
			if not bot.is_standing():
				continue
			if bot.team == Bot.TEAM_BLUE:
				blue += 1
				blue_hp += bot.hp()
			else:
				red += 1
				red_hp += bot.hp()
	sim.tick(blue, red, blue_hp, red_hp)
	if before != phase:
		match phase:
			Phase.BUY: start_round()
			Phase.LIVE: _begin_live()
			Phase.ROUND_END: _end_round(sim.winner)
			Phase.MATCH_END: _end_match()
	elif phase in [Phase.BUY, Phase.LIVE] and seconds in [4, 3, 2] and ceili(time_left) < seconds:
		SFX.play(&"countdown", -7.0)
	var left := ceili(time_left)
	if phase == Phase.BUY:
		_hud.set_timer_text("BUY   %d" % left, left <= 3)
	elif phase == Phase.LIVE:
		_hud.set_timer_text("%d:%02d" % [left / 60, left % 60], left <= 15)

func _end_round(winner: int) -> void:
	field_gear.active = false
	_player.frozen = true
	for b in _bots():
		b.frozen = true
	_hud.set_match_score(score[0], score[1])
	_hud.set_coins(player_coins)
	_hud.set_rescue("", 0.0)
	_hud.show_round_report(winner, sim.report())
	summary_started.emit()
	if winner == Bot.TEAM_BLUE:
		SFX.play(&"round_win", -4.0)
		SFX.play(&"voice_win")
	elif winner == Bot.TEAM_RED:
		SFX.play(&"round_lose", -4.0)

func _end_match() -> void:
	var victory := score[0] > score[1]
	SFX.play(&"victory" if victory else &"defeat", -4.0)
	_hud.set_final_report(sim.report(true))
	_hud.show_match_end(victory, score[0], score[1], player_kills, player_headshots)
	match_ended.emit(victory)

# ------------------------------------------------------------------ buying

func open_buy_menu() -> void:
	if phase != Phase.BUY:
		return
	_hud.show_buy(player_coins, _owned, sim.rebuy_cost())
	buy_menu_changed.emit(true)

func close_buy_menu() -> void:
	_hud.hide_buy()
	buy_menu_changed.emit(false)

func toggle_buy_menu() -> void:
	if phase != Phase.BUY:
		return
	if _hud.is_buy_open():
		close_buy_menu()
	else:
		open_buy_menu()

## Player purchase. Returns false (and changes nothing) if it isn't allowed or affordable.
func try_buy(id: StringName) -> bool:
	if not sim.buy(RoundSimulation.HUMAN, id):
		return false
	var purchases: Array[StringName] = []
	if id == &"rebuy":
		purchases.assign(_owned)
	else:
		purchases.append(id)
	for item in purchases:
		if item == Catalog.ARMOR_ID:
			_player.add_armor(Catalog.ARMOR_POINTS)
		elif Catalog.GEAR.has(item):
			field_gear.add_charge(item)
		else:
			_player.weapons.set_loadout(Catalog.weapon(item))
	SFX.play(&"buy", -4.0)
	_hud.set_coins(player_coins)
	_hud.refresh_buy(player_coins, _owned)
	return true

func _spawn_bot(team: int, slot: int) -> void:
	var b := BOT_SCENE.instantiate() as Bot
	b.rules = rules
	b.team = team
	b.slot = slot
	b.bot_name = ("B%d" if team == Bot.TEAM_BLUE else "R%d") % (slot + 1)
	b.position = (_level.blue_spawns if team == Bot.TEAM_BLUE else _level.red_spawns)[slot]
	b.rotation.y = 0.0 if team == Bot.TEAM_BLUE else PI
	b.initial_state = Bot.State.SEARCH                # head for the middle and meet the other squad
	b.initial_goal = Vector3(randf_range(-7.0, 7.0), 0.0, randf_range(-4.0, 4.0))
	shop_for_bot(sim, b)
	_bots_root.add_child(b)
	_bind_actor(b)
	b.died.connect(_on_bot_died)

## Bots shop like players: a random affordable primary (weighted), then armor if they can.
static func shop_for_bot(simulation: RoundSimulation, b: Bot) -> void:
	var key := RoundSimulation.actor_id(b.team, b.slot)
	var coins := simulation.coins[key]
	var affordable: Array[StringName] = []
	var total := 0.0
	for id in Catalog.WEAPON_IDS:
		if Catalog.price(id) <= coins:
			affordable.append(id)
			total += BOT_WEIGHTS[id]
	var pick: StringName = Catalog.SIDEARM_ID
	if not affordable.is_empty():
		var roll := randf() * total
		for id in affordable:
			roll -= BOT_WEIGHTS[id]
			if roll <= 0.0:
				pick = id
				break
		if pick == Catalog.SIDEARM_ID:
			pick = affordable[-1]
		simulation.buy(key, pick)
	if randf() < 0.7 and simulation.buy(key, Catalog.ARMOR_ID):
		b.armor = Catalog.ARMOR_POINTS
	b.weapon_id = pick

# ------------------------------------------------------------------ events

func _bind_actor(actor: Combatant) -> void:
	actor.in_match = true
	actor.hurt.connect(_on_hurt.bind(actor))
	actor.revived.connect(_on_revive.bind(actor))

func _id(actor: Combatant) -> int:
	if actor == _player:
		return RoundSimulation.HUMAN
	return RoundSimulation.actor_id(actor.team, actor.slot) if actor is Bot else -1

func _name_of(actor: Combatant) -> String:
	return actor.bot_name if actor is Bot else "You"

func _on_body_blocked() -> void:
	_hud.show_message("BODY – NO DAMAGE", 0.65, HUD.GOLD)

func _on_hurt(attacker: Combatant, amount: float, head: bool, down: bool, source: StringName, victim: Combatant) -> void:
	if phase != Phase.LIVE or not is_instance_valid(attacker):
		return
	var actor := _id(attacker)
	var target := _id(victim)
	var gun := &""
	if source != &"grenade":
		gun = _player.weapons.current().id if attacker == _player else attacker.weapon_id
	var weapon := Catalog.weapon(gun).display_name if gun != &"" else "Grenade"
	# Only a finishing hit can replace the downer's credit for a later bleed-out.
	if down or not victim.knocked:
		_last_hit[target] = {"id": actor, "name": _name_of(attacker), "weapon": weapon, "gun": gun, "amount": ceili(amount), "head": head}
	sim.record_damage(actor, target, amount, down)
	if attacker == _player and attacker.team != victim.team:
		_hud.show_damage(ceili(amount), head)
		_hud.frost_hit(gun, Settings.evo_level(gun))
	if down:
		SFX.play_3d(&"knock", victim.global_position)
		if victim.team == _player.team:
			SFX.play(&"voice_down")
		_hud.add_feed("%s   /   DOWN" % _name_of(victim), HUD.BLUE if victim.team == 0 else HUD.RED)
		_refresh_alive()

func _on_revive(_helper: Combatant, target: Combatant) -> void:
	_last_hit.erase(_id(target))
	SFX.play_3d(&"revive", target.global_position)
	if target.team == _player.team:
		SFX.play(&"voice_revive")
	_hud.add_feed("%s   /   REVIVED" % _name_of(target), HUD.BLUE if target.team == 0 else HUD.RED)
	_refresh_alive()

func _rescue_display() -> void:
	var text := ""
	var progress := 0.0
	if _player.knocked:
		text = "DOWN   /   %ds" % ceili(_player.bleed_left)
		progress = _player.bleed_left / Combatant.BLEED_SECONDS
	elif _player.is_standing():
		if is_instance_valid(_player.revive_target):
			text = "REVIVING   /   " + _name_of(_player.revive_target)
			progress = _player.revive_progress
		else:
			var ally := _player.nearest_downed_ally()
			if ally:
				text = "HOLD E   /   REVIVE " + _name_of(ally)
	if text != _last_notice or not text.is_empty():
		_hud.set_rescue(text, progress)
		_last_notice = text

func _elimination(victim: Combatant, head: bool, killer: Combatant) -> void:
	var target := _id(victim)
	if _last_hit.has(target):
		var hit: Dictionary = _last_hit[target]
		var actor: int = hit.id
		if not is_instance_valid(killer):
			head = hit.head
		sim.record_kill(actor, target, head)
		var color := HUD.GOLD if actor == 0 else (HUD.BLUE if actor < 4 else HUD.RED)
		var local_kill := actor == 0 and victim.team != _player.team
		var last := local_kill and not _bots().any(func(bot): return bot.team == victim.team and bot.is_standing())
		var level := Settings.evo_level(hit.gun) if actor == 0 else 0
		if local_kill and level > 0:
			Bloom.spawn(self, victim.global_position, Settings.Evo.accent(hit.gun), last)
		_hud.add_elimination(hit.name, _name_of(victim), hit.weapon, head, color, hit.gun, level, local_kill, last)
		if victim == _player:
			_hud.show_recap("%s   /   %s   /   %d DMG%s" % [hit.name, hit.weapon, hit.amount, "   HEADSHOT" if head else ""])
		_hud.set_coins(player_coins)
	_refresh_alive()

func _on_bot_died(bot: Bot, head: bool, killer: Combatant) -> void:
	_elimination(bot, head, killer)

func _on_player_died(killer: Combatant) -> void:
	_elimination(_player, _player.last_head, killer)
	_hud.show_message("YOU DIED", 2.0, HUD.RED)

## While dead, ride along with a living teammate until the round ends.
func _update_spectate() -> void:
	if not _player.dead:
		return
	var current: Variant = _player.spectate_target          # dead bots free themselves after a few seconds
	if is_instance_valid(current) and (current as Bot).is_standing():
		return
	_player.spectate_target = null
	for b in _bots():
		if b.team == Bot.TEAM_BLUE and b.is_standing():
			_player.spectate_target = b
			return

# ------------------------------------------------------------------ helpers

func _bots() -> Array[Bot]:
	var out: Array[Bot] = []
	for c in _bots_root.get_children():
		var b := c as Bot
		if b != null and not b.is_queued_for_deletion() and b.is_alive():
			out.append(b)
	return out

func _clear_bots() -> void:
	for c in _bots_root.get_children():
		c.remove_from_group("combatants")             # leave the groups now, not at end of frame
		c.remove_from_group("bots")
		c.queue_free()

func _refresh_alive() -> void:
	var alive := [int(_player.is_standing()), 0]
	for bot in _bots():
		alive[bot.team] += int(bot.is_standing())
	_hud.set_alive(alive[0], alive[1])
