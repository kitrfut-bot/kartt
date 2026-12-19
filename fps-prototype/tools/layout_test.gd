extends Control

const HudEditor := preload("res://scripts/hud_editor.gd")
const Layout := preload("res://scripts/touch_layout.gd")
var editor := HudEditor.new()
var failures := 0
var underlying_presses := 0
var closes := 0

func check(ok: bool, label: String) -> void:
	if ok:
		print("ok ", label)
	else:
		failures += 1
		printerr("FAIL ", label)

func click(pos: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = pos
		event.pressed = pressed
		get_viewport().push_input(event, true)

func drag(from: Vector2, to: Vector2) -> void:
	for i in 3:
		var event = InputEventScreenDrag.new() if i == 1 else InputEventScreenTouch.new()
		event.index = 2
		event.position = from if i == 0 else to
		if i != 1:
			event.pressed = i == 0
		get_viewport().push_input(event, true)

func finger(pos: Vector2, pressed: bool, index := 1) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = pos
	event.pressed = pressed
	get_viewport().push_input(event, true)
	Input.flush_buffered_events()

func tap(pos: Vector2) -> void:
	finger(pos, true)
	finger(pos, false)

func check_controls(touch: TouchControls) -> void:
	var player := Player.new()
	player.weapons = WeaponController.new()
	player.add_child(player.weapons)
	player.weapons.weapons.assign([Catalog.weapon(&"rifle"), Catalog.weapon(&"pistol")])
	touch.bind(player)
	touch.set_active(true)
	var buttons := touch._layout(size)
	var run: Vector2 = buttons[&"run"][0]
	var u := size.y / 720.0
	check(not buttons.has(&"shoulder") and touch._button_at(Vector2(257, 62) * u, size) == &"",
			"old camera arrows have no hit area")
	player.rules.camera_mode = 1
	check(not touch._layout(size).has(&"view_toggle") and touch._button_at(buttons[&"view_toggle"][0], size) == &"",
			"locked perspective has no view toggle or hit area")
	player.rules.camera_mode = 0
	player.third_person = true
	finger(buttons[&"free_look"][0], true)
	touch._physics_process(TouchControls.EYE_TAP_TIME)
	finger(buttons[&"free_look"][0], false)
	check(not Input.is_action_pressed("free_look") and not Input.is_action_just_pressed("shoulder"),
			"stationary hold ends without a shoulder swap")
	finger(buttons[&"free_look"][0], true)
	finger(buttons[&"lean_left"][0], true, 2)
	finger(buttons[&"prone"][0], true, 3)
	check(Input.is_action_pressed("free_look") and Input.is_action_pressed("lean_left") and touch._look_id == -1,
			"eye and lean are held independently and take priority over look drag")
	touch.set_active(false)
	Input.flush_buffered_events()
	check(not Input.is_action_pressed("free_look") and not Input.is_action_pressed("lean_left")
			and not Input.is_action_just_pressed("shoulder") and not Input.is_action_just_pressed("prone"),
			"opening a menu cancels held actions without producing taps")
	touch.set_active(true)
	var home := Layout.STICK_HOME * u
	var other := Vector2(132, 391) * u
	finger(other, true)
	check(touch._stick_origin.is_equal_approx(other), "dynamic stick starts at finger")
	touch._move_stick(other - Vector2(0, 135) * u, size)
	check(touch._stick_origin.is_equal_approx(other - Vector2(0, 40) * u), "dynamic stick follows the thumb")
	finger(other, false)
	Settings.fixed_joystick = true
	finger(other, true)
	check(touch._stick_id == -1, "fixed stick ignores touches away from its base")
	finger(other, false)
	var far := home - Vector2(0, 135) * u
	finger(home, true)
	touch._move_stick(far, size)
	check(touch._stick_origin == home and touch._stick_vec.is_equal_approx(Vector2.UP), "fixed stick clamps at the rim")
	touch._physics_process(0.75)
	finger(far, false)
	check(not Input.is_action_pressed("move_forward") and not Input.is_action_pressed("sprint"), "short sprint stops on release")
	finger(home, true)
	touch._move_stick(far, size)
	touch._physics_process(TouchControls.LOCK_AFTER)
	finger(far, false)
	check(Input.is_action_pressed("move_forward") and Input.is_action_pressed("sprint"), "sustained sprint locks after thumb release")
	tap(home)
	check(not Input.is_action_pressed("move_forward") and not Input.is_action_pressed("sprint"), "new stick touch stops auto-run")
	finger(home, true)
	touch._move_stick(far, size)
	touch._physics_process(TouchControls.LOCK_AFTER)
	touch._move_stick(home, size)
	finger(home, false)
	check(not Input.is_action_pressed("move_forward") and not touch._run_locked, "pulling back unlocks before release")
	tap(run)
	check(Input.is_action_pressed("move_forward") and Input.is_action_pressed("sprint"), "run button locks immediately")
	tap(run)
	check(not Input.is_action_pressed("move_forward") and not Input.is_action_pressed("sprint"), "run button toggles off")
	for key in [&"aim", &"fire", &"medkit"]:
		tap(run)
		finger(buttons[key][0], true)
		check(Input.is_action_pressed(key) and not Input.is_action_pressed("sprint")
				and not Input.is_action_pressed("move_forward"), "%s cancels auto-run" % key)
		finger(buttons[key][0], false)
		if key == &"aim":
			tap(buttons[key][0])
		check(not Input.is_action_pressed(key), "%s releases" % key)
	tap(run)
	player.knocked = true
	touch._physics_process(0.1)
	Input.flush_buffered_events()
	check(not Input.is_action_pressed("move_forward") and not touch._run_locked, "knockdown interrupts auto-run")
	player.knocked = false
	tap(run)
	player.weapons.unarmed = true
	touch._physics_process(0.1)
	Input.flush_buffered_events()
	tap(run)
	check(not Input.is_action_pressed("sprint") and not touch._run_locked, "fists cancel and block run lock")
	player.weapons.unarmed = false
	touch.set_enabled(false) # The first tap on devices without touchscreen detection still selects a gun.
	var rack := Vector2(size.x, 0) + TouchControls.Rack.OFFSET
	for i in TouchControls.Rack.ACTIONS.size():
		var action: StringName = TouchControls.Rack.ACTIONS[i]
		var pos: Vector2 = rack + TouchControls.Rack.SLOTS[i].get_center()
		finger(pos, true)
		check(Input.is_action_pressed(action) and touch._look_id == -1, "%s tap reaches the weapon rack" % action)
		finger(pos, false)
		check(not Input.is_action_pressed(action), "%s releases" % action)
	var overlap: Vector2 = rack + TouchControls.Rack.SLOTS[0].get_center()
	Layout.apply({&"jump": Vector3(overlap.x / size.x, overlap.y / size.y, 1.0)})
	finger(overlap, true)
	check(Input.is_action_pressed("jump") and not Input.is_action_pressed("weapon_1"), "custom button takes priority over the rack")
	finger(overlap, false)
	Layout.apply({})
	tap(run)
	touch.set_active(false)
	Input.flush_buffered_events()
	check(not Input.is_action_pressed("move_forward") and not Input.is_action_pressed("sprint"), "menu releases auto-run")
	Settings.fixed_joystick = false
	player.free()

func _ready() -> void:
	if not OS.get_cmdline_user_args().has("--test-defaults"):
		printerr("Run with -- --test-defaults to protect your layout.")
		get_tree().quit(1)
		return
	process_mode = PROCESS_MODE_ALWAYS
	var bindings := {&"free_look": KEY_ALT, &"crouch": KEY_CTRL, &"prone": KEY_Z, &"lean_left": KEY_Q,
			&"lean_right": KEY_X, &"view_toggle": KEY_V, &"shoulder": KEY_C, &"revive": KEY_E}
	for key: StringName in bindings:
		var event := InputEventKey.new()
		event.physical_keycode = bindings[key]
		check(InputMap.event_is_action(event, key, true), "%s physical key" % key)
	var under := Button.new()
	add_child(under)
	under.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	under.pressed.connect(func(): underlying_presses += 1)
	var touch := TouchControls.new()
	add_child(touch)
	touch.set_enabled(true)
	touch.set_active(false)
	add_child(editor)
	editor.closed.connect(func(): closes += 1)
	await get_tree().process_frame
	check(not editor.visible and Layout.current().is_empty(), "starts closed with test defaults")
	get_tree().paused = true
	editor.open()
	await get_tree().process_frame
	if OS.get_cmdline_user_args().has("--capture") and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute("/tmp/verify")
		check(get_viewport().get_texture().get_image().save_png("/tmp/verify/hud_editor.png") == OK, "editor screenshot")
	var rect := editor._preview()
	var initial := touch._layout(size)
	for key in [&"run", &"medkit", &"view_toggle", &"free_look", &"lean_left", &"lean_right", &"prone"]:
		var original: Vector2 = initial[key][0]
		var destination := rect.position + (original + Vector2(30, 0)) / size * rect.size
		drag(rect.position + original / size * rect.size, destination)
		check(editor._selected == key and editor._edits.has(key), "%s is editable" % key)
	var badge := Layout.quatra_rect(size, {})
	var spot := Vector2(0.27, 0.34)
	drag(rect.position + badge.get_center() / size * rect.size, rect.position + spot * rect.size)
	check(editor._selected == Layout.QUATRA and editor._edits.has(Layout.QUATRA), "drag selects the Quatra announcement")
	editor._slider.value = 85
	var draft := Layout.quatra_rect(size, editor._edits)
	check(draft.get_center().is_equal_approx(spot * size) and draft.size.is_equal_approx(badge.size * 0.85),
		"Quatra scales around its new centre")
	check(Layout.quatra_rect(size, Layout.current()) == badge, "draft does not move live Quatra")
	var target := Vector2(0.45, 0.66)
	drag(rect.position + initial[&"jump"][0] / size * rect.size, rect.position + target * rect.size)
	check(editor._selected == &"jump" and editor._edits.has(&"jump"), "touch drag selects jump")
	click(editor._slider.get_global_rect().end - Vector2(1, 31))
	check(editor._slider.value == 150, "slider changes size")
	check(initial == touch._layout(size), "draft does not change live controls")
	click(rect.get_center())
	check(underlying_presses == 0 and under.get_focus_mode_with_override() == FOCUS_NONE, "modal shields controls behind it")
	click(editor.get_node("APPLY").get_global_rect().get_center())
	touch.set_active(true)
	check(not editor.visible and closes == 1 and under.get_focus_mode_with_override() == FOCUS_ALL, "apply closes and restores focus")
	check(touch._button_at(target * size, size) == &"jump" and is_equal_approx(touch._layout(size)[&"jump"][1],
			initial[&"jump"][1] * 1.5), "existing touch layer gets resized hit area")
	check(Layout.quatra_rect(size, Layout.current()) == draft and touch._button_at(spot * size, size) == &"",
		"applied announcement does not consume gameplay taps")
	var wide := Vector2(1920, 720)
	check(Layout.quatra_rect(wide, Layout.current()).get_center().is_equal_approx(spot * wide), "Quatra retains its position on wide screens")
	check(touch._layout(size)[&"pause"] == initial[&"pause"], "untouched defaults stay put")
	check(touch._button_at(target * Vector2(1920, 720), Vector2(1920, 720)) == &"jump", "wide landscape scaling")
	touch.set_active(false)
	editor.open()
	drag(rect.position + target * rect.size, Vector2.ZERO)
	var moved: Array = Layout.buttons(size, editor._edits)[&"jump"]
	check(moved[0].x >= moved[1] and moved[0].y >= moved[1], "drag stays inside screen")
	drag(rect.position + spot * rect.size, rect.end + Vector2(200, 100))
	var edge := Layout.quatra_rect(size, editor._edits)
	check(edge.end.x < size.x and edge.end.y < size.y, "Quatra stays inside the screen")
	click(editor.get_node("RESET").get_global_rect().get_center())
	check(editor._edits.is_empty(), "reset clears draft")
	click(editor.get_node("CANCEL").get_global_rect().get_center())
	check(Layout.quatra_rect(size, Layout.current()) == draft, "cancel preserves the applied Quatra position")
	check(touch._button_at(target * size, size) == &"jump" and closes == 2, "cancel discards reset")
	var path := "user://layout_test_%d.cfg" % OS.get_process_id()
	check(Layout.write_file(path, Layout.current()) == OK and Layout.read_file(path) == Layout.current(), "config round trip")
	var old := {&"shoulder": Vector3(0.6, 0.2, 1.0), &"fire": Vector3(0.85, 0.75, 1.25)}
	check(Layout.write_file(path, old) == OK and Layout.read_file(path) == {
			&"free_look": old[&"shoulder"], &"fire": old[&"fire"]}, "legacy shoulder location transfers to eye only")
	editor.open()
	editor._reset()
	editor._apply()
	check(touch._layout(size) == initial and Layout.quatra_rect(size, Layout.current()) == badge, "apply reset restores original layout")
	check(Layout.write_file(path, {}) == OK and Layout.read_file(path).is_empty(), "saved reset replaces config")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	get_tree().paused = false
	check_controls(touch)
	get_tree().quit(failures)
