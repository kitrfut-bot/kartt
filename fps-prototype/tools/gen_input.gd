## One-shot generator: writes the [input] section of project.godot using Godot's own serializer,
## so the format is always correct for the installed version.
##   godot --headless --path . --script res://tools/gen_input.gd
extends SceneTree

func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code          # physical position: WASD stays put on AZERTY/Dvorak
	return e

func _mouse(button: MouseButton) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = button
	return e

func _pad_button(button: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	return e

func _pad_axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	return e

func _add(action: String, events: Array, deadzone := 0.2) -> void:
	for e: InputEvent in events:
		e.device = -1                  # all devices: a binding must not stick to pad 0 (see input-systems skill)
	ProjectSettings.set_setting("input/" + action, {"deadzone": deadzone, "events": events})

func _initialize() -> void:
	_add("move_forward", [_key(KEY_W), _pad_axis(JOY_AXIS_LEFT_Y, -1.0)])
	_add("move_back", [_key(KEY_S), _pad_axis(JOY_AXIS_LEFT_Y, 1.0)])
	_add("move_left", [_key(KEY_A), _pad_axis(JOY_AXIS_LEFT_X, -1.0)])
	_add("move_right", [_key(KEY_D), _pad_axis(JOY_AXIS_LEFT_X, 1.0)])
	_add("look_left", [_pad_axis(JOY_AXIS_RIGHT_X, -1.0)])
	_add("look_right", [_pad_axis(JOY_AXIS_RIGHT_X, 1.0)])
	_add("look_up", [_pad_axis(JOY_AXIS_RIGHT_Y, -1.0)])
	_add("look_down", [_pad_axis(JOY_AXIS_RIGHT_Y, 1.0)])
	_add("jump", [_key(KEY_SPACE), _pad_button(JOY_BUTTON_A)])
	_add("sprint", [_key(KEY_SHIFT), _pad_button(JOY_BUTTON_LEFT_STICK)])
	_add("fire", [_mouse(MOUSE_BUTTON_LEFT), _pad_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)], 0.5)
	_add("aim", [_mouse(MOUSE_BUTTON_RIGHT), _pad_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)], 0.5)
	_add("reload", [_key(KEY_R), _pad_button(JOY_BUTTON_X)])
	_add("weapon_next", [_mouse(MOUSE_BUTTON_WHEEL_DOWN), _pad_button(JOY_BUTTON_RIGHT_SHOULDER)])
	_add("weapon_prev", [_mouse(MOUSE_BUTTON_WHEEL_UP), _pad_button(JOY_BUTTON_LEFT_SHOULDER)])
	_add("weapon_1", [_key(KEY_1)])
	_add("weapon_2", [_key(KEY_2)])
	_add("fists", [_key(KEY_3), _pad_button(JOY_BUTTON_RIGHT_STICK)])
	_add("medkit", [_key(KEY_H), _pad_button(JOY_BUTTON_DPAD_RIGHT)])
	_add("pause", [_key(KEY_ESCAPE), _pad_button(JOY_BUTTON_START)])
	_add("debug_toggle", [_key(KEY_F3)])
	_add("touch_toggle", [_key(KEY_F4)])
	_add("buy_menu", [_key(KEY_B), _pad_button(JOY_BUTTON_Y)])
	_add("grenade", [_key(KEY_G), _pad_button(JOY_BUTTON_DPAD_LEFT)])
	_add("revive", [_key(KEY_E), _pad_button(JOY_BUTTON_B)])
	_add("view_toggle", [_key(KEY_V), _pad_button(JOY_BUTTON_DPAD_UP)])
	_add("shoulder", [_key(KEY_C), _pad_button(JOY_BUTTON_DPAD_DOWN)])
	_add("free_look", [_key(KEY_ALT), _pad_button(JOY_BUTTON_TOUCHPAD)])
	_add("crouch", [_key(KEY_CTRL), _pad_button(JOY_BUTTON_BACK)])
	_add("prone", [_key(KEY_Z), _pad_button(JOY_BUTTON_MISC1)])
	_add("lean_left", [_key(KEY_Q), _pad_button(JOY_BUTTON_PADDLE2)])
	_add("lean_right", [_key(KEY_X), _pad_button(JOY_BUTTON_PADDLE1)])
	var err := ProjectSettings.save()
	print("project.godot saved, error code: ", err)
	quit(err)
