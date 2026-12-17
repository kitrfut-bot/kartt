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

func _ready() -> void:
	if not OS.get_cmdline_user_args().has("--test-defaults"):
		printerr("Run with -- --test-defaults to protect your layout.")
		get_tree().quit(1)
		return
	process_mode = PROCESS_MODE_ALWAYS
	var under := Button.new()
	add_child(under)
	under.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	under.pressed.connect(func(): underlying_presses += 1)
	var touch := TouchControls.new()
	add_child(touch)
	touch.set_enabled(true)
	touch.set_active(false)
	var hud := HUD.new()
	add_child(hud)
	hud.layer = -1  # Keep the standalone editor above the match HUD.
	hud.add_elimination("P1", "B2", "AK-47", false, HUD.BLUE)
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
	var feed := Layout.announcement_rect(Layout.FEED, size, {})
	var feed_spot := Vector2(0.78, 0.2)
	check(hud._feed.position == Layout.FEED_ORIGIN, "original feed location with no saved edits")
	drag(rect.position + feed.get_center() / size * rect.size, rect.position + feed_spot * rect.size)
	check(editor._selected == Layout.FEED, "drag selects the P1 killed B2 feed")
	editor._slider.value = 125
	check(hud._feed.position == Layout.FEED_ORIGIN and hud._feed.scale == Vector2.ONE, "feed draft stays local")
	var badge := Layout.announcement_rect(Layout.QUATRA, size, {})
	var spot := Vector2(0.27, 0.34)
	drag(rect.position + badge.get_center() / size * rect.size, rect.position + spot * rect.size)
	check(editor._selected == Layout.QUATRA and editor._edits.has(Layout.QUATRA), "drag selects the Quatra announcement")
	editor._slider.value = 85
	var draft := Layout.announcement_rect(Layout.QUATRA, size, editor._edits)
	check(draft.get_center().is_equal_approx(spot * size) and draft.size.is_equal_approx(badge.size * 0.85),
		"Quatra scales around its new centre")
	check(Layout.announcement_rect(Layout.QUATRA, size, Layout.current()) == badge, "draft does not move live Quatra")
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
	await get_tree().process_frame
	check(hud._feed.scale == Vector2.ONE * 1.25 and hud._feed.get_global_rect().get_center().is_equal_approx(feed_spot * size),
		"apply moves and scales the existing feed independently of Quatra")
	check(touch._button_at(feed_spot * size, size) == &"", "feed is not a touch action")
	check(not editor.visible and closes == 1 and under.get_focus_mode_with_override() == FOCUS_ALL, "apply closes and restores focus")
	check(touch._button_at(target * size, size) == &"jump" and is_equal_approx(touch._layout(size)[&"jump"][1],
			initial[&"jump"][1] * 1.5), "existing touch layer gets resized hit area")
	check(Layout.announcement_rect(Layout.QUATRA, size, Layout.current()) == draft and touch._button_at(spot * size, size) == &"",
		"applied announcement does not consume gameplay taps")
	var wide := Vector2(1920, 720)
	check(Layout.announcement_rect(Layout.QUATRA, wide, Layout.current()).get_center().is_equal_approx(spot * wide), "Quatra retains its position on wide screens")
	check(Layout.announcement_rect(Layout.FEED, wide, Layout.current()).get_center().is_equal_approx(feed_spot * wide),
		"kill feed stays in the same relative position on wide screens")
	check(touch._layout(size)[&"pause"] == initial[&"pause"], "untouched defaults stay put")
	check(touch._button_at(target * Vector2(1920, 720), Vector2(1920, 720)) == &"jump", "wide landscape scaling")
	touch.set_active(false)
	editor.open()
	drag(rect.position + target * rect.size, Vector2.ZERO)
	var moved: Array = Layout.buttons(size, editor._edits)[&"jump"]
	check(moved[0].x >= moved[1] and moved[0].y >= moved[1], "drag stays inside screen")
	drag(rect.position + spot * rect.size, rect.end + Vector2(200, 100))
	var edge := Layout.announcement_rect(Layout.QUATRA, size, editor._edits)
	check(edge.end.x < size.x and edge.end.y < size.y, "Quatra stays inside the screen")
	click(editor.get_node("RESET").get_global_rect().get_center())
	check(editor._edits.is_empty(), "reset clears draft")
	click(editor.get_node("CANCEL").get_global_rect().get_center())
	check(hud._feed.scale == Vector2.ONE * 1.25 and Layout.current().has(Layout.FEED), "cancel retains feed edits")
	check(Layout.announcement_rect(Layout.QUATRA, size, Layout.current()) == draft, "cancel preserves the applied Quatra position")
	check(touch._button_at(target * size, size) == &"jump" and closes == 2, "cancel discards reset")
	var path := "user://layout_test_%d.cfg" % OS.get_process_id()
	check(Layout.write_file(path, Layout.current()) == OK and Layout.read_file(path) == Layout.current(), "config round trip")
	editor.open()
	drag(rect.position + feed_spot * rect.size, rect.end + Vector2(200, 100))
	editor._slider.value = 150
	editor._apply()
	for i in 5:
		hud.add_elimination("LongPlayerName01", "LongPlayerName02", "MAG-7", true, HUD.GOLD, &"rifle", 7)
	await get_tree().process_frame
	await get_tree().process_frame
	var bounds := hud._feed.get_global_rect()
	check(bounds.end.x < size.x and bounds.end.y < size.y and bounds.position.x > 0 and bounds.position.y > 0,
		"five long Evo rows fit after dragging to the screen edge")
	editor.open()
	editor._reset()
	editor._apply()
	check(touch._layout(size) == initial and Layout.announcement_rect(Layout.QUATRA, size, Layout.current()) == badge, "apply reset restores original layout")
	check(hud._feed.position == Layout.FEED_ORIGIN and hud._feed.scale == Vector2.ONE, "reset restores feed defaults")
	check(Layout.write_file(path, {}) == OK and Layout.read_file(path).is_empty(), "saved reset replaces config")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	get_tree().paused = false
	get_tree().quit(failures)
