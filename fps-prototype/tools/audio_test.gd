extends Node3D
## Use --headless --audio-driver Dummy and pass --audio-playback --test-defaults after --.

const LEVELS := {"Effects": 0.62, "Music": 0.73, "Ambience": 0.81, "UI": 0.32, "Voice": 0.47}
const EFFECTS := [&"knock", &"revive", &"grenade", &"step_metal",
	&"m590", &"m1887", &"m590_reload", &"m1887_reload"]
const SPEECH := [&"voice_live", &"voice_down", &"voice_revive", &"voice_win"]
var failures := 0

func check(value: bool, label: String) -> void:
	if not value:
		printerr("FAIL ", label)
		failures += 1
	else:
		print("ok ", label)

func _ready() -> void:
	add_child(Camera3D.new())
	_test_settings()
	for key in [&"ui", &"ui_back", &"buy", &"denied", &"countdown", &"round_start", &"round_live"]:
		_test_route(key, &"UI")
	_test_route(&"victory", &"Music")
	for key in SPEECH:
		_test_route(key, &"Voice")
	for key in EFFECTS:
		_test_route(key, &"Effects")

	check(SFX.VARIANTS[&"m590"][0] != SFX.VARIANTS[&"m1887"][0], "distinct shotgun reports")
	for id: StringName in SFX.RELOADS:
		var weapon := Catalog.weapon(id)
		check(weapon.sfx == id, "dedicated report " + id)
		var clip: AudioStream = SFX._streams[SFX.RELOADS[id]]
		check(absf(clip.get_length() - weapon.reload_time) < 0.1, "timed reload " + id)

	SFX.set_menu(false)
	SFX.play(&"round_win")
	SFX.play(&"round_live")
	SFX.play(&"voice_live")
	SFX.play(&"voice_down")
	SFX.play_3d(&"grenade", Vector3.FORWARD * 2)
	var speaking := 0
	for player in SFX._local:
		if player.bus == &"Voice" and player.playing:
			speaking += 1
			check(player.stream == SFX._streams[&"voice_down"], "latest radio message wins")
	check(speaking == 1, "no overlapping callouts")
	await _mix()
	for bus in LEVELS:
		var peak := AudioServer.get_bus_peak_volume_left_db(AudioServer.get_bus_index(bus), 0)
		check(peak > -80.0, "%s mixer signal on %s" % [AudioServer.get_driver_name(), bus])
	for player in SFX.get_children():
		player.stop()
	await _mix()
	get_tree().quit(1 if failures else 0)

func _mix() -> void:
	# Dummy mixes in real time even under --fixed-fps.
	var until := Time.get_ticks_msec() + 250
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame

func _test_route(key: StringName, bus: StringName) -> void:
	SFX.play(key)
	SFX.play_3d(key, Vector3.FORWARD)
	var local := SFX._local[0]
	var world := SFX._world[0]
	if bus == &"Voice":
		check(not local.playing and world.playing, "3D radio replaces local message")
		world.stop()
		SFX.play(key)
	else:
		check(world.playing, "3D playback " + key)
	check(local.playing and local.bus == bus and world.bus == bus and
			local.stream == SFX._streams[key] and world.stream == local.stream, "route " + key)
	local.stop()
	world.stop()

func _test_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("settings", "voice_volume", 1.2)
	config.set_value("settings", "ui_volume", -0.1)
	Settings.restore(config)
	check(Settings.ui_volume == 0 and Settings.voice_volume == 1, "restored levels clamped")
	for bus: String in LEVELS:
		Settings.set(bus.to_lower() + "_volume", LEVELS[bus])
	Settings.muted = true
	var path := "user://audio-test-%d.cfg" % OS.get_process_id()
	Settings.save(path)
	for bus: String in LEVELS:
		Settings.set(bus.to_lower() + "_volume", 0.0)
	Settings.muted = false
	Settings.audio_changed.emit()
	for bus in LEVELS:
		check(AudioServer.is_bus_mute(AudioServer.get_bus_index(bus)), "zero mutes " + bus)
	config.clear()
	check(config.load(path) == OK, "read isolated preferences")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	Settings.restore(config)
	Settings.audio_changed.emit()
	Settings.update_mute()
	check(AudioServer.is_bus_mute(0), "master mute persisted")
	Settings.muted = false
	Settings.update_mute()
	check(not AudioServer.is_bus_mute(0), "master unmuted")
	for bus in LEVELS:
		var index := AudioServer.get_bus_index(bus)
		check(index > 0 and not AudioServer.is_bus_mute(index) and
				is_equal_approx(AudioServer.get_bus_volume_linear(index), LEVELS[bus]), "restore slider " + bus)
