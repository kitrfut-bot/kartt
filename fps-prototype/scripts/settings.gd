extends Node

const Evo := preload("res://scripts/frost_evo.gd")
var practice := PracticeRules.new()
var evo_levels := {}
var lobby_gun := &"rifle"
var lobby_level := Evo.EFFECTS.size()

func show_in_lobby(id: StringName, level: int) -> void:
	if id != &"" and (id not in Evo.SKINS or level < 1 or level > Evo.EFFECTS.size()):
		return
	lobby_gun = id
	lobby_level = level if id != &"" else 0
	save()

func evo_level(id: StringName) -> int:
	return evo_levels.get(id, 0)

func equip_evo(id: StringName, level: int) -> void:
	if id not in Evo.SKINS or level < 0 or level > Evo.EFFECTS.size():
		return
	if level == 0:
		evo_levels.erase(id)
	else:
		evo_levels[id] = level
	save()

signal quality_changed
signal audio_changed
signal controls_changed

const CHARACTERS := [&"ranger", &"copper", &"slate", &"frost"]
var character: StringName = CHARACTERS[0]

const PATH := "user://breakline.cfg"
const PRESETS := ["Low", "Medium", "High", "Ultra HDR", "Extreme"]
const SCALES := [0.65, 0.82, 1.0, 1.0, 1.0]
const AA := [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X,
		Viewport.MSAA_2X, Viewport.MSAA_4X]
const FRAME_LIMITS := [30, 60, 90, 120]

var muted := false
var quality := 1 if OS.has_feature("mobile") or OS.has_feature("web") else 2
var frame_limit := 60
var music_volume := 0.55
var effects_volume := 0.85
var ambience_volume := 0.55
var ui_volume := 0.75
var voice_volume := 0.85
var sensitivity := 1.0
var shake := 0.65
var fov := Player.DEFAULT_FOV
var fixed_joystick := false

func _ready() -> void:
	get_tree().quit_on_go_back = false
	var config := ConfigFile.new()
	if not OS.get_cmdline_user_args().has("--test-defaults") and config.load(PATH) == OK:
		restore(config)
	apply_graphics()
	update_mute()

func restore(config: ConfigFile) -> void:
	var choice: Variant = config.get_value("settings", "character", "")
	character = StringName(choice) if choice is String and choice in CHARACTERS else CHARACTERS[0]
	evo_levels = Evo.clean_levels(config.get_value("settings", "evo_levels", {}))
	var gun: Variant = config.get_value("settings", "lobby_gun", "rifle")
	lobby_gun = StringName(gun) if gun is String and (gun == "" or gun in Evo.SKINS) else &"rifle"
	lobby_level = int(_read(config, "lobby_level", Evo.EFFECTS.size(), 1, Evo.EFFECTS.size())) if lobby_gun != &"" else 0
	var mute_value: Variant = config.get_value("settings", "muted", false)
	muted = mute_value is bool and mute_value
	quality = int(_read(config, "quality", quality, 0, PRESETS.size() - 1))
	var limit := int(_read(config, "frame_limit", 60, 30, 120))
	frame_limit = limit if limit in FRAME_LIMITS else 60
	music_volume = _read(config, "music_volume", music_volume)
	effects_volume = _read(config, "effects_volume", effects_volume)
	ambience_volume = _read(config, "ambience_volume", ambience_volume)
	ui_volume = _read(config, "ui_volume", ui_volume)
	voice_volume = _read(config, "voice_volume", voice_volume)
	sensitivity = _read(config, "sensitivity", sensitivity, 0.3, 2.0)
	shake = _read(config, "shake", shake)
	fov = _read(config, "fov", fov, 65.0, 95.0)
	var fixed: Variant = config.get_value("settings", "fixed_joystick", false)
	fixed_joystick = fixed is bool and fixed

func _read(config: ConfigFile, key: String, fallback: float, minimum := 0.0, maximum := 1.0) -> float:
	var value: Variant = config.get_value("settings", key, fallback)
	if (value is float or value is int) and is_finite(float(value)):
		return clampf(float(value), minimum, maximum)
	return fallback

func save(path := PATH) -> void:
	if path == PATH and OS.get_cmdline_user_args().has("--test-defaults"):
		return
	var config := ConfigFile.new()
	config.set_value("settings", "character", String(character))
	config.set_value("settings", "lobby_gun", String(lobby_gun))
	config.set_value("settings", "lobby_level", lobby_level)
	for key in ["evo_levels", "muted", "quality", "frame_limit", "music_volume", "effects_volume", "ambience_volume",
			"ui_volume", "voice_volume", "sensitivity", "shake", "fov", "fixed_joystick"]:
		config.set_value("settings", key, get(key))
	if config.save(path) != OK:
		push_warning("Could not save player preferences.")

func apply_graphics() -> void:
	get_viewport().scaling_3d_scale = SCALES[quality]
	get_viewport().msaa_3d = AA[quality]
	if DisplayServer.get_name() != "headless":
		Engine.max_fps = frame_limit
	quality_changed.emit()

func update_mute() -> void:
	AudioServer.set_bus_mute(0, muted)
