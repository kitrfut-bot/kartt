class_name TouchControls
extends CanvasLayer
## On-screen controls for phones and tablets: a fixed or dynamic stick (left), look-drag on the right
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

const Layout := preload("res://scripts/touch_layout.gd")
const Rack := preload("res://scripts/weapon_rack.gd")

const STICK_R := 95.0                ## stick radius in 720p design pixels (scaled with screen height)
const STICK_DEADZONE := 0.10         ## gate only; Input.get_vector applies the shaped deadzone
const SPRINT_ON := 0.95
const SPRINT_OFF := 0.85
const LOCK_AFTER := 1.2
const LOCK_FORWARD := -0.8
const RUN_BREAKS := [&"move_back", &"aim", &"fire", &"revive", &"grenade", &"medkit",
		&"crouch", &"prone", &"lean_left", &"lean_right"]
const EYE_TAP_TIME := 0.3
const STANCE_SWIPE := 24.0

static var _icons := {}

@export var look_sensitivity := 1.0
@export var auto_show_on_first_touch := true

var enabled := false

var _player: Player
var _ui: Control
var _active := true                   ## false while paused or dead
var _stick_id := -1
var _stick_origin := Vector2.ZERO
var _stick_vec := Vector2.ZERO
var _look_id := -1
var _btn_touch := {}                  ## touch index -> button name
var _down := {}                       ## button name -> true while pressed (for drawing)
var _eye_origin := Vector2.ZERO
var _eye_tap_left := 0.0
var _stance_y := 0.0
var _crouch_swipe := false
var _third_person := true
var _stance := Player.Stance.STAND
var _lean_side := 0.0
var _standing := true
var _view_locked := false
var _aim_on := false
var _sprint_on := false
var _run_locked := false
var _sprint_time := 0.0
var _unarmed := false
var _medkits := 0
var _heal_progress := 0.0
var _fire_on := false
var _axis := {&"move_left": 0.0, &"move_right": 0.0, &"move_forward": 0.0, &"move_back": 0.0}

static func device_has_touch() -> bool:
	return DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") \
			or OS.has_feature("web_android") or OS.has_feature("web_ios")

func _ready() -> void:
	layer = 12
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ui = Control.new()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.draw.connect(_draw_ui)
	add_child(_ui)
	_ui.add_to_group(&"touch_layout_views")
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
	if enabled:
		_release_all()
	Input.emulate_mouse_from_touch = true

# ------------------------------------------------------------------ layout

func _layout(size: Vector2) -> Dictionary:    # name -> [centre, radius]
	var buttons := Layout.buttons(size, Layout.current())
	if _player:
		if _player.rules.camera_mode != 0:
			buttons.erase(&"view_toggle")
		if not _player.is_standing():
			buttons.erase(&"free_look")
			buttons.erase(&"prone")
		if not _player.is_standing() or _player.stance == Player.Stance.PRONE:
			buttons.erase(&"lean_left")
			buttons.erase(&"lean_right")
	return buttons

func _button_at(pos: Vector2, size: Vector2) -> StringName:
	return Layout.button_at(pos, _layout(size))

# ------------------------------------------------------------------ input

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("touch_toggle"):
		set_enabled(not enabled)
		return
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag):
		if _run_locked or _sprint_time > 0.0:
			for action in RUN_BREAKS:
				if event.is_action_pressed(action):
					_set_run_locked(false)
					break
		return
	if not enabled:
		if auto_show_on_first_touch and event is InputEventScreenTouch and event.pressed:
			set_enabled(true)             # a real finger appeared: this is a touch device
		else:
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
		if t.canceled:
			_release_all()
		elif t.pressed:
			_touch_down(t.index, t.position, size)
		else:
			_touch_up(t.index)
	else:
		_touch_drag(event as InputEventScreenDrag, size)
	get_viewport().set_input_as_handled()

func _touch_down(index: int, pos: Vector2, size: Vector2) -> void:
	var button := _button_at(pos, size)
	if button == &"":
		button = Rack.action_at(pos, size, _player.weapons)
	if button != &"":
		_press_button(index, button, pos)
	elif pos.x <= size.x * 0.4:
		if _stick_id != -1 or pos.y <= size.y * 0.25:
			return
		var u := size.y / 720.0
		if Settings.fixed_joystick:
			_stick_origin = Layout.STICK_HOME * u
			if pos.distance_to(_stick_origin) > STICK_R * u * 1.15:
				return
		else:
			_stick_origin = Vector2(
					clampf(pos.x, STICK_R * u + 20.0, size.x * 0.4),
					clampf(pos.y, size.y * 0.4, size.y - STICK_R * u - 20.0))
		_stick_id = index
		_run_locked = false
		_move_stick(pos, size)
	elif _look_id == -1:
		_look_id = index

func _touch_up(index: int) -> void:
	if index == _stick_id:
		_stick_id = -1
		_stick_vec = Vector2.ZERO
		_apply_move()
	elif index == _look_id:
		_look_id = -1
	elif _btn_touch.has(index):
		_release_button(index)

func _touch_drag(e: InputEventScreenDrag, size: Vector2) -> void:
	var button: StringName = _btn_touch.get(e.index, &"")
	if e.index == _stick_id:
		_move_stick(e.position, size)
	elif button == &"prone":
		if _stance_y - e.position.y >= STANCE_SWIPE * size.y / 720.0:
			_crouch_swipe = true
	elif button == &"free_look":
		if _eye_tap_left > 0.0 and e.position.distance_to(_eye_origin) < size.y / 120.0:
			return
		_eye_tap_left = 0.0
		if _player._looking_around():
			_look(e.relative, size)
	elif not _down.has(&"free_look") and (e.index == _look_id or (_look_id == -1 and button == &"fire")):
		_look(e.relative, size)

func _look(relative: Vector2, size: Vector2) -> void:
	_player.touch_look(relative / size.y * Player.CONFIG.touch_sweep * look_sensitivity * Settings.sensitivity)

func _move_stick(pos: Vector2, size: Vector2) -> void:
	var radius := STICK_R * size.y / 720.0
	var off := (pos - _stick_origin).limit_length(radius)
	if not Settings.fixed_joystick:
		_stick_origin = pos - off      # floating base follows the thumb
	_stick_vec = off / radius
	if _stick_vec.y > LOCK_FORWARD:
		_run_locked = false
		_sprint_time = 0.0
	_apply_move()

func _apply_move() -> void:
	var v := Vector2.UP if _run_locked else _stick_vec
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
	if not _sprint_on:
		_sprint_time = 0.0

func _can_lock_run() -> bool:
	if not _player.can_sprint():
		return false
	for action in RUN_BREAKS:
		if Input.is_action_pressed(action):
			return false
	return true

func _set_run_locked(locked: bool) -> void:
	_run_locked = locked
	_sprint_time = 0.0
	_apply_move()
	_ui.queue_redraw()

func _physics_process(delta: float) -> void:
	if not enabled or not _active or not _player:
		return
	_eye_tap_left = maxf(0.0, _eye_tap_left - delta)
	var standing := _player.is_standing()
	var locked := _player.rules.camera_mode != 0
	var lean := signf(_player.lean_amount)
	if _standing != standing or _view_locked != locked or _stance != _player.stance:
		_standing = standing
		_view_locked = locked
		_stance = _player.stance
		var visible_buttons := _layout(_ui.size)
		for index in _btn_touch.keys():
			var button: StringName = _btn_touch[index]
			if Layout.DEFAULTS.has(button) and not visible_buttons.has(button):
				_release_button(index, true)
		_ui.queue_redraw()
	if _third_person != _player.third_person or _lean_side != lean:
		_third_person = _player.third_person
		_lean_side = lean
		_ui.queue_redraw()
	if _medkits != _player.medkits or _heal_progress != _player.heal_progress or _unarmed != _player.weapons.unarmed:
		_unarmed = _player.weapons.unarmed
		if _aim_on and (_unarmed or _player.healing):
			_aim_on = false
			_send(&"aim", false)
		_medkits = _player.medkits
		_heal_progress = _player.heal_progress
		_ui.queue_redraw()
	if not _sprint_on:
		return
	if not _can_lock_run():
		if _run_locked or _sprint_time > 0.0:
			_set_run_locked(false)
	elif not _run_locked and _stick_vec.y <= LOCK_FORWARD:
		_sprint_time += delta
		if _sprint_time >= LOCK_AFTER:
			_set_run_locked(true)
		_ui.queue_redraw()

func _set_axis(action: StringName, strength: float) -> void:
	if absf(_axis[action] - strength) > 0.02 or (strength == 0.0 and _axis[action] != 0.0):
		_axis[action] = strength
		_send(action, strength > 0.0, strength)

func _press_button(index: int, button: StringName, pos: Vector2) -> void:
	if _down.has(button):
		return
	if button == &"aim" and (_player.weapons.unarmed or _player.healing):
		return
	_btn_touch[index] = button
	_down[button] = true
	if button == &"free_look":
		_eye_origin = pos
		_eye_tap_left = EYE_TAP_TIME
		# A drag can arrive in this same input batch, before queued action events.
		Input.action_press(button)
		return
	if button == &"prone":
		_stance_y = pos.y
		_crouch_swipe = false
		return
	if button == &"run":
		_set_run_locked(not _run_locked and _can_lock_run())
		return
	if button == &"aim":                  # aim is a toggle: holding it would take a thumb off the look zone
		_aim_on = not _aim_on
		_send(&"aim", _aim_on)
		return
	if button == &"fire":
		_fire_on = true
	_send(button, true)

func _tap(action: StringName) -> void:
	_send(action, true)
	_send(action, false)

func _release_button(index: int, canceled := false) -> void:
	var button: StringName = _btn_touch[index]
	_btn_touch.erase(index)
	_down.erase(button)
	if button == &"free_look":
		Input.action_release(button)
		if not canceled and _eye_tap_left > 0.0 and _player.is_standing() and _player.third_person:
			_tap(&"shoulder")
		return
	if button == &"prone":
		if not canceled and _player.is_standing():
			_tap(&"crouch" if _crouch_swipe else &"prone")
		return
	if button in [&"aim", &"run"]:
		return
	if button == &"fire":
		_fire_on = false
	_send(button, false)

func _release_all() -> void:
	_stick_id = -1
	_look_id = -1
	_stick_vec = Vector2.ZERO
	_run_locked = false
	_sprint_time = 0.0
	for index in _btn_touch.keys():
		if _btn_touch[index] not in [&"pause", &"fire"]:
			_release_button(index, true)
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
	e.action = &"weapon_next" if action == &"swap" else action
	e.pressed = pressed
	e.strength = strength if pressed else 0.0
	Input.parse_input_event(e)

# ------------------------------------------------------------------ drawing

static func draw_button_icon(canvas: Control, key: StringName, c: Vector2, r: float, ink: Color,
		third_person := true, stance := Player.Stance.STAND) -> void:
	if key == &"view_toggle":
		canvas.draw_string(GameUI.BOLD, c + Vector2(-1, 0.20) * r, "FPP" if third_person else "TPP",
				HORIZONTAL_ALIGNMENT_CENTER, 2 * r, roundi(0.61 * r), ink)
	elif key == &"free_look":
		var offset := Vector2.DOWN * 0.33 * r
		canvas.draw_arc(c - offset, 0.66 * r, PI / 6, 5 * PI / 6, 24, ink, 0.09 * r, true)
		canvas.draw_arc(c + offset, 0.66 * r, 7 * PI / 6, 11 * PI / 6, 24, ink, 0.09 * r, true)
		canvas.draw_circle(c, 0.18 * r, ink, true, -1, true)
	elif key == &"lean_left" or key == &"lean_right":
		var side := -1.0 if key == &"lean_left" else 1.0
		var wall := c - Vector2(side * 0.50, 0) * r
		var shoulder := c + Vector2(side * 0.14, -0.07) * r
		canvas.draw_line(wall - Vector2.DOWN * 0.53 * r, wall + Vector2.DOWN * 0.53 * r, ink, 0.09 * r, true)
		canvas.draw_circle(c + Vector2(side * 0.30, -0.42) * r, 0.18 * r, ink, true, -1, true)
		canvas.draw_line(c + Vector2(-side * 0.15, 0.54) * r, shoulder, ink, 0.18 * r, true)
		canvas.draw_polyline(PackedVector2Array([c + Vector2(-side * 0.23, 0.12) * r, shoulder,
				c + Vector2(side * 0.43, 0.30) * r]), ink, 0.12 * r, true)
	elif key == &"prone":
		canvas.draw_polyline(PackedVector2Array([c + Vector2(-0.20, -0.52) * r, c + Vector2(0, -0.68) * r,
				c + Vector2(0.20, -0.52) * r]), ink, 0.08 * r, true)
		var swipe := "STAND" if stance == Player.Stance.CROUCH else "CROUCH"
		canvas.draw_string(GameUI.BOLD, c + Vector2(-1, -0.07) * r, swipe,
				HORIZONTAL_ALIGNMENT_CENTER, 2 * r, roundi(0.38 * r), ink)
		if stance == Player.Stance.PRONE:
			canvas.draw_string(GameUI.BOLD, c + Vector2(-1, 0.44) * r, "STAND",
					HORIZONTAL_ALIGNMENT_CENTER, 2 * r, roundi(0.41 * r), ink)
		else:
			canvas.draw_circle(c + Vector2(0.39, 0.18) * r, 0.13 * r, ink, true, -1, true)
			canvas.draw_polyline(PackedVector2Array([c + Vector2(-0.64, 0.45) * r, c + Vector2(-0.12, 0.45) * r,
					c + Vector2(0.17, 0.25) * r, c + Vector2(0.28, 0.45) * r, c + Vector2(0.63, 0.45) * r]),
					ink, 0.11 * r, true)
	elif key == &"run":
		for i in 2:
			var peak := c - Vector2(0, 0.58 - i * 0.26) * r
			canvas.draw_polyline(PackedVector2Array([peak + Vector2(-0.36, 0.22) * r, peak,
					peak + Vector2(0.36, 0.22) * r]), ink, r * 0.1, true)
		canvas.draw_string(GameUI.BOLD, c + Vector2(-1, 0.49) * r, "RUN", HORIZONTAL_ALIGNMENT_CENTER,
				2 * r, roundi(0.51 * r), ink)
	elif key == &"medkit":
		canvas.draw_rect(Rect2(c - Vector2(0.53, 0.32) * r, Vector2(1.06, 0.78) * r), ink, false, r * 0.09)
		canvas.draw_rect(Rect2(c - Vector2(0.2, 0.53) * r, Vector2(0.4, 0.21) * r), ink, false, r * 0.09)
		canvas.draw_rect(Rect2(c - Vector2(0.06, 0.15) * r, Vector2(0.12, 0.44) * r), ink)
		canvas.draw_rect(Rect2(c - Vector2(0.22, -0.01) * r, Vector2(0.44, 0.12) * r), ink)
	else:
		if not _icons.has(key):
			_icons[key] = GameUI.icon(key)
		var half := Vector2.ONE * r * 0.45
		canvas.draw_texture_rect(_icons[key], Rect2(c - half, half * 2.0), false, ink)

func _draw_ui() -> void:
	var size := _ui.size
	var u := size.y / 720.0
	var live := _stick_id != -1
	var base := _stick_origin if live else Layout.STICK_HOME * u
	var knob := base + (_stick_vec * STICK_R * u if live else Vector2.ZERO)
	var rim := Color("ffffffaa") if live else Color("ffffff6f")
	_ui.draw_circle(base, STICK_R * u, Color("1416114f"))
	_ui.draw_arc(base, STICK_R * u, 0.0, TAU, 60, rim, 2.5 * u, true)
	_ui.draw_circle(knob, 39.0 * u, Color("e8e6d955"))
	_ui.draw_arc(knob, 39.0 * u, 0, TAU, 48, rim, 3.0 * u, true)
	for i in 2:
		var p := base - Vector2(0, 75 - 10 * i) * u
		var col := GameUI.GOLD if _sprint_on and not _unarmed and _heal_progress == 0.0 else rim
		_ui.draw_polyline(PackedVector2Array([p + Vector2(-11, 7) * u, p, p + Vector2(11, 7) * u]), col, 3.5 * u, true)

	var layout := _layout(size)
	for key: StringName in layout:
		var c: Vector2 = layout[key][0]
		var r: float = layout[key][1]
		var active := _down.has(key) or (key == &"aim" and _aim_on)
		active = active or (key == &"run" and _run_locked) or (key == &"medkit" and _heal_progress > 0)
		active = active or (key == &"prone" and _stance != Player.Stance.STAND)
		active = active or (key == &"lean_left" and _lean_side < 0.0) or (key == &"lean_right" and _lean_side > 0.0)
		var color := Color("eebb55df") if active or key == &"fire" else Color("efefdaa6")
		_ui.draw_circle(c, r, Color("c3944491") if active else Color("181b1680"))
		_ui.draw_arc(c, r, 0, TAU, 56, color, 2.5 * u, true)
		if key == &"fire":
			_ui.draw_arc(c, r - 8.0 * u, 0, TAU, 56, Color("ffffff66"), 1.5 * u, true)
		var progress := _sprint_time / LOCK_AFTER if key == &"run" else (_heal_progress if key == &"medkit" else 0.0)
		if progress > 0.0:
			_ui.draw_arc(c, r, -PI / 2.0, -PI / 2.0 + TAU * progress, 56, GameUI.GOLD, 5.0 * u, true)
		var empty := key == &"medkit" and _medkits == 0
		var dim := empty or ((_unarmed or _heal_progress > 0.0) and key in [&"run", &"aim", &"fire", &"reload"])
		draw_button_icon(_ui, key, c, r, Color("ffffff70") if dim else Color("ffffffeb"), _third_person, _stance)
		var badge := c + Vector2(0.7, 0.7) * r
		if key == &"medkit":
			_ui.draw_circle(badge, 0.37 * r, GameUI.INK)
			_ui.draw_string(GameUI.BOLD, badge + Vector2(-0.5, 0.17) * r, str(_medkits),
					HORIZONTAL_ALIGNMENT_CENTER, r, roundi(0.5 * r), GameUI.MUTED if empty else GameUI.PAPER)
		elif key == &"run" and _run_locked:
			_ui.draw_circle(badge, 0.37 * r, GameUI.GOLD)
			_ui.draw_arc(badge - Vector2(0, r * 0.06), 0.12 * r, PI, TAU, 16, GameUI.INK, 0.07 * r, true)
			_ui.draw_rect(Rect2(badge - Vector2(0.18, 0.06) * r, Vector2(0.36, 0.25) * r), GameUI.INK)
