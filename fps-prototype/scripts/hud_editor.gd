extends Control

signal closed

const UI := preload("res://scripts/game_ui.gd")
const Layout := preload("res://scripts/touch_layout.gd")
const HINT := "Drag the kill feed, Quatra or a button. Use Size to resize it."
const NAMES := {Layout.FEED: "KILL FEED", &"view_toggle": "CAMERA", &"shoulder": "SHOULDER", &"swap": "SWAP"}
const NO_DRAG := -2
const MOUSE := -1

var _announcement := preload("res://scripts/frost_effects.gd").new()
var _edits := {}
var _icons := {}
var _selected := &"fire"
var _pointer := NO_DRAG
var _offset := Vector2.ZERO
var _hint: Label
var _name_label: Label
var _percent: Label
var _slider: HSlider
var _host_focus: int

func _ready() -> void:
	hide()
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	focus_behavior_recursive = FOCUS_BEHAVIOR_ENABLED
	add_child(_announcement)
	for key in Layout.DEFAULTS:
		_icons[key] = UI.icon(key)
	UI.place(self, UI.label("HUD EDITOR", 44, UI.DISPLAY), -560, 4, 320, 70, 0.5)
	_hint = UI.label(HINT, 22, UI.BODY, UI.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	UI.place(self, _hint, -280, 4, 840, 70, 0.5)
	_name_label = UI.label("", 27, UI.BOLD, UI.GOLD)
	UI.place(self, _name_label, -560, -87, 160, 62, 0.5, 1)
	UI.place(self, UI.label("SIZE", 22, UI.BOLD, UI.MUTED), -410, -87, 60, 62, 0.5, 1)
	_slider = HSlider.new()
	_slider.min_value = Layout.MIN_SCALE * 100
	_slider.max_value = Layout.MAX_SCALE * 100
	_slider.step = 5
	var track := UI.box(UI.LINE)
	track.set_content_margin_all(4)
	_slider.add_theme_stylebox_override("slider", track)
	for state in ["grabber_area", "grabber_area_highlight"]:
		_slider.add_theme_stylebox_override(state, UI.box(UI.GOLD))
	for state in ["grabber", "grabber_highlight"]:
		_slider.add_theme_icon_override(state, UI.icon("knob"))
	_slider.value_changed.connect(_resize_button)
	UI.place(self, _slider, -345, -87, 246, 62, 0.5, 1)
	_percent = UI.label("", 25, UI.BOLD, UI.PAPER, HORIZONTAL_ALIGNMENT_RIGHT)
	UI.place(self, _percent, -91, -87, 68, 62, 0.5, 1)
	UI.place(self, UI.button("RESET", _reset), 31, -88, 144, 64, 0.5, 1)
	UI.place(self, UI.button("CANCEL", close), 217, -88, 150, 64, 0.5, 1)
	UI.place(self, UI.button("APPLY", _apply, true, 26, "check"), 380, -88, 180, 64, 0.5, 1)

func open() -> void:
	if visible:
		return
	if get_parent() is Control:
		_host_focus = get_parent().focus_behavior_recursive
		get_parent().focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
	_edits = Layout.current().duplicate()
	_hint.text = HINT
	show()
	_select(&"fire")
	_slider.grab_focus()

func close() -> void:
	if not visible:
		return
	_pointer = NO_DRAG
	hide()
	if get_parent() is Control:
		get_parent().focus_behavior_recursive = _host_focus
	closed.emit()

func _reset() -> void:
	_edits.clear()
	_select(&"fire")

func _apply() -> void:
	if Layout.apply(_edits) != OK:
		_hint.text = "Could not save layout. Free some storage and try again."
		return
	get_tree().call_group(&"touch_layout_views", "queue_redraw")
	get_tree().call_group(&"kill_feed_views", "_layout_feed")
	close()

func _select(key: StringName) -> void:
	_selected = key
	_name_label.text = NAMES.get(key, String(key).to_upper())
	var edit: Vector3 = _edits.get(key, Vector3.ONE)
	_slider.set_value_no_signal(roundi(edit.z * 100))
	_percent.text = "%d%%" % _slider.value
	queue_redraw()

func _resize_button(value: float) -> void:
	_percent.text = "%d%%" % value
	var centre: Vector2
	if _selected in [Layout.QUATRA, Layout.FEED]:
		centre = Layout.announcement_rect(_selected, size, _edits).get_center()
	else:
		centre = Layout.buttons(size, _edits)[_selected][0]
	_place_item(centre, value / 100.0)

func _place_item(centre: Vector2, factor: float) -> void:
	if _selected in [Layout.QUATRA, Layout.FEED]:
		centre = Layout.announcement_bounds(_selected, size, centre, factor).get_center()
	else:
		var radius: float = Layout.DEFAULTS[_selected].z * factor * size.y / 720.0
		centre = Layout.clamp_centre(centre, size, radius)
	_edits[_selected] = Vector3(centre.x / size.x, centre.y / size.y, factor)
	queue_redraw()

# Leave all four edges accessible by fitting the whole play area between the toolbars.
func _preview() -> Rect2:
	var ratio := minf((size.x - 64.0) / size.x, (size.y - 194.0) / size.y)
	var extent := size * ratio
	return Rect2((size - extent) * 0.5 - Vector2(0, 16), extent)

func _gui_input(event: InputEvent) -> void:
	var pointer := MOUSE
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		pointer = event.index
	elif event is InputEventMouseButton:
		if event.button_index != MOUSE_BUTTON_LEFT:
			return
	elif not event is InputEventMouseMotion:
		return
	var rect := _preview()
	var pos: Vector2 = (event.position - rect.position) * size / rect.size
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		if not event.pressed:
			if _pointer == pointer:
				_pointer = NO_DRAG
		elif _pointer == NO_DRAG and rect.has_point(event.position):
			var buttons := Layout.buttons(size, _edits)
			var key := Layout.button_at(pos, buttons)
			var centre: Vector2
			if key != &"":
				centre = buttons[key][0]
			else:
				for item in [Layout.FEED, Layout.QUATRA]:
					var area := Layout.announcement_rect(item, size, _edits)
					if area.has_point(pos):
						key = item
						centre = area.get_center()
						break
			if key != &"":
				_pointer = pointer
				_offset = centre - pos
				_select(key)
	elif _pointer == pointer:
		_place_item(pos + _offset, _slider.value / 100.0)
	accept_event()

func _draw_feed(area: Rect2) -> void:
	var u := area.size.x / Layout.FEED_SIZE.x
	var selected := _selected == Layout.FEED
	draw_rect(area, Color("594323") if selected else UI.INK)
	draw_rect(area, UI.GOLD if selected else UI.LINE, false, 2.0 * u)
	var baseline := area.position + Vector2(16, 35) * u
	draw_string(UI.BOLD, baseline, "KILL FEED", HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(23 * u), UI.GOLD)
	var divider := area.position + Vector2(132, 10) * u
	draw_line(divider, divider + Vector2.DOWN * 32 * u, UI.LINE, 2 * u)
	draw_string(UI.BOLD, baseline + Vector2.RIGHT * 139 * u, "P1 killed B2",
		HORIZONTAL_ALIGNMENT_CENTER, 168 * u, roundi(27 * u), UI.PAPER)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UI.INK)
	var rect := _preview()
	draw_rect(rect, UI.PANEL)
	draw_rect(rect, UI.LINE, false, 2.0)
	draw_set_transform(rect.position, 0, rect.size / size)
	var u := size.y / 720.0
	for i in ceili(size.x / (60 * u)):
		draw_line(Vector2(i * 60 * u, 0), Vector2(i * 60 * u, size.y), Color(UI.LINE, 0.19))
	for i in 12:
		draw_line(Vector2(0, i * 60 * u), Vector2(size.x, i * 60 * u), Color(UI.LINE, 0.19))
	var stick := Vector2(180, 504) * u
	var muted := Color(UI.MUTED, 0.5)
	draw_arc(stick, TouchControls.STICK_R * u, 0, TAU, 64, muted, 2, true)
	draw_circle(stick, 39 * u, Color(UI.MUTED, 0.24))
	draw_string(UI.BOLD, stick + Vector2(-140, 136) * u, "FLOATING STICK", HORIZONTAL_ALIGNMENT_CENTER,
			280 * u, roundi(24 * u), muted)
	_draw_feed(Layout.announcement_rect(Layout.FEED, size, _edits))
	var badge := Layout.announcement_rect(Layout.QUATRA, size, _edits)
	_announcement.preview_quatra(Rect2(rect.position + badge.position * rect.size / size, badge.size * rect.size / size))
	if _selected == Layout.QUATRA:
		draw_rect(badge, Color(UI.GOLD, 0.09))
		draw_rect(badge, UI.GOLD, false, 2.0)
	var buttons := Layout.buttons(size, _edits)
	for key: StringName in buttons:
		var centre: Vector2 = buttons[key][0]
		var radius: float = buttons[key][1]
		var chosen := key == _selected
		var accent := UI.GOLD if chosen else UI.PAPER
		if chosen:
			draw_circle(centre, radius + 9 * u, Color(UI.GOLD, 0.18))
		draw_circle(centre, radius, Color("594323") if chosen else UI.INK)
		draw_arc(centre, radius, 0, TAU, 64, accent, (4 if chosen else 2.5) * u, true)
		var half := Vector2.ONE * radius * 0.45
		draw_texture_rect(_icons[key], Rect2(centre - half, half * 2.0), false, accent)
