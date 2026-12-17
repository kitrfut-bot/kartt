extends RefCounted

const Plate := preload("res://scripts/ui/plate.gd")
const BOLD := preload("res://assets/fonts/BarlowCondensed-Bold.ttf")
const BODY := preload("res://assets/fonts/Inter.ttf")
const DISPLAY := preload("res://assets/fonts/Display.ttf")
const INK := Color("#101920")
const CARD := Color("#1d2c37")
const MUTED := Color("#a4b8c7")
const LIME := Color("#c4fc48")
const ORANGE := Color("#ff804f")
const CYAN := Color("#4cdcef")
const DIM := Color(0.04, 0.08, 0.12, 0.9)

static func style(color: Color, radius := 0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	return box

static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = BODY
	t.default_font_size = 20
	var edit := style(Color("#0a121a"), 3)
	edit.content_margin_left = 16
	edit.content_margin_right = 16
	edit.border_color = Color("#354451")
	edit.set_border_width_all(1)
	t.set_stylebox("normal", "LineEdit", edit)
	var focus := edit.duplicate()
	focus.border_color = LIME
	focus.bg_color = Color.TRANSPARENT
	t.set_stylebox("focus", "LineEdit", focus)
	t.set_color("caret_color", "LineEdit", LIME)
	t.set_color("font_placeholder_color", "LineEdit", MUTED)
	t.set_color("font_color", "Label", Color.WHITE)
	t.set_constant("separation", "HBoxContainer", 12)
	t.set_constant("separation", "VBoxContainer", 12)
	t.set_stylebox("slider", "HSlider", style(Color("#344957"), 4))
	t.set_stylebox("grabber_area", "HSlider", style(LIME, 4))
	t.set_stylebox("grabber_area_highlight", "HSlider", style(LIME.lightened(0.25), 4))
	for key in ["slider", "grabber_area", "grabber_area_highlight"]:
		var track := t.get_stylebox(key, "HSlider")
		track.content_margin_top = 4
		track.content_margin_bottom = 4
	return t

static func full(parent: Node, item: Control) -> Control:
	parent.add_child(item)
	item.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return item

static func place(parent: Node, item: Control, anchor: Vector2, at: Vector2, extent: Vector2) -> Control:
	parent.add_child(item)
	item.anchor_left = anchor.x
	item.anchor_right = anchor.x
	item.anchor_top = anchor.y
	item.anchor_bottom = anchor.y
	item.offset_left = at.x
	item.offset_top = at.y
	item.offset_right = at.x + extent.x
	item.offset_bottom = at.y + extent.y
	return item

static func expand(item: Control, vertical := false) -> Control:
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if vertical:
		item.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return item

static func spacer(parent: Control) -> void:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(expand(c, true))

static func row(parent: Control, gap := 12) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	parent.add_child(h)
	return h

static func col(parent: Control, gap := 12) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	parent.add_child(v)
	return v

static func margin(parent: Control, x := 18, y := 14) -> MarginContainer:
	var m := MarginContainer.new()
	for edge in ["left", "right"]:
		m.add_theme_constant_override("margin_" + edge, x)
	for edge in ["top", "bottom"]:
		m.add_theme_constant_override("margin_" + edge, y)
	parent.add_child(m)
	return m

static func panel(parent: Control, bg := CARD, x := 18, y := 14) -> MarginContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", style(bg, 3))
	parent.add_child(p)
	return margin(p, x, y)

static func label(parent: Node, value: String, px := 20, color := Color.WHITE, font: Font = BODY) -> Label:
	var l := Label.new()
	l.text = value
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l

static func title(parent: Control, value: String, px := 28, color := Color.WHITE) -> Label:
	return label(parent, value, px, color, BOLD)

static func icon(parent: Control, id: String, px := 28, tint := Color.WHITE) -> TextureRect:
	var image := TextureRect.new()
	image.texture = load("res://assets/icons/" + id + ".svg")
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size = Vector2(px, px)
	image.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	image.self_modulate = tint
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	return image

static func button(parent: Control, value: String, action: Callable, symbol := "", primary := false, w := 0, h := 58, px := 25, bevel := 0.0, left := false) -> Button:
	var btn := Plate.new()
	btn.name = value if value.is_valid_identifier() else "Action"
	btn.accent = primary
	btn.fill = LIME if primary else CARD
	btn.bevel = bevel
	btn.custom_minimum_size = Vector2(w, h)
	parent.add_child(btn)
	var pad := margin(btn, 14 + int(bevel), 0)
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line := row(pad, 14)
	line.alignment = BoxContainer.ALIGNMENT_BEGIN if left else BoxContainer.ALIGNMENT_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tint := INK if primary else Color.WHITE
	if not symbol.is_empty():
		icon(line, symbol, mini(34, px + 1), tint)
	if not value.is_empty():
		title(line, value, px, tint)
	btn.pressed.connect(action)
	return btn

static func field(parent: Control, placeholder: String, value := "", limit := 32, secret := false) -> LineEdit:
	var entry := LineEdit.new()
	entry.placeholder_text = placeholder
	entry.max_length = limit
	entry.text = value
	entry.secret = secret
	entry.custom_minimum_size = Vector2(140, 55)
	entry.expand_to_text_length = false
	entry.clear_button_enabled = true
	entry.select_all_on_focus = true
	entry.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_PASSWORD if secret else LineEdit.KEYBOARD_TYPE_DEFAULT
	parent.add_child(expand(entry))
	return entry

static func scroll(parent: Control) -> VBoxContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.follow_focus = true
	parent.add_child(expand(s, true))
	var list := col(s)
	expand(list)
	return list

static func window(parent: Control, caption: String, symbol: String, extent: Vector2, close: Callable) -> VBoxContainer:
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.045, 0.065, 0.64)
	full(parent, shade)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", style(Color("#111c25f7"), 4))
	place(parent, p, Vector2(0.5, 0.5), extent * -0.5, extent)
	var root := col(margin(p, 30, 24), 20)
	var bar := row(root, 16)
	icon(bar, symbol, 34, LIME)
	label(bar, caption, 42, Color.WHITE, DISPLAY)
	spacer(bar)
	button(bar, "", close, "x", false, 56, 54)
	return root

static func clear(parent: Node) -> void:
	for node in parent.get_children():
		parent.remove_child(node)
		node.queue_free()
