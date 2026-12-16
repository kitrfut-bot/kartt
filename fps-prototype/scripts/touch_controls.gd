class_name TouchControls
extends CanvasLayer
## On-screen controls for phones and tablets: a floating move stick (left), look-drag on the right
## side, and buttons. Every finger is tracked by its touch index, so move + look + fire work together.
##
## Shown automatically on touch devices, on the first real touch, with `-- --touch`, or via F4.
## Input is injected as normal InputEventActions, so the player, weapons and pause logic don't
## know or care whether a keyboard, pad or finger produced it.
##
## Godot's default "emulate mouse from touch" turns every touch into a left click, which is bound to
## `fire`. While the controls are live it is switched off, and switched back on for menus so their
## buttons stay tappable.

signal enabled_changed(on: bool)

const STICK_R := 95.0                ## stick radius in 720p design pixels (scaled with screen height)
const LOOK_SWEEP := 3.4              ## radians turned per screen-height of finger travel
const STICK_DEADZONE := 0.10         ## gate only; Input.get_vector applies the shaped deadzone
const SPRINT_ON := 0.95
const SPRINT_OFF := 0.85
const BUTTON_ACTIONS := {
	&"view_toggle": &"view_toggle", &"shoulder": &"shoulder",
	&"revive": &"revive", &"grenade": &"grenade", &"wall": &"wall",
	&"fire": &"fire", &"jump": &"jump", &"reload": &"reload",
	&"swap": &"weapon_next", &"pause": &"pause",
}

@export var look_sensitivity := 1.0
@export var auto_show_on_first_touch := true

var enabled := false

var _player: Player
var _ui: Control
var _icons := {}
var _active := true                   ## false while paused or dead
var _stick_id := -1
var _stick_origin := Vector2.ZERO
var _stick_vec := Vector2.ZERO
var _look_id := -1
var _btn_touch := {}                  ## touch index -> button name
var _down := {}                       ## button name -> true while pressed (for drawing)
var _aim_on := false
var _sprint_on := false
var _fire_on := false
var _axis := {&"move_left": 0.0, &"move_right": 0.0, &"move_forward": 0.0, &"move_back": 0.0}

static func device_has_touch() -> bool:
	return DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") \
			or OS.has_feature("web_android") or OS.has_feature("web_ios")

func _ready() -> void:
	layer = 12
	process_mode = Node.PROCESS_MODE_ALWAYS
	for key in _layout(Vector2(1280, 720)):
		_icons[key] = GameUI.icon(key)
	_ui = Control.new()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.draw.connect(_draw_ui)
	add_child(_ui)
	set_enabled(device_has_touch() or OS.get_cmdline_user_args().has("--touch"))

func bind(player: Player) -> void:
	_player = player

func set_enabled(on: bool) -> void:
	if on == enabled and _ui.visible == (on and _active):
		return
	enabled = on
	if not on:
		_release_all()
	_refresh()
	enabled_changed.emit(on)

## Called by the game: false while a menu is open or the player is dead.
func set_active(on: bool) -> void:
	_active = on
	if not on:
		_release_all()
	_refresh()

func _refresh() -> void:
	_ui.visible = enabled and _active
	_ui.queue_redraw()
	Input.emulate_mouse_from_touch = not (enabled and _active)

func _exit_tree() -> void:
	Input.emulate_mouse_from_touch = true

# ------------------------------------------------------------------ layout

func _layout(size: Vector2) -> Dictionary:    # name -> [centre, radius]
	var u := size.y / 720.0
	return {
		&"fire": [Vector2(size.x - 150.0 * u, size.y - 160.0 * u), 72.0 * u],
		&"jump": [Vector2(size.x - 120.0 * u, size.y - 330.0 * u), 42.0 * u],
		&"aim": [Vector2(size.x - 300.0 * u, size.y - 120.0 * u), 46.0 * u],
		&"reload": [Vector2(size.x - 290.0 * u, size.y - 260.0 * u), 38.0 * u],
		&"swap": [Vector2(size.x - 420.0 * u, size.y - 190.0 * u), 36.0 * u],
		&"grenade": [Vector2(size.x - 425.0 * u, size.y - 307.0 * u), 36.0 * u],
		&"revive": [Vector2(size.x - 208.0 * u, size.y - 420.0 * u), 36.0 * u],
		&"wall": [Vector2(size.x - 322.0 * u, size.y - 375.0 * u), 36.0 * u],
		&"view_toggle": [Vector2(173.0 * u, 62.0 * u), 32.0 * u],
		&"shoulder": [Vector2(257.0 * u, 62.0 * u), 32.0 * u],
		&"pause": [Vector2(81.0 * u, 62.0 * u), 36.0 * u],
	}

func _button_at(pos: Vector2, size: Vector2) -> StringName:
	var best := &""
	var best_d := INF
	var layout := _layout(size)
	for button_name: StringName in layout:
		var d := pos.distance_to(layout[button_name][0])
		if d <= layout[button_name][1] * 1.15 and d < best_d:
			best = button_name
			best_d = d
	return best

# ------------------------------------------------------------------ input

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("touch_toggle"):
		set_enabled(not enabled)
		return
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag):
		return
	if not enabled:
		if auto_show_on_first_touch and event is InputEventScreenTouch and event.pressed:
			set_enabled(true)             # a real finger appeared: this is a touch device
		return
	if not _active or _player == null:
		return
	var size := _ui.size
	if _player.dead and event is InputEventScreenTouch and event.pressed:
		if _button_at(event.position, size) != &"pause":
			return
	_ui.queue_redraw()
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			_touch_down(t.index, t.position, size)
		else:
			_touch_up(t.index)
	else:
		_touch_drag(event as InputEventScreenDrag, size)
	get_viewport().set_input_as_handled()

func _touch_down(index: int, pos: Vector2, size: Vector2) -> void:
	var button := _button_at(pos, size)
	if button != &"":
		_press_button(index, button)
	elif pos.x <= size.x * 0.4:
		if _stick_id == -1 and pos.y > size.y * 0.25:
			var u := size.y / 720.0
			_stick_id = index
			_stick_origin = Vector2(
					clampf(pos.x, STICK_R * u + 20.0, size.x * 0.4),
					clampf(pos.y, size.y * 0.4, size.y - STICK_R * u - 20.0))
			_move_stick(pos, size)
	elif _look_id == -1:
		_look_id = index

func _touch_up(index: int) -> void:
	if index == _stick_id:
		_stick_id = -1
		_stick_vec = Vector2.ZERO
		_apply_move(Vector2.ZERO)
	elif index == _look_id:
		_look_id = -1
	elif _btn_touch.has(index):
		_release_button(index)

func _touch_drag(e: InputEventScreenDrag, size: Vector2) -> void:
	if e.index == _stick_id:
		_move_stick(e.position, size)
	elif e.index == _look_id or (_look_id == -1 and _btn_touch.get(e.index) == &"fire"):
		_player.touch_look(e.relative / size.y * LOOK_SWEEP * look_sensitivity * Settings.sensitivity)

func _move_stick(pos: Vector2, size: Vector2) -> void:
	var radius := STICK_R * size.y / 720.0
	var off := pos - _stick_origin
	if off.length() > radius:
		_stick_origin += off - off.limit_length(radius)      # floating base follows the thumb
		off = pos - _stick_origin
	_stick_vec = off / radius
	_apply_move(_stick_vec)

func _apply_move(v: Vector2) -> void:
	var mag := v.length()
	var vv := v if mag >= STICK_DEADZONE else Vector2.ZERO
	_set_axis(&"move_right", maxf(vv.x, 0.0))
	_set_axis(&"move_left", maxf(-vv.x, 0.0))
	_set_axis(&"move_back", maxf(vv.y, 0.0))
	_set_axis(&"move_forward", maxf(-vv.y, 0.0))
	# Pushing the stick to its rim, mostly forward, sprints (with hysteresis so it doesn't flicker).
	if not _sprint_on and mag >= SPRINT_ON and v.y < -0.5:
		_sprint_on = true
		_send(&"sprint", true)
	elif _sprint_on and (mag < SPRINT_OFF or v.y > -0.3):
		_sprint_on = false
		_send(&"sprint", false)

func _set_axis(action: StringName, strength: float) -> void:
	if absf(_axis[action] - strength) > 0.02 or (strength == 0.0 and _axis[action] != 0.0):
		_axis[action] = strength
		_send(action, strength > 0.0, strength)

func _press_button(index: int, button: StringName) -> void:
	_btn_touch[index] = button
	_down[button] = true
	if button == &"aim":                  # aim is a toggle: holding it would take a thumb off the look zone
		_aim_on = not _aim_on
		_send(&"aim", _aim_on)
		return
	if button == &"fire":
		_fire_on = true
	_send(BUTTON_ACTIONS[button], true)

func _release_button(index: int) -> void:
	var button: StringName = _btn_touch[index]
	_btn_touch.erase(index)
	_down.erase(button)
	if button == &"aim":
		return
	if button == &"fire":
		_fire_on = false
	_send(BUTTON_ACTIONS[button], false)

func _release_all() -> void:
	_stick_id = -1
	_look_id = -1
	_stick_vec = Vector2.ZERO
	for button in _btn_touch.values():
		if BUTTON_ACTIONS.has(button) and button not in [&"pause", &"fire"]:
			_send(BUTTON_ACTIONS[button], false)
	_btn_touch.clear()
	_down.clear()
	for a: StringName in _axis:
		_set_axis(a, 0.0)
	if _sprint_on:
		_sprint_on = false
		_send(&"sprint", false)
	if _fire_on or Input.is_action_pressed("fire"):
		_fire_on = false
		_send(&"fire", false)
	if _aim_on:
		_aim_on = false
		_send(&"aim", false)

## Goes through parse_input_event like a real device, so just_pressed behaves exactly as it
## does for keyboard and pad.
func _send(action: StringName, pressed: bool, strength := 1.0) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = pressed
	e.strength = strength if pressed else 0.0
	Input.parse_input_event(e)

# ------------------------------------------------------------------ drawing

func _draw_ui() -> void:
	var size := _ui.size
	var u := size.y / 720.0
	var live := _stick_id != -1
	var base := _stick_origin if live else Vector2(180.0 * u, size.y - 216.0 * u)
	var knob := base + (_stick_vec * STICK_R * u if live else Vector2.ZERO)
	var rim := Color("ffffffaa") if live else Color("ffffff6f")
	_ui.draw_circle(base, STICK_R * u, Color("1416114f"))
	_ui.draw_arc(base, STICK_R * u, 0.0, TAU, 60, rim, 2.5 * u, true)
	_ui.draw_circle(knob, 39.0 * u, Color("e8e6d955"))
	_ui.draw_arc(knob, 39.0 * u, 0, TAU, 48, rim, 3.0 * u, true)
	for i in 2:
		var p := base - Vector2(0, 75 - 10 * i) * u
		var col := GameUI.GOLD if _sprint_on else rim
		_ui.draw_polyline(PackedVector2Array([p + Vector2(-11, 7) * u, p, p + Vector2(11, 7) * u]), col, 3.5 * u, true)

	var layout := _layout(size)
	for key: StringName in layout:
		var c: Vector2 = layout[key][0]
		var r: float = layout[key][1]
		var active := _down.has(key) or (key == &"aim" and _aim_on)
		var color := Color("eebb55df") if active or key == &"fire" else Color("efefdaa6")
		_ui.draw_circle(c, r, Color("c3944491") if active else Color("181b1680"))
		_ui.draw_arc(c, r, 0, TAU, 56, color, 2.5 * u, true)
		if key == &"fire":
			_ui.draw_arc(c, r - 8.0 * u, 0, TAU, 56, Color("ffffff66"), 1.5 * u, true)
		var half := Vector2.ONE * r * 0.45
		_ui.draw_texture_rect(_icons[key], Rect2(c - half, half * 2.0), false, Color("ffffffeb"))
