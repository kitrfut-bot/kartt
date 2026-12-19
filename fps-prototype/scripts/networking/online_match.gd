extends MatchManager
## Mirror server snapshots onto the existing arena HUD and predicted local controller.

const Remote := preload("res://scripts/networking/remote_actor.gd")
var _local := -1
var _side := 0
var _generation := -1
var _remote := {}
var _names := {}
var _locked := false
var _rebuy := -1
var _inputs := {}
var _last_send := 0.0
var _seq := 0
var _stance_seq := 0
var _history := {}
var _waiting := true

func setup(player: Player, level: Level, hud: HUD, bots_root: Node3D) -> void:
	super.setup(player, level, hud, bots_root)
	for member in Net.room.get("players", []):
		if int(member.id) == Net.player_id:
			player.team = int(member.team)
	player.replica = true

func start_match() -> void:
	Net.snapshot.connect(_snapshot)
	Net.effect.connect(_effect)
	Net.notice.connect(_notice)
	Net.closed.connect(_closed)
	sim.start(Net.match_info.rules)
	sim.phase = Phase.IDLE
	field_gear.replica = true
	_player.frozen = true
	_player.rules = rules
	_player.configure_view()
	_hud.online_controls()
	_hud.show_message("SYNCHRONIZING", 3)

func _notice(message: String) -> void:
	_hud.show_message(message, 4, HUD.GOLD)

func _closed() -> void:
	if phase != Phase.MATCH_END:
		_hud.lobby_requested.emit()

func _physics_process(dt: float) -> void:
	if phase != Phase.LIVE or _waiting:
		return
	for key in ["fire", "jump", "crouch", "prone", "reload", "grenade", "medkit"]:
		if Input.is_action_just_pressed(key):
			_inputs["tap_" + key] = true
	_last_send += dt
	if _last_send < 1.0 / 30.0 and _inputs.is_empty():
		return
	_last_send = 0.0
	var move := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var w := _player.weapons
	var yaw := wrapf(_player._yaw, -PI, PI)
	var angles := Vector3(_player._pitch, yaw, 0.0)
	# Free look, including its return animation, never steers a server shot.
	if _player._free_offset.is_zero_approx():
		var view := _player.camera_rig.global_basis
		if _player.third_person and not field_gear.cooking:
			view = w._aim_basis(_player.aim_point(true), w.current().weapon_range)
		angles = view.get_euler()
	_seq += 1
	if _inputs.has("tap_crouch") or _inputs.has("tap_prone") or _inputs.has("tap_jump"):
		_stance_seq = _seq
	_history[_seq] = _player.position
	_history.erase(_seq - 60)
	_inputs.merge({"seq":_seq, "x":move.x, "z":move.y, "yaw":yaw,
		"look":angles.y, "pitch":angles.x, "weapon":w.requested_slot()})
	for key in ["sprint", "lean_left", "lean_right", "fire", "aim", "revive", "grenade"]:
		_inputs[key] = Input.is_action_pressed(key)
	Net.send_frame(_inputs)
	_inputs = {}

func ready_up() -> void:
	if phase == Phase.BUY:
		Net.send_frame({"ready":true})
		_locked = true
		close_buy_menu()
		_hud.show_message("WAITING FOR SQUADS", 1.4)

func open_buy_menu() -> void:
	if phase == Phase.BUY and not _locked:
		_hud.show_buy(player_coins, _owned, _rebuy)
		buy_menu_changed.emit(true)

func try_buy(id: StringName) -> bool:
	if phase != Phase.BUY or _locked:
		return false
	Net.send_frame({"buy":str(id)})
	return true

func _snapshot(data: Dictionary) -> void:
	if phase == Phase.MATCH_END:
		return
	var local: Dictionary
	for row in data.actors:
		_names[int(row.k)] = row.name
		if int(row.peer) == Net.player_id:
			local = row
	if local.is_empty():
		return
	_waiting = false
	_local = int(local.k)
	_side = int(_local >= 4)
	var fresh := int(data.generation) != _generation
	var changed := int(data.phase) != phase or fresh
	_generation = int(data.generation)
	sim.phase = int(data.phase) as RoundSimulation.Phase
	sim.round_no = int(data.round)
	sim.ticks_left = int(data.left)
	sim.score = [int(data.score[0]), int(data.score[1])]
	if fresh:
		_history.clear()
		_seq = int(local.get("ack", 0))
		_stance_seq = 0
		for other in _remote.values():
			other.queue_free()
		_remote.clear()
		_player.team = _side
		_player.reset_for_round(_vec(local.p), local.get("view_yaw", local.yaw))
		_player.rotation.y = local.yaw
		_player._pitch = local.pitch
		_player.lean_amount = local.get("lean", 0.0)
		field_gear.reset(local.grenades)
		sim.gear[0].clear()
		_hud.clear_feed()
		_hud.set_round(round_no, rules.rounds_to_win)
		_hud.show_message("ROUND %02d" % round_no, 1.3)
	_player.frozen = phase != Phase.LIVE
	field_gear.active = phase == Phase.LIVE
	var alive := [0, 0]
	var teammate: Combatant
	for row in data.actors:
		var key := int(row.k)
		var side := int(key >= 4)
		if row.hp > 0 and not row.down:
			alive[side] += 1
		if key == _local:
			continue
		if not _remote.has(key):
			var proxy := BOT_SCENE.instantiate()
			proxy.set_script(Remote)
			proxy.rules = rules
			_bots_root.add_child(proxy)
			proxy.setup(key, side, row.name, side == _side)
			_remote[key] = proxy
		var other: Remote = _remote[key]
		other.update(row, fresh)
		if other.team == _side and other.is_standing():
			teammate = other
	_sync_player(local, fresh)
	_player.spectate_target = teammate if _player.dead else null
	for flight in data.flights:
		field_gear.play_launch(int(flight[0]), _vec(flight[1]), _vec(flight[2]), flight[3])
	_hud.set_match_score(score[0], score[1])
	_hud.set_alive(alive[0], alive[1])
	_hud.set_coins(player_coins)
	var left := ceili(time_left)
	if phase == Phase.BUY:
		_hud.set_timer_text("BUY   %d" % left, left <= 3)
	elif phase == Phase.LIVE:
		_hud.set_timer_text("%d:%02d" % [left / 60, left % 60], left <= 15)
		_rescue_display()
	if not changed:
		return
	if phase == Phase.BUY:
		open_buy_menu()
		SFX.play(&"round_start")
		return
	close_buy_menu()
	if phase == Phase.LIVE:
		_hud.show_message("FIGHT!", 1.2, HUD.GOLD)
		SFX.play(&"round_live")
		return
	var report: Array[Dictionary] = []
	report.assign(data.report)
	if phase == Phase.ROUND_END:
		var won := int(data.winner)
		_hud.show_round_report(won, report, _side)
		summary_started.emit()
		SFX.play(&"round_win" if won == _side else &"round_lose")
	elif phase == Phase.MATCH_END:
		_hud.set_final_report(report)
		var victory := score[_side] > score[1 - _side]
		_hud.show_match_end(victory, score[0], score[1], int(local.kills), int(local.heads))
		match_ended.emit(victory)

func _sync_player(row: Dictionary, fresh: bool) -> void:
	var target := _vec(row.p)
	var ack := int(row.get("ack", -1))
	var correction: Vector3 = target - _history.get(ack, _player.position)
	if fresh or correction.length_squared() > 4.0:
		_player.position = target
		_player.velocity = _vec(row.v)
		_player.reset_physics_interpolation()
		_history.clear()
	elif correction.length_squared() > 0.01:
		var shift := correction * 0.32
		_player.position += shift
		for key in _history:
			_history[key] += shift
	var died: bool = row.hp <= 0 and not _player.dead
	_player.dead = row.hp <= 0
	_player.health = row.hp
	_player.armor = row.vest
	_player.knocked = row.down
	# Earlier snapshots predate the predicted tap; only reconcile once it was processed.
	var stance := int(row.get("stance", _player.stance))
	if (fresh or ack >= _stance_seq) and stance != _player.stance:
		_player.set_stance(stance)
	_player.bleed_left = row.bleed
	_player.revive_target = _remote.get(int(row.target))
	_player.revive_progress = row.revive
	_player.medkits = int(row.get("medkits", 0))
	_player.heal_progress = row.get("heal", 0.0)
	_player.health_changed.emit(_player.health, _player.max_health)
	_player.armor_changed.emit(_player.armor, _player.max_armor)
	if died:
		_player.died.emit(null)
	_locked = row.ready
	_rebuy = int(row.rebuy)
	sim.coins[0] = int(row.coins)
	field_gear.grenades = int(row.grenades)
	_hud.set_charges(field_gear.grenades)
	var owned: Array[StringName] = []
	for id in row.gear:
		owned.append(StringName(id))
	if owned != _owned:
		_owned.assign(owned)
		for id in owned:
			if id in Catalog.WEAPON_IDS and _player.weapons.weapons[0].id != id:
				_player.weapons.set_loadout(Catalog.weapon(id))
		if _hud.is_buy_open():
			SFX.play(&"buy")
			_hud.refresh_buy(player_coins, owned)
	_player.weapons.reconcile(row, fresh)

func _on_player_died(_killer: Combatant) -> void:
	_hud.show_message("ELIMINATED", 2, HUD.RED)

func _name_of(actor: Combatant) -> String:
	return actor.nickname if actor is Remote else "You"

static func _vec(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func _effect(event: Dictionary) -> void:
	var key := int(event.get("key", -1))
	var by := int(event.get("by", -1))
	var actor: Remote = _remote.get(key)
	var victim: String = _names.get(key, "Player")
	match event.type:
		"shot":
			if actor:
				actor.fire(_vec(event.end))
		"throw":
			if actor:
				actor.avatar.throw_item()
			field_gear.play_launch(event.id, _vec(event.p), _vec(event.v), event.time)
		"blast":
			field_gear.play_blast(event.id, _vec(event.p))
		"hit":
			if actor:
				actor.avatar.flinch()
			if by == _local:
				if int(key >= RoundSimulation.SLOTS) != _side:
					_hud.frost_hit(event.get("gun", ""), int(event.get("evo", 0)))
				_hud.show_damage(int(event.amount), event.head)
				_player.weapons.hit_confirmed.emit(false, event.head)
				SFX.play(&"hit_head" if event.head else &"hit")
			elif key == _local:
				var src: Remote = _remote.get(by)
				_player._on_damage_received(event.amount, src.position if src else _player.position, src, event.down)
			if event.down:
				_hud.add_feed(victim + "   /   DOWN", HUD.GOLD)
		"revived":
			_hud.add_feed(victim + "   /   REVIVED", HUD.BLUE)
			SFX.play(&"revive")
		"death":
			var gun := StringName(event.get("gun", ""))
			var weapon := Catalog.weapon(gun).display_name if gun in HUD.Evo.SKINS else "Grenade"
			var tint := HUD.GOLD if by == _local else Color.WHITE
			var enemy := by >= 0 and (by >= RoundSimulation.SLOTS) != (key >= RoundSimulation.SLOTS)
			var enemy_kill := by == _local and enemy
			if enemy and event.get("evo", 0) > 0 and gun in HUD.Evo.SKINS and event.has("point"):
				Bloom.spawn(self, _vec(event.point), gun, event.last)
			_hud.add_elimination(_names.get(by, "Grenade"), victim, weapon, event.head, tint,
				gun, int(event.get("evo", 0)), enemy_kill, event.get("last", false))
			if by == _local:
				_player.weapons.hit_confirmed.emit(true, event.head)
				SFX.play(&"kill")
