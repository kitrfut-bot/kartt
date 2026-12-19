## End-to-end check of the real game, driven by scripted input at a fixed 60 fps:
##   godot --headless --fixed-fps 60 --path . res://tools/smoke_test.tscn
## Part 1 is a sandbox (no match running): movement, every weapon, armor, friendly fire, bot AI,
## touch controls. Part 2 plays real matches: buy phase, rounds, economy, spectating, victory and
## defeat, and a full bots-only round. Exits 1 if anything fails.
## (run as a scene, not --script, so the SFX and Fx autoloads exist)
extends Node

const START := Vector3(-12, 0.1, 16)        # clear lane north to z = 6 (no crates, ramp or pillar)

var failures := 0
var main: Node
var player: Player
var weapons: WeaponController

func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok   ", msg)
	else:
		printerr("  FAIL ", msg)
		failures += 1

func section(title: String) -> void:
	print("\n", title)

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func seconds(s: float) -> void:
	await frames(int(s * 60.0))

## Presses through parse_input_event, like a real device, so is_action_just_pressed behaves
## exactly as it does for a player (Input.action_press skips the event buffer).
func press_event(action: StringName, down: bool) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = down
	Input.parse_input_event(e)

func hold(action: StringName, n := 3) -> void:
	press_event(action, true)
	await frames(n)
	press_event(action, false)

func touch_event(index: int, pos: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = pos
	e.pressed = down
	Input.parse_input_event(e)

func touch_drag(index: int, pos: Vector2, rel: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = pos
	e.relative = rel
	e.screen_relative = rel
	Input.parse_input_event(e)

func spawn_bot(pos: Vector3, yaw := 0.0, team := Bot.TEAM_RED, start := Bot.State.PATROL, goal := Vector3.ZERO, frozen := false, weapon := &"rifle") -> Bot:
	var b := (load("res://scenes/bot.tscn") as PackedScene).instantiate() as Bot
	b.team = team
	b.bot_name = "T%d" % team
	b.position = pos
	b.rotation.y = yaw
	b.initial_state = start              # must be set before the node enters the tree
	b.initial_goal = goal
	b.frozen = frozen
	b.weapon_id = weapon
	main.bots_root.add_child(b)
	return b

func clear_bots() -> void:
	for n in main.bots_root.get_children():
		n.remove_from_group("combatants")
		n.remove_from_group("bots")
		n.queue_free()
	await frames(2)

func new_main(auto_start: bool) -> void:
	if main != null:
		main.queue_free()
		await frames(3)
	get_tree().paused = false
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.auto_start = auto_start
	get_tree().root.add_child(main)
	await frames(6)
	player = main.player
	weapons = player.weapons

func _ready() -> void:
	_run()

func _run() -> void:
	await get_tree().process_frame            # the root is still busy during _ready
	get_tree().root.size = Vector2i(1280, 720)       # headless windows start at 64x64, which skews screen-space layout
	await get_tree().process_frame
	var which := "all"                                   # run in two halves with: -- sandbox   /   -- match
	for a in OS.get_cmdline_user_args():
		if a != "--test-defaults":
			which = a.trim_prefix("--")
	if which == "all" or which == "sandbox":
		await new_main(false)
		await part_sandbox()
	if which == "all" or which == "match":
		await part_match()
	print("")
	if failures > 0:
		printerr("%d smoke check(s) FAILED" % failures)
	else:
		print("All smoke checks passed")
	get_tree().quit(1 if failures > 0 else 0)

# ====================================================================== part 1

func part_sandbox() -> void:
	section("Graphics presets and preferences")
	var original := Settings.quality
	for i in Settings.PRESETS.size():
		Settings.quality = i
		Settings.apply_graphics()
		var level: Level = main.level
		check(is_equal_approx(get_viewport().scaling_3d_scale, Settings.SCALES[i])
				and get_viewport().msaa_3d == Settings.AA[i]
				and level._sun.shadow_enabled == (i > 0)
				and level._env.adjustment_enabled == (i >= 3)
				and Fx._light.instance_count == Fx.BUDGET[i],
				"%s applies viewport, lighting and FX together" % Settings.PRESETS[i])
	var config := ConfigFile.new()
	config.set_value("settings", "quality", 99)
	config.set_value("settings", "frame_limit", 52)
	config.set_value("settings", "fov", "invalid")
	Settings.restore(config)
	check(Settings.quality == 4 and Settings.frame_limit == 60 and Settings.fov == 90.0,
			"out-of-range and invalid preferences fall back to safe values")
	Settings.quality = original
	Settings.apply_graphics()

	section("Level and player")
	check(main.level.nav_region.navigation_mesh.get_polygon_count() > 0,
			"navmesh baked (%d polygons)" % main.level.nav_region.navigation_mesh.get_polygon_count())
	check(main.level.blue_spawns.size() == 4 and main.level.red_spawns.size() == 4, "four spawns per squad")
	player.teleport(START, 0.0)
	await frames(30)
	check(player.is_on_floor() and absf(player.global_position.y) < 0.2, "player lands and stands on the floor")
	check((-player.camera_rig.global_basis.z).dot(Vector3.FORWARD) > 0.99, "camera faces -Z at start")
	check(player.team == Bot.TEAM_BLUE and player.is_in_group("combatants"), "player is a blue-team combatant")

	var z0 := player.global_position.z
	Input.action_press("move_forward")
	await frames(60)
	var walk_speed := Vector2(player.velocity.x, player.velocity.z).length()
	Input.action_release("move_forward")
	check(z0 - player.global_position.z > 4.0, "holding W moves forward %.1f m in 1 s" % (z0 - player.global_position.z))
	check(absf(walk_speed - player.walk_speed) < 0.3, "walk speed is %.2f (expected %.1f)" % [walk_speed, player.walk_speed])

	player.teleport(START, 0.0)
	await frames(20)
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await frames(50)
	var sprint_speed := Vector2(player.velocity.x, player.velocity.z).length()
	Input.action_release("move_forward")
	Input.action_release("sprint")
	check(sprint_speed > player.walk_speed + 2.0 and player.sprint_speed - sprint_speed < 0.5, "sprint speed is %.2f" % sprint_speed)

	player.teleport(START, 0.0)
	await frames(20)
	Input.action_press("jump")
	var peak := 0.0
	for i in 45:
		await get_tree().physics_frame
		peak = maxf(peak, player.global_position.y)
	Input.action_release("jump")
	check(peak > 1.0 and peak < 1.4, "jump apex is %.2f m" % peak)

	player.teleport(START, 0.0)
	await frames(10)
	player._apply_look(Vector2(0.5, 0.0))
	await get_tree().process_frame
	await get_tree().process_frame
	check(absf(player.camera_rig.global_rotation.y + 0.5) < 0.01, "look input turns the camera (yaw %.3f)" % player.camera_rig.global_rotation.y)
	player._apply_look(Vector2(0.0, 10.0))
	await get_tree().process_frame
	await get_tree().process_frame
	check(absf(player.camera_rig.global_rotation.x + deg_to_rad(60.0)) < 0.01, "pitch clamps at -60 degrees")
	player._apply_look(Vector2(0.0, -10.0))
	await get_tree().process_frame
	await get_tree().process_frame
	check(absf(player.camera_rig.global_rotation.x - deg_to_rad(70.0)) < 0.01, "pitch clamps at 70 degrees")
	player.teleport(START, 0.0)
	await frames(10)

	section("Weapons")
	check(weapons.weapons.size() == 1 and weapons.current().id == &"pistol" and weapons.mag() == 12, "a fresh player holds only the 12-round pistol")
	weapons.set_loadout(Catalog.weapon(&"rifle"))
	check(weapons.weapons.size() == 2 and weapons.current().id == &"rifle" and weapons.mag() == 30 and weapons.reserve() == 90, "rifle loadout: rifle + pistol, 30 / 90")
	var fb := {"hits": 0, "kills": 0, "heads": 0}
	weapons.hit_confirmed.connect(func(killed: bool, head: bool) -> void:
		fb.hits += 1
		fb.kills += int(killed)
		fb.heads += int(head))
	var dummy := spawn_bot(Vector3(START.x, 0.0, 6.0))
	await frames(5)
	await hold("fire")
	await frames(3)
	check(weapons.mag() == 29, "one tap spends one round (mag %d)" % weapons.mag())
	check(absf(dummy.health - 110.0) < 0.01, "headshot from 10 m does 36 x 2.5 = 90 (health %.1f)" % dummy.health)
	check(fb.hits == 1 and fb.heads == 1, "hit marker signal fired once, flagged as headshot")

	var guard := 0
	Input.action_press("fire")
	while dummy.state != Bot.State.DEAD and guard < 120:
		await get_tree().physics_frame
		guard += 1
	Input.action_release("fire")
	check(dummy.state == Bot.State.DEAD, "holding fire kills the bot in %d frames" % guard)
	check(fb.kills == 1, "kill flagged on the hit marker")
	check(dummy.get_node("HitHead").collision_layer == 0 and not dummy.is_in_group("combatants"), "dead bot's hitboxes are disabled and it leaves the squad")

	await frames(30)
	var used := 30 - weapons.mag()
	weapons.start_reload()
	check(weapons.is_reloading(), "reload starts")
	await frames(int(weapons.current().reload_time * 60.0) + 12)
	check(weapons.mag() == 30 and weapons.reserve() == 90 - used, "reload refills the mag from reserve (%d / %d)" % [weapons.mag(), weapons.reserve()])

	await hold("weapon_2")
	await frames(40)
	check(weapons.current().id == &"pistol", "weapon_2 switches to the pistol")
	await hold("weapon_1")
	await frames(40)
	check(weapons.current().id == &"rifle", "weapon_1 switches back to the primary")

	await clear_bots()
	weapons.set_loadout(Catalog.weapon(&"smg"))
	var dummy3 := spawn_bot(Vector3(START.x, 0.0, 6.0), 0.0, Bot.TEAM_RED, Bot.State.PATROL, Vector3.ZERO, true)
	await frames(60)
	Input.action_press("fire")
	await frames(30)
	Input.action_release("fire")
	check(weapons.mag() <= 30 - 6 and dummy3.health < 200.0, "SMG sprays fast: %d rounds in half a second, target at %.0f hp" % [30 - weapons.mag(), dummy3.health])

	await clear_bots()
	weapons.set_loadout(Catalog.weapon(&"sniper"))
	var dummy4 := spawn_bot(Vector3(START.x, 0.0, 6.0), 0.0, Bot.TEAM_RED, Bot.State.PATROL, Vector3.ZERO, true)
	await frames(5)
	press_event(&"aim", true)
	await frames(30)
	check(weapons.scope_amount() > 0.99 and not weapons._holder.visible, "aiming the sniper shows the scope and hides the gun model")
	await hold("fire")
	await frames(3)
	press_event(&"aim", false)
	check(dummy4.state == Bot.State.DEAD, "scoped sniper headshot kills in one round")
	check(weapons.mag() == 4, "sniper spends one round")
	await frames(30)

	section("Armor and friendly fire")
	await clear_bots()
	weapons.set_loadout(Catalog.weapon(&"rifle"))
	var foe := spawn_bot(Vector3(0, 0.0, -10.0), 0.0, Bot.TEAM_RED, Bot.State.PATROL, Vector3.ZERO, true)
	player.add_armor(50.0)
	check(is_equal_approx(player.armor, 50.0), "armor can be added")
	player.take_damage(40.0, foe.global_position, false, foe)
	check(is_equal_approx(player.health, 170.0) and is_equal_approx(player.armor, 40.0), "armor soaks 25%% of a 40 hit (health %.0f, armor %.0f)" % [player.health, player.armor])
	var ally := spawn_bot(Vector3(START.x, 0.0, 11.0), 0.0, Bot.TEAM_BLUE, Bot.State.PATROL, Vector3.ZERO, true)
	var ally2 := spawn_bot(Vector3(8, 0.0, 8.0), 0.0, Bot.TEAM_BLUE, Bot.State.PATROL, Vector3.ZERO, true)
	var hp_before := player.health
	player.take_damage(30.0, ally.global_position, false, ally)
	ally2.take_damage(30.0, ally.global_position, false, ally)
	check(is_equal_approx(player.health, hp_before) and is_equal_approx(ally2.health, 200.0), "squadmates cannot hurt each other (no friendly fire)")
	var red2 := spawn_bot(Vector3(START.x, 0.0, 6.0), 0.0, Bot.TEAM_RED, Bot.State.PATROL, Vector3.ZERO, true)
	await frames(5)
	await hold("fire")
	await frames(3)
	check(is_equal_approx(ally.health, 200.0) and absf(red2.health - 110.0) < 0.01, "bullets pass through an ally and hit the enemy behind (ally %.0f hp, enemy %.0f hp)" % [ally.health, red2.health])
	await clear_bots()
	player.heal(200.0)

	section("Bot AI")
	player.teleport(START, 0.0)
	await frames(20)
	var grunt := spawn_bot(Vector3(START.x, 0.0, 6.0), PI)           # red, faces the player, 10 m away
	var seen := {}
	var first_seen := -1
	var first_attack := -1
	var f := 0
	var hurt := false
	var hp0 := player.health
	while f < 900 and not hurt:
		await get_tree().physics_frame
		f += 1
		seen[grunt.state] = true
		if grunt.can_see and first_seen < 0:
			first_seen = f
		if grunt.state == Bot.State.ATTACK and first_attack < 0:
			first_attack = f
		hurt = player.health < hp0
	check(grunt.target == player and seen.has(Bot.State.ALERT), "bot picks the player as its target and goes through ALERT")
	check(seen.has(Bot.State.CHASE) or seen.has(Bot.State.ATTACK), "bot moves to engage")
	check(first_seen > 0 and first_attack > 0 and (first_attack - first_seen) / 60.0 >= 0.4,
			"reaction delay between first sighting and attacking is %.2f s (fair: >= 0.4)" % ((first_attack - first_seen) / 60.0))
	check(hurt, "bot hits the player within %.1f s (health %.0f -> %.0f)" % [f / 60.0, hp0, player.health])
	await clear_bots()
	player.heal(200.0)

	# Bot vs bot: a blue and a red bot far from the player must fight each other.
	var red_a := spawn_bot(Vector3(-20, 0.0, -6.0), PI)                    # red in the north faces south...
	var blue_a := spawn_bot(Vector3(-20, 0.0, 6.0), 0.0, Bot.TEAM_BLUE)    # ...blue in the south faces north
	f = 0
	while f < 900 and red_a.health >= 200.0 and blue_a.health >= 200.0:
		await get_tree().physics_frame
		f += 1
	check(red_a.health < 200.0 or blue_a.health < 200.0, "opposing bots shoot each other (red %.0f hp, blue %.0f hp after %.1f s)" % [red_a.health, blue_a.health, f / 60.0])
	await clear_bots()

	player.teleport(Vector3(20, 0.1, 16), 0.0)
	await frames(20)
	var far := spawn_bot(Vector3(-22, 0.0, -22), 0.0, Bot.TEAM_RED, Bot.State.SEARCH, player.global_position)   # boxed in behind a crate, 57 m away
	var d0 := far.global_position.distance_to(player.global_position)
	await frames(600)
	var d1 := far.global_position.distance_to(player.global_position)
	check(d0 - d1 > 20.0, "searching bot paths around the crate and covers %.0f m in 10 s" % (d0 - d1))
	await clear_bots()

	await part_touch()

# ====================================================================== touch

func part_touch() -> void:
	section("Touch controls")
	weapons.set_loadout(Catalog.weapon(&"rifle"))
	var touch: TouchControls = main.touch
	touch.set_enabled(true)
	player.teleport(START, 0.0)
	await frames(25)
	var ts: Vector2 = touch._ui.size
	var layout: Dictionary = touch._layout(ts)
	check(ts.x > 600.0 and ts.y > 300.0 and touch._ui.visible, "touch layer is visible and covers the screen (%s)" % ts)
	check(not Input.emulate_mouse_from_touch, "touch-to-mouse emulation is off while the controls are live")

	var look_pos := Vector2(ts.x * 0.65, ts.y * 0.3)
	var mag0 := weapons.mag()
	touch_event(1, look_pos, true)
	await frames(5)
	check(not Input.is_action_pressed("fire") and weapons.mag() == mag0, "touching the look area does not fire (the stray-shot bug)")
	var yaw0 := player.camera_rig.global_rotation.y
	for i in 5:
		touch_drag(1, look_pos + Vector2(40.0 * (i + 1), 0.0), Vector2(40.0, 0.0))
		await frames(1)
	touch_event(1, look_pos + Vector2(200, 0), false)
	await frames(3)
	check(player.camera_rig.global_rotation.y < yaw0 - 0.8, "dragging right on the look area turns right (%.2f rad)" % (yaw0 - player.camera_rig.global_rotation.y))

	player.teleport(START, 0.0)
	await frames(20)
	var stick := Vector2(200, 520)
	var z0b := player.global_position.z
	touch_event(0, stick, true)
	touch_drag(0, stick + Vector2(0, -100), Vector2(0, -100))
	await frames(45)
	var sprint_distance := z0b - player.global_position.z
	check(player.sprinting and absf(sprint_distance - 4.7) < 0.2, "full stick sprints %.2f m from rest in 0.75 s" % sprint_distance)
	touch_event(0, stick + Vector2(0, -100), false)
	await frames(40)
	check(Vector2(player.velocity.x, player.velocity.z).length() < 0.5 and not player.sprinting, "letting go stops the player")

	player.teleport(START, 0.0)
	await frames(20)
	touch_event(0, stick, true)
	touch_drag(0, stick + Vector2(0, -45), Vector2(0, -45))
	await frames(40)
	var half_speed := Vector2(player.velocity.x, player.velocity.z).length()
	touch_event(0, stick + Vector2(0, -45), false)
	check(half_speed > 1.0 and half_speed < 3.2 and not player.sprinting, "half stick deflection walks slowly (%.2f m/s, analog)" % half_speed)
	await frames(30)

	player.teleport(START, 0.0)
	await frames(20)
	var m1 := weapons.mag()
	touch_event(2, layout[&"fire"][0], true)
	await frames(3)
	touch_event(2, layout[&"fire"][0], false)
	await frames(3)
	check(weapons.mag() == m1 - 1, "FIRE button spends a round (%d -> %d)" % [m1, weapons.mag()])

	player.teleport(START, 0.0)
	await frames(20)
	var m2 := weapons.mag()
	var yaw1 := player.camera_rig.global_rotation.y
	var z1 := player.global_position.z
	touch_event(0, stick, true)
	touch_drag(0, stick + Vector2(0, -100), Vector2(0, -100))
	touch_event(1, look_pos, true)
	touch_event(2, layout[&"fire"][0], true)
	for i in 8:
		touch_drag(1, look_pos + Vector2(20.0 * (i + 1), 0.0), Vector2(20.0, 0.0))
		await frames(2)
	await frames(16)
	var firing_speed := Vector2(player.velocity.x, player.velocity.z).length()
	check(z1 - player.global_position.z > 1.5 and absf(firing_speed - player.walk_speed) < 0.1,
			"multi-touch: turning and firing keeps the player at walking speed (%.2f m/s)" % firing_speed)
	check(yaw1 - player.camera_rig.global_rotation.y > 0.3, "multi-touch: look finger still turns the camera")
	check(m2 - weapons.mag() >= 2, "multi-touch: fire finger still shoots (%d rounds)" % (m2 - weapons.mag()))
	touch_event(2, layout[&"fire"][0], false)
	touch_event(1, look_pos, false)
	touch_event(0, stick, false)
	await frames(30)

	player.teleport(START, 0.0)
	await frames(20)
	touch_event(3, layout[&"jump"][0], true)
	var tpeak := 0.0
	for i in 45:
		await get_tree().physics_frame
		tpeak = maxf(tpeak, player.global_position.y)
	touch_event(3, layout[&"jump"][0], false)
	check(tpeak > 1.0, "JUMP button jumps (apex %.2f m)" % tpeak)

	touch_event(4, layout[&"aim"][0], true)
	touch_event(4, layout[&"aim"][0], false)
	await frames(25)
	check(weapons.ads_amount > 0.99, "ADS button toggles aim on")
	touch_event(4, layout[&"aim"][0], true)
	touch_event(4, layout[&"aim"][0], false)
	await frames(25)
	check(weapons.ads_amount < 0.01, "ADS button toggles aim off")

	touch_event(5, layout[&"reload"][0], true)
	await frames(4)
	touch_event(5, layout[&"reload"][0], false)
	check(weapons.is_reloading(), "R button starts a reload")
	await frames(140)

	touch_event(6, layout[&"swap"][0], true)
	await frames(4)
	touch_event(6, layout[&"swap"][0], false)
	await frames(40)
	check(weapons.current().id == &"pistol", "SWAP button cycles to the pistol")
	touch_event(6, layout[&"swap"][0], true)
	await frames(4)
	touch_event(6, layout[&"swap"][0], false)
	await frames(40)
	check(weapons.current().id == &"rifle", "SWAP again returns to the rifle")

	touch_event(7, layout[&"pause"][0], true)
	await frames(4)
	touch_event(7, layout[&"pause"][0], false)
	await frames(3)
	check(get_tree().paused and not touch._ui.visible and Input.emulate_mouse_from_touch, "pause button pauses, hides the controls and re-enables touch-as-mouse for menus")
	var before := weapons.mag()
	await hold(&"fire", 5)
	check(before == weapons.mag() and not player.can_process() and not main.bots_root.can_process(),
			"pause freezes both squads and menu taps cannot fire")
	main._set_paused(false)
	await frames(3)
	check(touch._ui.visible and not Input.emulate_mouse_from_touch, "resuming brings the controls back")

	touch.set_enabled(false)
	check(not touch._ui.visible and Input.emulate_mouse_from_touch, "controls hide cleanly when disabled")
	touch_event(0, Vector2(300, 300), true)
	touch_event(0, Vector2(300, 300), false)
	await frames(3)
	check(touch.enabled and touch._ui.visible, "first real touch reveals the controls (devices that don't report a touchscreen)")
	touch.set_enabled(false)
	await frames(2)

# ====================================================================== part 2

func kill_team(team: int, killer: Combatant) -> void:
	for b in main.bots_root.get_children():
		var bot := b as Bot
		if bot != null and bot.team == team and bot.is_alive():
			bot.take_damage(1000.0, bot.global_position, true, killer)

func any_red() -> Bot:
	for b in main.bots_root.get_children():
		var bot := b as Bot
		if bot != null and bot.team == Bot.TEAM_RED and bot.is_alive():
			return bot
	return null

## From BUY: start the round, wipe out the red squad, wait for the next round (or the end).
func win_round() -> void:
	main.match_mgr.ready_up()
	await frames(5)
	kill_team(Bot.TEAM_RED, player)
	await seconds(MatchManager.ROUND_END_TIME + 0.3)

func lose_round() -> void:
	main.match_mgr.ready_up()
	await frames(5)
	var killer := any_red()
	kill_team(Bot.TEAM_BLUE, killer)
	player.take_damage(1000.0, player.global_position, false, killer)
	await seconds(MatchManager.ROUND_END_TIME + 0.3)

func part_match() -> void:
	# This regression covers instant eliminations; down_test covers the default revive mode.
	Settings.practice.knock_revive = false
	await new_main(true)
	var mm: MatchManager = main.match_mgr
	section("Buy phase")
	check(mm.phase == MatchManager.Phase.BUY and mm.round_no == 1, "match opens with round 1 in the buy phase")
	check(get_tree().get_nodes_in_group("bots").size() == 7, "three allies and four enemies spawn (%d bots)" % get_tree().get_nodes_in_group("bots").size())
	check(main.hud.is_buy_open() and main.menu_open(), "buy menu is open (menu mode: mouse free, touch controls off)")
	check(mm.player_coins == 1000 and weapons.current().id == &"pistol", "you start with 1000 coins and a pistol")
	var shop: LoadoutMenu = main.hud._buy_panel
	for i in Catalog.WEAPON_IDS.size() + 1:
		shop._select(i)
		check(shop._model != null and shop._model.mesh != null, "%s has a 3D preview" % shop._name.text)
	check(shop._buy.disabled and not mm.try_buy(&"pistol") and mm.player_coins == 1000,
			"the included pistol can be inspected but not purchased")
	shop._select(0)
	var z_start := player.global_position.z
	var red_before := any_red().global_position
	Input.action_press("move_forward")
	var mag_p := weapons.mag()
	await hold("fire", 6)
	await frames(30)
	Input.action_release("move_forward")
	check(absf(player.global_position.z - z_start) < 0.3 and weapons.mag() == mag_p, "frozen: you can't move or shoot during the buy phase")
	check(any_red().global_position.distance_to(red_before) < 0.2, "bots are frozen too")

	check(not mm.try_buy(&"sniper"), "can't buy the 1200-coin sniper with 1000")
	check(mm.try_buy(&"rifle") and mm.player_coins == 100, "buying the rifle costs 900 (coins left %d)" % mm.player_coins)
	check(weapons.current().id == &"rifle" and weapons.weapons.size() == 2, "the rifle is in your hands, pistol kept as sidearm")
	check(not mm.try_buy(&"rifle") and not mm.try_buy(&"armor") and mm.player_coins == 100, "can't buy it twice or afford armor with 100 coins")
	mm.close_buy_menu()
	check(not main.hud.is_buy_open() and not main.menu_open(), "closing the menu returns to play mode (mouse captured)")
	await hold("buy_menu")
	check(main.hud.is_buy_open(), "B key reopens the buy menu during the buy phase")

	section("Live round")
	mm.ready_up()
	await frames(5)
	check(mm.phase == MatchManager.Phase.LIVE and not player.frozen and not main.hud.is_buy_open(), "ready starts the live phase and unfreezes you")
	check(absf(mm.time_left - 120.0) < 1.0, "the round clock starts at %.0f s" % mm.time_left)
	var t_a := mm.time_left
	main._set_paused(true)
	await frames(60)
	check(is_equal_approx(mm.time_left, t_a), "pausing stops the round clock")
	main._set_paused(false)
	await frames(2)
	var foe_a := any_red()
	var coins_before := mm.player_coins
	foe_a.take_damage(1000.0, foe_a.global_position, true, player)
	check(mm.player_coins == coins_before + 250 and mm.player_kills == 1 and mm.player_headshots == 1, "headshot kill pays %d coins (%d -> %d)" % [Rewards.KILL + Rewards.HEADSHOT_BONUS, coins_before, mm.player_coins])
	var foe_b := any_red()
	var coins_mid := mm.player_coins
	foe_b.take_damage(1000.0, foe_b.global_position, false, player)
	check(mm.player_coins == coins_mid + 200, "body kill pays 200")

	section("Round won")
	kill_team(Bot.TEAM_RED, player)
	await frames(5)
	check(mm.phase == MatchManager.Phase.ROUND_END and mm.score[0] == 1 and mm.score[1] == 0, "eliminating the red squad wins the round (score %d-%d)" % [mm.score[0], mm.score[1]])
	var expected := 100 + 250 + 200 + 250 + 250 + Rewards.WIN    # 100 left + 4 kills (3 headshots) + round income
	check(mm.player_coins == expected, "kills plus the round-win income are paid (%d coins, expected %d)" % [mm.player_coins, expected])
	await seconds(MatchManager.ROUND_END_TIME + 0.4)
	check(mm.player_coins == expected, "coins carry over into the next round")
	check(mm.phase == MatchManager.Phase.BUY and mm.round_no == 2, "round 2 starts in a buy phase")
	check(weapons.current().id == &"pistol" and weapons.weapons.size() == 1, "weapons reset each round: back to the pistol")
	check(get_tree().get_nodes_in_group("bots").size() == 7 and player.is_alive() and is_equal_approx(player.health, 200.0), "everyone is back at full health")
	check(main.hud.is_buy_open(), "the buy menu opens again")

	section("Round lost")
	var coins_r2 := mm.player_coins
	check(mm.try_buy(&"armor") and is_equal_approx(player.armor, Catalog.ARMOR_POINTS) and mm.player_coins == coins_r2 - 350, "armor costs 350 and gives 100 points")
	check(mm.try_buy(&"smg") and weapons.current().id == &"smg", "the SMG (450) can be bought too")
	await lose_round()
	check(mm.score[0] == 1 and mm.score[1] == 1, "losing the whole squad hands red the round (score %d-%d)" % [mm.score[0], mm.score[1]])
	check(mm.phase == MatchManager.Phase.BUY and mm.round_no == 3, "round 3 begins")

	section("Spectating")
	mm.ready_up()
	await frames(5)
	var killer := any_red()
	player.take_damage(1000.0, player.global_position, false, killer)
	await frames(10)
	check(player.dead and mm.phase == MatchManager.Phase.LIVE, "you can die while your squad keeps fighting")
	var spec := player.spectate_target as Bot
	check(spec != null and spec.team == Bot.TEAM_BLUE and spec.is_alive(), "the camera follows a living teammate")
	await frames(30)
	check(spec != null and player.camera_rig.global_position.distance_to(spec.global_position + Vector3(0, 1.6, 0)) < 1.0, "spectator camera sits at the teammate's eyes")

	section("Time over")
	await new_main(true)
	mm = main.match_mgr
	mm.ready_up()
	await frames(5)
	var weak := any_red()
	weak.health = 10.0
	mm.sim.ticks_left = 2
	await frames(10)
	check(mm.phase == MatchManager.Phase.ROUND_END and mm.score[0] == 1, "when the clock runs out the squad with more total health wins (blue 800 vs red 610)")

	await part_victory()
	await part_defeat()
	await part_bots_only()

func part_victory() -> void:
	section("Victory")
	await new_main(true)
	var mm: MatchManager = main.match_mgr
	for r in 4:
		await win_round()
	check(mm.score[0] == 4 and mm.phase == MatchManager.Phase.MATCH_END, "four round wins end the match (phase %s)" % MatchManager.Phase.keys()[mm.phase])
	check(main.hud._over_panel.visible and main.hud._over_label.text.begins_with("VICTORY"), "victory screen is shown")
	check(get_tree().paused and get_viewport().gui_get_focus_owner() != null, "victory screen is paused with a focused button")
	check(main.menu_open(), "end screen is in menu mode (mouse free)")

func part_defeat() -> void:
	section("Defeat")
	await new_main(true)
	var mm: MatchManager = main.match_mgr
	for r in 4:
		await lose_round()
	check(mm.score[1] == 4 and mm.phase == MatchManager.Phase.MATCH_END, "four round losses end the match")
	check(main.hud._over_panel.visible and main.hud._over_label.text.begins_with("DEFEAT"), "defeat screen is shown")

func part_bots_only() -> void:
	section("Full round, bots only")
	await new_main(true)
	var mm: MatchManager = main.match_mgr
	mm.ready_up()
	await frames(5)
	player.take_damage(1000.0, player.global_position, false, any_red())      # sit this one out: 3 allies vs 4 enemies
	var roster: Array = get_tree().get_nodes_in_group("bots").duplicate()     # dead bots free themselves after 6 s, so remember everyone
	var f := 0
	var saw_attack := false
	var deaths := 0
	while mm.phase == MatchManager.Phase.LIVE and f < 130 * 60:
		await get_tree().physics_frame
		f += 1
		for b in get_tree().get_nodes_in_group("bots"):
			if (b as Bot).state == Bot.State.ATTACK:
				saw_attack = true
	for b in roster:
		deaths += int(not is_instance_valid(b) or not (b as Bot).is_alive())
	check(mm.phase == MatchManager.Phase.ROUND_END, "the round resolves on its own after %.0f s" % (f / 60.0))
	check(saw_attack and deaths >= 1, "bots engaged and traded kills (%d bots down)" % deaths)
	print("       result: blue %d - red %d" % [mm.score[0], mm.score[1]])
