extends Node

const ArenaEffects := preload("res://scripts/effects/arena_effects.gd")
const FX_SCENE := preload("res://scenes/effects/arena_effects.tscn")
const Catalog := preload("res://scripts/weapons/catalog.gd")
const MUSIC_BUS := &"Music"
const SFX_BUS := &"SFX"
const SFX_TRIM_DB := -2.5

var _clips: Dictionary
var _music: AudioStreamPlayer
var _music_fade: Tween
var _music_bus: int
var _sfx_bus: int
var _music_level := -1.0
var _sound_level := -1.0
var _local: Array[AudioStreamPlayer] = []
var _world: Array[AudioStreamPlayer3D] = []
var _details: Array[AudioStreamPlayer3D] = []
var _fx: ArenaEffects
var _in_lobby := false
var _phase := ""


func _ready() -> void:
	var headless := DisplayServer.get_name() == "headless"
	if Net.dedicated or (headless and not OS.get_cmdline_user_args().has("--audio-test")):
		set_process(false)
		return
	# Load client assets only after Net has chosen the process role.
	var bank: GDScript = load("res://scripts/audio/sound_bank.gd")
	_clips = bank.CUES
	_music_bus = _bus(MUSIC_BUS)
	_sfx_bus = _bus(SFX_BUS)
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -2.0
	AudioServer.add_bus_effect(0, limiter)
	_mix()
	_music = AudioStreamPlayer.new()
	_music.bus = MUSIC_BUS
	_music.stream = bank.MUSIC
	_music.volume_db = -52
	add_child(_music)
	for i in 8:
		var voice := AudioStreamPlayer.new()
		voice.bus = SFX_BUS
		voice.volume_db = SFX_TRIM_DB
		add_child(voice)
		_local.append(voice)
	# Reserve separate voices for quieter sounds so steps never steal a blast.
	for i in 24:
		var voice := AudioStreamPlayer3D.new()
		voice.bus = SFX_BUS
		voice.volume_db = SFX_TRIM_DB
		voice.max_db = SFX_TRIM_DB
		voice.unit_size = 7.0 if i < 16 else 4.5
		add_child(voice)
		if i < 16:
			_world.append(voice)
		else:
			_details.append(voice)
	_fx = FX_SCENE.instantiate()
	add_child(_fx)
	Net.effect.connect(_effect)
	Net.received.connect(_state)


func _bus(bus_name: StringName) -> int:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		index = AudioServer.get_bus_count()
		AudioServer.add_bus()
		AudioServer.set_bus_name(index, bus_name)
	return index


func _process(_delta: float) -> void:
	_mix()


func _mix() -> void:
	if _music_level != Net.prefs.music:
		_music_level = Net.prefs.music
		_volume(_music_bus, _music_level)
	if _sound_level != Net.prefs.sound:
		_sound_level = Net.prefs.sound
		_volume(_sfx_bus, _sound_level)


func _volume(bus: int, level: float) -> void:
	AudioServer.set_bus_mute(bus, level <= 0)
	if level > 0:
		AudioServer.set_bus_volume_linear(bus, minf(level, 1.0))


func _stop_voices() -> void:
	for pool in [_world, _details, _local]:
		for voice in pool:
			voice.stop()


func _exit_tree() -> void:
	if _music:
		_music.stop()
		_stop_voices()
		# The headless driver releases stopped streams on its next mix, not at quit.
		if AudioServer.get_driver_name() == "Dummy" and (_in_lobby or not _phase.is_empty()):
			var drain := clampf(AudioServer.get_time_to_next_mix(), 0.0, 0.1)
			OS.delay_usec(ceili(drain * 1_000_000) + 4000)


func lobby(active: bool) -> void:
	if not _music or _in_lobby == active:
		return
	_in_lobby = active
	_phase = ""
	if _music_fade:
		_music_fade.kill()
	_music_fade = create_tween()
	if active:
		_fx.clear()
		_stop_voices()
		if not _music.playing:
			_music.play()
		_music_fade.tween_property(_music, "volume_db", -2.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		_music_fade.tween_property(_music, "volume_db", -52.0, 0.28)
		_music_fade.tween_callback(_music.stop)


func ui() -> void:
	if _music:
		_center("ui")


func _center(id: String) -> void:
	if _sound_level <= 0 or not _clips.has(id):
		return
	var voice: AudioStreamPlayer = _local.pop_front()
	_local.append(voice)
	voice.stream = _clips[id]
	voice.pitch_scale = randf_range(0.974, 1.026) if id == "ui" or Catalog.WEAPONS.has(id) else 1.0
	voice.play()


func play_at(id: String, pos: Vector3) -> void:
	if not _music or _sound_level <= 0 or _in_lobby:
		return
	var detail := id == "step" or id == "impact"
	var reach := 22.0 if detail else 84.0
	var camera := get_viewport().get_camera_3d()
	if camera and pos.distance_squared_to(camera.global_position) >= reach * reach:
		return
	if detail:
		id += str(randi_range(0, 3 if id == "step" else 2))
	if not _clips.has(id):
		return
	var pool := _details if detail else _world
	var voice: AudioStreamPlayer3D = pool.pop_front()
	pool.append(voice)
	voice.position = pos
	voice.stream = _clips[id]
	voice.max_distance = reach
	voice.pitch_scale = randf_range(0.94, 1.06) if detail else randf_range(0.975, 1.025)
	voice.play()


func _effect(event: Dictionary) -> void:
	if _in_lobby or not get_viewport().get_camera_3d():
		return
	var kind: String = event.type
	var pos: Vector3 = event.pos
	var cue := kind
	_fx.low_quality = Net.prefs.quality == 0
	match kind:
		"shot":
			cue = event.weapon
			var spec := Catalog.get_weapon(cue)
			var end: Vector3 = event.end
			# A ray ending exactly at maximum travel did not strike a surface.
			var impact: bool = spec != null and pos.distance_to(end) < spec.distance - 0.01
			_fx.tracer(pos, end, impact)
			if impact:
				play_at("impact", end)
		"reload":
			cue = event.weapon + "_reload"
		"hit":
			cue = "head" if event.head else "hit"
	if kind != "shot":
		_fx.burst("reload" if kind == "reload" else cue, pos)
	# Keep the local player's cues audible in both camera modes, even on a distant hit.
	if event.id == Net.profile.get("id") and kind not in ["wall", "explosion"]:
		_center(cue)
	else:
		play_at(cue, pos)


func _state(state: Dictionary) -> void:
	if _in_lobby or _phase == state.phase or not get_viewport().get_camera_3d():
		return
	_phase = state.phase
	if _phase != "result" and _phase != "final":
		return
	var player: Dictionary = state.players.get(Net.profile.get("id"), {})
	if player.is_empty():
		return
	if state.winner == -1:
		_center("draw")
	else:
		_center("win" if player.team == state.winner else "loss")
