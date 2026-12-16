class_name GameUI
extends RefCounted

const DISPLAY := preload("res://art/fonts/BarlowCondensed-Black.ttf")
const BOLD := preload("res://art/fonts/BarlowCondensed-Bold.ttf")
const BODY := preload("res://art/fonts/Barlow-SemiBold.ttf")
const GOLD := Color("eeb444")
const INK := Color("151711")
const PAPER := Color("f5f1e5")
const MUTED := Color("c3c0af")
const LINE := Color("666759")
const PANEL := Color("252923")
const TILE := Color("404638")

static func place(parent: Node, child: Control, x: float, y: float, w: float, h: float,
		ax := 0.0, ay := 0.0) -> void:
	parent.add_child(child)
	child.anchor_left = ax
	child.anchor_right = ax
	child.anchor_top = ay
	child.anchor_bottom = ay
	child.offset_left = x
	child.offset_top = y
	child.offset_right = x + w
	child.offset_bottom = y + h

static func label(value: String, pixels: int, font := BOLD, color := PAPER,
		align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = value
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.horizontal_alignment = align
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", pixels)
	l.add_theme_color_override("font_color", color)
	return l

static func box(bg: Color, border := Color.TRANSPARENT, radius := 2, width := 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 0
	style.content_margin_right = 0
	style.content_margin_top = 0
	style.content_margin_bottom = 0
	return style

static func panel(bg := PANEL, border := Color.TRANSPARENT, radius := 2) -> Panel:
	var result := Panel.new()
	result.add_theme_stylebox_override("panel", box(bg, border, radius))
	return result

static func shade(parent: Node, tint := Color("10130ef0")) -> ColorRect:
	var dim := ColorRect.new()
	dim.color = tint
	parent.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return dim

static func icon(key: String) -> Texture2D:
	return load("res://art/icons/%s.svg" % key)

static func symbol(key: String, tint := PAPER) -> TextureRect:
	var result := TextureRect.new()
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.texture = icon(key)
	result.modulate = tint
	return result

static func button(value: String, callback: Callable, primary := false, pixels := 26, image := "") -> Button:
	var b := Button.new()
	b.text = value
	if value or image:
		b.name = value.validate_node_name() if value else image
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", BOLD)
	b.add_theme_font_size_override("font_size", pixels)
	if not image.is_empty():
		b.icon = icon(image)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if value.is_empty() else HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_constant_override("icon_max_width", mini(pixels + 1, 30))
		b.add_theme_constant_override("h_separation", 12)
		if not value.is_empty():
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.resized.connect(_align_icon.bind(b))
	decorate(b, primary)
	b.pressed.connect(SFX.play.bind(&"ui_back" if image == "back" else &"ui", -4.0))
	b.pressed.connect(callback)
	return b

static func _align_icon(b: Button) -> void:
	var text_width := b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			b.get_theme_font_size("font_size")).x
	var inset := maxf(0.0, (b.size.x - text_width - b.get_theme_constant("icon_max_width") - 12.0) / 2.0)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.get_theme_stylebox(state).content_margin_left = inset

static func decorate(b: Button, primary: bool) -> void:
	var normal := GOLD if primary else Color("1d211bee")
	var border := Color("f8c965") if primary else Color("979782ab")
	var text := INK if primary else PAPER
	b.add_theme_stylebox_override("normal", box(normal, border))
	b.add_theme_stylebox_override("hover", box(normal.lightened(0.12), text))
	b.add_theme_stylebox_override("pressed", box(normal.darkened(0.16), GOLD))
	b.add_theme_stylebox_override("disabled", box(INK, TILE))
	b.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, PAPER, 2, 2))
	for key in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color",
			"icon_normal_color", "icon_hover_color", "icon_focus_color", "icon_pressed_color"]:
		b.add_theme_color_override(key, text)
	if b.icon and not b.text.is_empty():
		_align_icon(b)
