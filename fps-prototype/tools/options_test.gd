extends Node

var failures := 0

func check(value: bool, label: String) -> void:
	if not value:
		printerr("FAIL ", label)
		failures += 1
	else:
		print("ok ", label)

func capture(label: String) -> void:
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		check(get_viewport().get_texture().get_image().save_png("/tmp/verify/" + label + ".png") == OK, "capture " + label)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var lobby = preload("res://scenes/lobby.tscn").instantiate()
	add_child(lobby)
	await get_tree().process_frame
	var options: Options = lobby._options
	lobby.find_child("SETTINGS", true, false).pressed.emit()
	options._tabs[1].pressed.emit()
	for key in ["music_volume", "effects_volume", "ui_volume", "voice_volume", "ambience_volume"]:
		var slider: HSlider = options.find_child(key, true, false)
		slider.value = 0.35
		check(slider.is_visible_in_tree() and is_equal_approx(Settings.get(key), 0.35), key + " updates")
	await capture("audio")
	options._tabs[2].pressed.emit()
	options._assist.pressed.emit()
	check(Settings.practice.aim_assist == 2, "lobby assist setting")
	var dynamic: Button = options.find_child("DYNAMIC", true, false)
	var fixed: Button = options.find_child("FIXED", true, false)
	check(dynamic.is_visible_in_tree() and dynamic.button_pressed and not Settings.fixed_joystick, "dynamic joystick by default")
	fixed.button_pressed = true
	fixed.pressed.emit()
	check(Settings.fixed_joystick and not dynamic.button_pressed, "selecting fixed joystick switches mode")
	var path := "user://joystick_test_%d.cfg" % OS.get_process_id()
	Settings.save(path)
	var config := ConfigFile.new()
	Settings.fixed_joystick = false
	check(config.load(path) == OK, "read saved controls")
	Settings.restore(config)
	check(Settings.fixed_joystick, "saved joystick mode restored")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	await capture("controls")
	options._edit.pressed.emit()
	check(options._editor.visible and not options._panel.visible, "editor opens above controls")
	await capture("layout")
	lobby.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(options._panel.visible and not options._editor.visible and options.visible, "device back returns to controls")
	lobby.queue_free()
	await get_tree().process_frame
	var game = preload("res://scenes/main.tscn").instantiate()
	add_child(game)
	game.match_mgr.ready_up()
	game._set_paused(true)
	game.hud._pause_panel.find_child("SETTINGS", true, false).pressed.emit()
	options = game.hud._options
	options._tabs[2].pressed.emit()
	check(options.visible and options._assist.disabled, "assist locked when paused in a match")
	check(options.find_child("FIXED", true, false).button_pressed, "paused controls show saved joystick mode")
	options.find_child("DYNAMIC", true, false).pressed.emit()
	check(not Settings.fixed_joystick, "joystick can switch back to dynamic while paused")
	options._edit.pressed.emit()
	check(options._editor.visible, "HUD editor available in paused practice")
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(not options._editor.visible and options.visible and get_tree().paused, "Back keeps match paused and returns to controls")
	get_tree().paused = false
	game.queue_free()
	for voice in SFX.get_children():
		if voice is AudioStreamPlayer or voice is AudioStreamPlayer3D:
			voice.stop()
	await get_tree().create_timer(0.18).timeout
	get_tree().quit(int(failures > 0))
