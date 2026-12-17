extends Node
## Port 08: original, offline-rendered cues. Keep the short transients in PCM and stream the score.

const MUSIC := &"Music"
const EFFECTS := &"Effects"
const AMBIENCE := &"Ambience"
const UI := &"UI"
const VOICE := &"Voice"
const AUDIO := "res://art/audio/"
const STINGERS := [&"round_win", &"round_lose", &"victory", &"defeat"]
const UI_CUES := [&"ui", &"ui_back", &"buy", &"denied", &"countdown", &"round_start", &"round_live", &"wave"]
const CALLOUTS := [&"voice_live", &"voice_down", &"voice_revive", &"voice_win"]
const IMPACTS := [&"impact", &"impact_metal", &"enemy_hurt"]
const RELOADS := {&"m590": &"m590_reload", &"m1887": &"m1887_reload"}
const VARIANTS := {
	&"m1887": [preload(AUDIO + "m1887_1.res"), preload(AUDIO + "m1887_2.res")],
	&"m590": [preload(AUDIO + "m590_1.res"), preload(AUDIO + "m590_2.res")],
	&"pistol": [preload(AUDIO + "pistol_1.wav"), preload(AUDIO + "pistol_2.wav"), preload(AUDIO + "pistol_3.wav")],
	&"smg": [preload(AUDIO + "smg_1.wav"), preload(AUDIO + "smg_2.wav"), preload(AUDIO + "smg_3.wav")],
	&"rifle": [preload(AUDIO + "rifle_1.wav"), preload(AUDIO + "rifle_2.wav"), preload(AUDIO + "rifle_3.wav")],
	&"sniper": [preload(AUDIO + "sniper_1.wav"), preload(AUDIO + "sniper_2.wav"), preload(AUDIO + "sniper_3.wav")],
	&"step": [preload(AUDIO + "step_1.wav"), preload(AUDIO + "step_2.wav"), preload(AUDIO + "step_3.wav"),
			preload(AUDIO + "step_4.wav"), preload(AUDIO + "step_5.wav")],
	&"step_metal": [preload(AUDIO + "step_metal_1.wav"), preload(AUDIO + "step_metal_2.wav"),
			preload(AUDIO + "step_metal_3.wav")],
	&"impact": [preload(AUDIO + "impact_1.wav"), preload(AUDIO + "impact_2.wav"), preload(AUDIO + "impact_3.wav")],
	&"impact_metal": [preload(AUDIO + "impact_metal_1.wav"), preload(AUDIO + "impact_metal_2.wav"),
			preload(AUDIO + "impact_metal_3.wav")],
}

var _streams: Dictionary[StringName, AudioStream] = {
	&"hit": preload(AUDIO + "hit.wav"),
	&"hit_head": preload(AUDIO + "hit_head.wav"),
	&"kill": preload(AUDIO + "kill.wav"),
	&"knock": preload(AUDIO + "knock.wav"),
	&"revive": preload(AUDIO + "revive.wav"),
	&"grenade": preload(AUDIO + "grenade.wav"),
	&"m1887_reload": preload(AUDIO + "m1887_reload.res"),
	&"m590_reload": preload(AUDIO + "m590_reload.res"),
	&"voice_live": preload(AUDIO + "voice_live.wav"),
	&"voice_down": preload(AUDIO + "voice_down.wav"),
	&"voice_revive": preload(AUDIO + "voice_revive.wav"),
	&"voice_win": preload(AUDIO + "voice_win.wav"),
	&"enemy_charge": preload(AUDIO + "enemy_charge.wav"),
	&"enemy_hurt": preload(AUDIO + "enemy_hurt.wav"),
	&"enemy_die": preload(AUDIO + "enemy_die.wav"),
	&"player_hurt": preload(AUDIO + "player_hurt.wav"),
	&"equip": preload(AUDIO + "equip.wav"),
	&"reload": preload(AUDIO + "reload.wav"),
	&"empty": preload(AUDIO + "empty.wav"),
	&"pickup": preload(AUDIO + "pickup.wav"),
	&"jump": preload(AUDIO + "jump.wav"),
	&"land": preload(AUDIO + "land.wav"),
	&"buy": preload(AUDIO + "buy.wav"),
	&"ui": preload(AUDIO + "ui.wav"),
	&"ui_back": preload(AUDIO + "ui_back.wav"),
	&"denied": preload(AUDIO + "denied.wav"),
	&"countdown": preload(AUDIO + "countdown.wav"),
	&"round_start": preload(AUDIO + "round_start.wav"),
	&"round_live": preload(AUDIO + "round_live.wav"),
	&"round_win": preload(AUDIO + "round_win.ogg"),
	&"round_lose": preload(AUDIO + "round_lose.ogg"),
	&"victory": preload(AUDIO + "victory.ogg"),
	&"defeat": preload(AUDIO + "defeat.ogg"),
}
var _local: Array[AudioStreamPlayer] = []
var _world: Array[AudioStreamPlayer3D] = []
var _impact_frame: Dictionary[StringName, int] = {}
var _music: AudioStreamPlayer
var _harbor: AudioStreamPlayer
var _menu_active := false
var _fade: Tween
var _silent := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# The dummy mixer may exit before its final cleanup tick. Audio checks can opt in after --.
	_silent = DisplayServer.get_name() == "headless" and AudioServer.get_driver_name() == "Dummy" \
			and not OS.get_cmdline_user_args().has("--audio-playback")
	for bus in [MUSIC, EFFECTS, AMBIENCE, UI, VOICE]:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.6
	AudioServer.add_bus_effect(0, limiter)
	Settings.audio_changed.connect(_sync_audio)
	_sync_audio()

	for key: StringName in VARIANTS:
		var takes := AudioStreamRandomizer.new()
		takes.random_pitch = 1.025
		takes.random_volume_offset_db = 0.7
		for clip: AudioStream in VARIANTS[key]:
			takes.add_stream(takes.streams_count, clip)
		_streams[key] = takes
	_streams[&"enemy_shot"] = _streams[&"rifle"]
	_streams[&"wave"] = _streams[&"round_live"]

	for i in 12:
		_local.append(_player(EFFECTS))
	for i in 16:
		var voice := AudioStreamPlayer3D.new()
		voice.bus = EFFECTS
		voice.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		voice.panning_strength = 1.4
		voice.attenuation_filter_cutoff_hz = 3400.0
		voice.attenuation_filter_db = -16.0
		add_child(voice)
		_world.append(voice)
	_music = _player(MUSIC)
	_music.stream = preload(AUDIO + "breakline.ogg")
	_music.volume_db = -80.0
	_harbor = _player(AMBIENCE)
	_harbor.stream = preload(AUDIO + "port_08.ogg")

func _player(bus: StringName) -> AudioStreamPlayer:
	var voice := AudioStreamPlayer.new()
	# Web's default Sample mode bypasses the master limiter.
	voice.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	voice.bus = bus
	add_child(voice)
	return voice

func _sync_audio() -> void:
	_set_gain(MUSIC, Settings.music_volume)
	_set_gain(EFFECTS, Settings.effects_volume)
	_set_gain(AMBIENCE, Settings.ambience_volume)
	_set_gain(UI, Settings.ui_volume)
	_set_gain(VOICE, Settings.voice_volume)

func _set_gain(bus: StringName, gain: float) -> void:
	var index := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_mute(index, gain <= 0.0)
	AudioServer.set_bus_volume_linear(index, clampf(gain, 0.0001, 1.0))

func set_menu(active: bool) -> void:
	if _silent:
		return
	if not _harbor.playing:
		_harbor.play()
	if active == _menu_active:
		return
	_menu_active = active
	if _fade:
		_fade.kill()
	if active and not _music.playing:
		_music.play()
	var duration := 0.85 if active else 0.45
	_fade = create_tween().set_parallel()
	_fade.tween_property(_music, "volume_linear", 1.0 if active else 0.0001, duration)
	_fade.tween_property(_harbor, "volume_linear", 0.55 if active else 1.0, duration)
	if not active:
		_fade.chain().tween_callback(_music.stop)

func _prepare_bus(sound: StringName) -> StringName:
	if sound in CALLOUTS:
		# Keep only the latest radio message intelligible during rapid events.
		for voice in _local:
			if voice.bus == VOICE and voice.playing:
				voice.stop()
		for voice in _world:
			if voice.bus == VOICE and voice.playing:
				voice.stop()
		return VOICE
	if sound in UI_CUES:
		return UI
	return MUSIC if sound in STINGERS else EFFECTS

func play(sound: StringName, volume_db := 0.0, pitch := 1.0) -> void:
	if _silent or not _streams.has(sound):
		return
	var bus := _prepare_bus(sound)
	for voice in _local:
		if not voice.playing:
			voice.bus = bus
			voice.stream = _streams[sound]
			voice.volume_db = volume_db
			voice.pitch_scale = pitch
			voice.play()
			return

func play_3d(sound: StringName, pos: Vector3, volume_db := 0.0, pitch := 1.0) -> void:
	if _silent or not _streams.has(sound):
		return
	# A simultaneous cluster of impacts should read as one event, not a stack of transients.
	var impact := sound in IMPACTS
	if impact:
		var frame := Engine.get_physics_frames()
		if _impact_frame.get(sound, -1) == frame:
			return
		_impact_frame[sound] = frame
	var bus := _prepare_bus(sound)
	for voice in _world:
		if not voice.playing:
			voice.bus = bus
			voice.global_position = pos
			voice.unit_size = 5.0 if impact else 8.0
			voice.max_distance = 42.0 if impact else 75.0
			voice.stream = _streams[sound]
			voice.volume_db = volume_db - 2.0
			voice.max_db = voice.volume_db
			voice.pitch_scale = pitch
			voice.play()
			return
