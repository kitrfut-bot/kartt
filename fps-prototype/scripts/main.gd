extends Node3D
## Glue: wires the level, player, bots, HUD, touch layer and match rules together, and owns
## pause / input mode / restart. The rules themselves live in match_manager.gd.

@export var auto_start := true           ## false = empty sandbox (used by the automated tests)

@onready var level: Level = $Level
@onready var player: Player = $Player
@onready var bots_root: Node3D = $Bots
@onready var hud: HUD = $HUD
@onready var touch: TouchControls = $Touch
@onready var match_mgr: MatchManager = $MatchManager

var _web_locked := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS          # keep reading the pause key while the tree is paused
	player.teleport(level.blue_spawns[0], 0.0)
	hud.bind(player)
	touch.bind(player)
	touch.enabled_changed.connect(hud.set_touch_layout)
	hud.set_touch_layout(touch.enabled)
	match_mgr.setup(player, level, hud, bots_root)
	var avatar := preload("res://scripts/practice_avatar.gd").new(player.team)
	player.add_child(avatar)
	avatar.setup(player)
	match_mgr.field_gear.thrown.connect(avatar.throw_item)
	match_mgr.buy_menu_changed.connect(func(_open: bool) -> void: _apply_input_mode())
	match_mgr.summary_started.connect(_apply_input_mode)
	match_mgr.match_ended.connect(_on_match_ended)
	player.weapons.shot_fired.connect(_on_shot_fired)
	hud.resume_requested.connect(_set_paused.bind(false))
	hud.restart_requested.connect(_restart)
	hud.lobby_requested.connect(_lobby)
	hud.pause_requested.connect(_set_paused.bind(true))
	SFX.set_menu(false)
	if auto_start:
		match_mgr.start_match()
	_apply_input_mode()

func _unhandled_input(event: InputEvent) -> void:
	if match_mgr.phase == MatchManager.Phase.MATCH_END:
		return
	if event.is_action_pressed("pause"):
		_set_paused(not get_tree().paused)
	elif event.is_action_pressed("debug_toggle"):
		hud.set_debug(not hud.is_debug_visible())
	elif event.is_action_pressed("buy_menu") and not get_tree().paused:
		match_mgr.toggle_buy_menu()

func _physics_process(_delta: float) -> void:
	# Escape releases browser pointer lock before Godot can receive the key.
	if OS.has_feature("web") and not menu_open():
		var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		if _web_locked and not captured:
			_set_paused(true)
		_web_locked = captured
	if hud.is_debug_visible():                       # debug overlay (F3): only built while shown
		var lines := PackedStringArray(["FPS %d   round %d   %s" % [Engine.get_frames_per_second(), match_mgr.round_no, MatchManager.Phase.keys()[match_mgr.phase]]])
		for b in player.world_nodes(&"bots"):
			lines.append((b as Bot).debug_text())
		hud.set_debug_text("\n".join(lines))

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		if match_mgr.phase == MatchManager.Phase.MATCH_END:
			_lobby()
		elif not hud.close_settings():
			_set_paused(not get_tree().paused)
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not get_tree().paused \
			and match_mgr.phase != MatchManager.Phase.MATCH_END:
		_set_paused(true)

## The player's own gunfire is heard by the red squad.
func _on_shot_fired(origin: Vector3, noise_radius: float) -> void:
	Bot.alert_bots(player, origin, noise_radius)

func _on_match_ended(_victory: bool) -> void:
	get_tree().paused = true
	_apply_input_mode()

func menu_open() -> bool:
	return get_tree().paused or hud.is_buy_open() or match_mgr.phase in [MatchManager.Phase.ROUND_END, MatchManager.Phase.MATCH_END]

## Mouse captured and touch controls live only while actually playing: not in a menu, not paused.
func _apply_input_mode() -> void:
	var open := menu_open()
	_web_locked = false
	var mobile := OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open or mobile else Input.MOUSE_MODE_CAPTURED
	touch.set_active(not open)

func _set_paused(on: bool) -> void:
	get_tree().paused = on
	hud.show_pause(on)
	_apply_input_mode()

func _restart() -> void:
	if player.replica:
		_lobby()
		return
	get_tree().paused = false
	get_tree().reload_current_scene()

func _lobby() -> void:
	if player.replica:
		player.replica = false
		Net.leave_room()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/lobby.tscn")
