## godot --headless --path . --script res://tools/practice_menu_test.gd -- --test-defaults
extends SceneTree

var _lobby: Control
var _failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		printerr("FAIL: ", message)
		_failures += 1
	else:
		print("  ok   ", message)

func _press(label: String) -> void:
	var target: Control = _lobby._menu
	if _lobby._setup.visible:
		target = _lobby._setup
	var button := target.find_child(label, true, false) as Button
	var available := button != null and button.is_visible_in_tree() and not button.disabled
	_check(available, "%s/%s available" % [target.name, label])
	if available:
		button.pressed.emit()

func _capture(screen: String) -> void:
	if "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute("/tmp/verify")
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("/tmp/verify/practice_%s.png" % screen) == OK,
				"Captured " + screen)

func _run() -> void:
	var settings := root.get_node("Settings")
	_lobby = load("res://scenes/lobby.tscn").instantiate()
	root.add_child(_lobby)
	current_scene = _lobby
	await process_frame
	_check(_lobby._play.has_focus(), "Play has initial focus")
	_check(_lobby._modes[0].button_pressed and _lobby._arenas[0].button_pressed,
			"Play with Bots and Port 08 selected by default")
	var stage = _lobby.get_node("Stage")
	var actor = stage.get_node("Portrait/Operator")
	var rig: Skeleton3D = actor.rig
	var uniform: ShaderMaterial = rig.get_node("Uniform").material_override
	_check(actor.hat == rig.find_bone("Helmet") and uniform.get_shader_parameter("tape") == actor.TAPE[0]
			and uniform.get_shader_parameter("skin") == actor.SKIN[0], "Lobby wears the playable blue-team kit")
	var head := rig.find_bone("Head")
	var first_pose := rig.get_bone_pose(head)
	await process_frame
	_check(rig.get_bone_pose(head) != first_pose, "Lobby character animates")
	var character := _lobby._menu.find_child("CHARACTER", true, false) as Button
	_check(not character.disabled and character.is_visible_in_tree(), "Character selection is available")
	_press("CHARACTER")
	await process_frame
	var picker = _lobby._characters
	for id in [&"copper", &"slate", &"frost"]:
		picker.find_child(String(id).capitalize(), true, false).pressed.emit()
		await process_frame
		_check(actor.character == id and actor._portrait.is_visible_in_tree() and actor._portrait.get_node("Head").mesh != null,
				"%s previews an animated head" % id)
		_check(actor.rig.get_bone_pose_scale(head).x < 0.01 and actor.rig.get_bone_pose_scale(actor.hat).x < 0.01,
				"Original head and helmet do not overlap")
		var material: StandardMaterial3D = actor._portrait.get_node("Head").get_active_material(0)
		_check(material.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED and material.albedo_texture != null,
				"%s keeps the original illustration colors" % id)
		_check(actor._portrait.basis.orthonormalized().is_equal_approx(Basis.IDENTITY) and is_equal_approx(actor.rotation.y, PI),
				"%s starts facing the camera" % id)
		var neck: Transform3D = uniform.get_shader_parameter("neck_fit")
		_check((neck * Vector3.UP).distance_to(actor._portrait.position) < 0.04,
				"%s neck ends inside the head" % id)
		await _capture(String(id))
		stage.turn(0.65)
		_check(not is_equal_approx(actor.rotation.y, PI), "Portrait can still rotate")
	picker.closed.emit()
	await process_frame
	_check(uniform.get_shader_parameter("neck_fit") == Transform3D.IDENTITY, "Ranger keeps the original neck")
	_check(actor.character == &"ranger" and actor._portrait == null and settings.character == &"ranger",
			"Back restores the original operator")
	_press("CHARACTER")
	_lobby._characters.find_child("Slate", true, false).pressed.emit()
	_lobby._characters._equip.pressed.emit()
	await process_frame
	_check(actor.character == &"slate" and settings.character == &"slate" and _lobby._menu.visible and not actor.portrait_preview,
			"Equipped character appears in lobby")
	var saved := ConfigFile.new()
	var path := "user://test_character.cfg"
	settings.save(path)
	_check(saved.load(path) == OK, "Character preference saved")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	settings.character = &"ranger"
	settings.restore(saved)
	_check(settings.character == &"slate", "Character selection survives restart")
	saved.set_value("settings", "character", "unavailable")
	settings.restore(saved)
	_check(settings.character == &"ranger", "Unknown character falls back to Ranger")
	settings.character = &"slate"
	_press("CHARACTER")
	_lobby._characters.find_child("Ranger", true, false).pressed.emit()
	_lobby._characters._equip.pressed.emit()
	await process_frame
	_check(actor.rig.get_bone_pose_scale(head).x > 0.99 and actor.rig.get_bone_pose_scale(actor.hat).x > 0.99,
			"Original head and helmet return at full scale")
	var gun: MeshInstance3D = actor._shotgun
	_check(actor._kind == &"rifle" and gun.is_visible_in_tree()
			and gun.material_override.get_shader_parameter("level") == settings.lobby_level, "Lobby starts with an Evo rifle")
	var caption := false
	for label: Label in _lobby._menu.find_children("*", "Label", true, false):
		var content := label.text.to_upper()
		if content.contains("GLACIER FANG") or content.contains("AK-47") or content.contains("LV."):
			caption = true
	_check(not caption, "Lobby omits the Evo name and level")
	stage._time = 3.0
	stage._process(0.0)
	var idle := gun.rotation
	stage._process(2.75)
	var inspect := gun.rotation
	stage._process(5.0)
	_check(idle.distance_to(inspect) > 0.25 and gun.rotation.distance_to(inspect) < 0.05,
			"operator lifts the weapon every five seconds")
	await _capture("port")
	settings.show_in_lobby(&"", 0)
	_lobby._sync_stage()
	_check(actor.unarmed and actor._shotgun == null and not gun.visible
			and rig.get_bone_pose_scale(actor.prop).length() < 0.002, "Show in Lobby off hides both Evo and standard guns")
	await _capture("unarmed")
	settings.show_in_lobby(&"sniper", 4)
	_lobby._sync_stage()
	var finish: ShaderMaterial = actor._shotgun.material_override
	_check(actor._kind == &"sniper" and actor._shotgun.is_visible_in_tree()
			and finish.get_shader_parameter("level") == 4
			and finish.get_shader_parameter("accent") == settings.Evo.accent(&"sniper"), "Selected model and finish restored")
	settings.show_in_lobby(&"rifle", settings.Evo.EFFECTS.size())
	_lobby._sync_stage()
	_press("PRACTICE SETUP")
	_press("blue_size_2")
	_press("red_size_3")
	_press("rounds_to_win_plus")
	_press("buy_time_minus")
	_press("round_time_plus")
	var credits := _lobby._setup.find_child("starting_coins", true, false) as LineEdit
	credits.text = "1234"
	_check(settings.practice.blue_size == 4, "Edits stay local until applied")
	await _capture("setup")
	_press("KIT + MAP")
	_press("map_id")
	_press("unlimited_ammo")
	_press("grenades_minus")
	await _capture("gear")
	_press("COMBAT")
	_press("headshot_only")
	_press("friendly_fire")
	_press("knock_revive")
	_press("bot_difficulty")
	_press("aim_assist")
	_press("camera_mode")
	await _capture("combat")
	_press("APPLY")
	var rules: PracticeRules = settings.practice
	_check(rules.map_id == 1 and _lobby._arenas[1].button_pressed, "Arena applied to lobby")
	_check(rules.aim_assist == 2 and rules.camera_mode == 1, "Camera and assist choices applied")
	_check(rules.headshot_only and rules.friendly_fire and not rules.knock_revive and rules.bot_difficulty == 2, "Combat overrides applied")
	_check(rules.unlimited_ammo and rules.grenades == 0, "Equipment overrides applied")
	_check(rules.blue_size == 2 and rules.red_size == 3 and rules.rounds_to_win == 5,
			"Uneven squads and win target applied")
	_check(rules.buy_time == 10 and rules.round_time == 135 and rules.starting_coins == 1234,
			"Both timers and exact credit entry applied")
	_check(_lobby._teams.text == "2v3" and _lobby._target.text == "First to 5"
			and _lobby._play.has_focus(), "Lobby summary and Play focus restored")
	await _capture("lobby")
	_press("CUSTOM")
	_check(_lobby._invite.is_visible_in_tree() and not _lobby._summary.is_visible_in_tree(),
			"Custom shows room entry instead of offline practice")
	await _capture("custom")
	_press("PLAY WITH BOTS")
	_check(_lobby._summary.is_visible_in_tree() and _lobby._arenas[1].button_pressed,
			"Returning to bots preserves the arena and practice settings")
	_press("PRACTICE SETUP")
	_press("DEFAULTS")
	_press("back")
	_check(not _lobby._setup.visible and _lobby._menu.visible and _lobby._play.has_focus()
			and settings.practice.blue_size == 2, "Practice Back discards draft and restores Play")
	_press("PRACTICE SETUP")
	credits.text = "100000"
	_press("starting_coins_plus")
	_check(credits.text == "99999", "Credit cap")
	_press("DEFAULTS")
	_press("APPLY")
	_check(settings.practice.blue_size == 4 and settings.practice.starting_coins == 1000,
			"Defaults restored")
	_press("PRACTICE SETUP")
	_press("blue_size_1")
	_lobby.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	_check(not _lobby._setup.visible and settings.practice.blue_size == 4, "Device back cancels")
	_press("PRACTICE SETUP")
	_press("blue_size_1")
	_press("red_size_3")
	_lobby.find_child("rounds_to_win", true, false).text = "1"
	credits.text = "0"
	_press("APPLY")
	_press("Foundry 01")
	_press("PLAY")
	await scene_changed
	_check(current_scene.bots_root.get_child_count() == 3 and current_scene.match_mgr.player_coins == 0,
			"One tap on Play starts the configured practice match")
	_check(current_scene.match_mgr.rules.map_id == 1 and current_scene.level.blue_spawns[2].x == 13.0, "Lobby selection loads Foundry")
	await _capture("buy")
	for action in ["PLAY AGAIN", "MAIN MENU"]:
		var game := current_scene
		var manager = game.match_mgr
		manager.ready_up()
		for rival in game.bots_root.get_children():
			rival.take_damage(1000.0, rival.position, true, game.player)
		for tick in 5:
			await physics_frame
		manager.sim.ticks_left = 1
		for tick in 5:
			await physics_frame
		_check(paused and game.hud._over_panel.visible, "End board shown before " + action)
		game.hud._over_panel.find_child(action, true, false).pressed.emit()
		await scene_changed
		if action == "PLAY AGAIN":
			_check(not paused and current_scene.match_mgr.rules.red_size == 3 and current_scene.match_mgr.score == [0, 0], "Play Again resets match and keeps setup")
		else:
			_check(not paused and current_scene._play.visible and current_scene._teams.text == "1v3", "Main Menu restores lobby and input")
	_lobby = current_scene
	_press("Port 08")
	_press("PLAY")
	await scene_changed
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
	_check(current_scene.match_mgr.rules.map_id == 0 and current_scene.level.blue_spawns[2].x == 9.0, "Switch back to Port 08")
	current_scene.queue_free()
	for voice in root.get_node("SFX").get_children():
		if voice is AudioStreamPlayer or voice is AudioStreamPlayer3D:
			voice.stop()
	await create_timer(0.15).timeout
	quit(1 if _failures else 0)
