extends Control

signal closed

const UI := preload("res://scripts/game_ui.gd")
const GOLD := Color("ffb329")
const FROST := Color("aeccdc")
const INK := Color("0a121e")
const TINT := [Color("455245"), Color("804833"), Color("355775"), Color("5f8397")]

var _stage: TextureRect
var _selected: StringName
var _index := UI.label("", 22, UI.BOLD, FROST, HORIZONTAL_ALIGNMENT_RIGHT)
var _title := UI.label("", 66, UI.DISPLAY)
var _equip := UI.button("EQUIP", _apply, true, 30)
var _buttons: Array[Button] = []
var _dragging := false
var _fade := GradientTexture2D.new()
var _shade := GradientTexture2D.new()

func open(stage: TextureRect) -> void:
	name = "Characters"
	_stage = stage
	_fade.gradient = Gradient.new()
	_fade.gradient.offsets = PackedFloat32Array([0, 0.40, 0.56, 1])
	_fade.gradient.colors = PackedColorArray([Color("07132212"), Color("07132200"), Color("071322e6"), INK])
	_fade.fill_to = Vector2.RIGHT
	_shade.gradient = Gradient.new()
	_shade.gradient.offsets = PackedFloat32Array([0, 0.20, 0.60, 1])
	_shade.gradient.colors = PackedColorArray([Color("071322f5"), Color("07132200"), Color("07132200"), INK])
	_shade.fill_to = Vector2.DOWN
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var page := Control.new()
	UI.place(self, page, -600, -328, 1200, 656, 0.5, 0.5)
	var area := Control.new()
	area.mouse_default_cursor_shape = CURSOR_DRAG
	area.gui_input.connect(_rotate)
	UI.place(page, area, 0, 78, 646, 572)
	UI.place(page, UI.button("", closed.emit, false, 30, "back"), 0, 0, 62, 60)
	UI.place(page, UI.label("CHARACTER", 48, UI.DISPLAY), 84, -3, 300, 66)
	UI.place(page, UI.panel(Color("b8d8ed60")), 0, 77, 1200, 1)
	UI.place(page, UI.label("SQUAD ROSTER", 22, UI.BOLD, GOLD), 698, 0, 280, 60)
	UI.place(page, _index, 1050, 0, 150, 60)
	for i in Settings.CHARACTERS.size():
		var id: StringName = Settings.CHARACTERS[i]
		var button := UI.button("", _select.bind(id))
		button.name = String(id).capitalize()
		button.accessibility_name = button.name
		button.draw.connect(_draw_portrait.bind(button, i, load("res://art/squads/%s.webp" % id)))
		_buttons.append(button)
		UI.place(page, button, 698 + 258 * (i % 2), 100 + 230 * (i / 2), 244, 216)
	_equip.add_theme_stylebox_override("disabled", UI.box(Color("192c40"), Color("456179")))
	_equip.add_theme_color_override("font_disabled_color", FROST)
	UI.place(page, _equip, 698, 580, 502, 76)
	UI.place(page, _title, 0, 536, 590, 78)
	UI.place(page, UI.symbol("swap", GOLD), 2, 619, 25, 25)
	UI.place(page, UI.label("DRAG TO ROTATE", 18, UI.BOLD, FROST), 36, 615, 226, 33)
	_select(Settings.character)
	_buttons[Settings.CHARACTERS.find(_selected)].grab_focus()

func _draw() -> void:
	draw_texture_rect(_fade, Rect2(Vector2.ZERO, size), false)
	draw_texture_rect(_shade, Rect2(Vector2.ZERO, size), false)

func _draw_portrait(button: Button, index: int, portrait: Texture2D) -> void:
	var id: StringName = Settings.CHARACTERS[index]
	var selected := id == _selected
	var rect := Rect2(Vector2.ZERO, button.size)
	var color: Color = TINT[index]
	button.draw_rect(rect.grow(-2), color.lightened(0.12) if button.is_hovered() else color)
	button.draw_texture_rect(portrait, rect.grow(-2), false)
	button.draw_rect(Rect2(2, 170, 240, 44), Color("071322df"))
	button.draw_string(UI.BOLD, Vector2(14, 201), String(id).to_upper(), HORIZONTAL_ALIGNMENT_LEFT,
			188, 24, GOLD if selected else UI.PAPER)
	if Settings.character == id:
		button.draw_texture_rect(UI.icon("check"), Rect2(198, 178, 29, 29), false, GOLD)
	button.draw_rect(rect.grow(-2), GOLD if selected else Color("d0e2f44d"), false, 4 if selected else 1)

func _select(id: StringName) -> void:
	_selected = id
	_dragging = false
	_stage.preview(id)
	_title.text = String(id).to_upper()
	_index.text = "%02d / %02d" % [Settings.CHARACTERS.find(id) + 1, Settings.CHARACTERS.size()]
	_equip.disabled = id == Settings.character
	_equip.text = "EQUIPPED" if _equip.disabled else "EQUIP"
	for button in _buttons:
		button.queue_redraw()

func _rotate(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
	elif event is InputEventMouseMotion and _dragging:
		_stage.turn(event.relative.x * 0.009)

func _apply() -> void:
	Settings.character = _selected
	Settings.save()
	closed.emit()
