class_name LoadoutMenu
extends Control

signal purchased(id: StringName)
signal ready_pressed
signal pause_pressed

const UI := preload("res://scripts/game_ui.gd")
const Art := preload("res://scripts/viewmodel_art.gd")

var _rows: Array[Button] = []
var _offers: Array
var _credit: Label
var _timer: Label
var _round: Label
var _name: Label
var _stats: Label
var _buy: Button
var _selected := 0
var _displayed_id := &""
var _owned: Array
var _balance := 0
var _camera: Camera3D
var _stage: SubViewport
var _model: MeshInstance3D
var _armor: TextureRect
var _hint: Label
var _preview: TextureRect
var _shadow: TextureRect

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	UI.shade(self, Color("121510e0"))
	var content := Control.new()
	UI.place(self, content, -552, -313, 1104, 626, 0.5, 0.5)
	UI.place(content, UI.label("LOADOUT", 64, UI.DISPLAY), 2, -5, 260, 82)
	_round = UI.label("", 25, UI.BOLD, UI.MUTED)
	UI.place(content, _round, 252, 17, 280, 44)
	_timer = UI.label("", 28, UI.BOLD, UI.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	UI.place(content, _timer, 492, 6, 144, 62)
	UI.place(content, UI.symbol("coin", HUD.GOLD), 842, 21, 31, 31)
	_credit = UI.label("", 36, UI.BOLD, HUD.GOLD)
	UI.place(content, _credit, 884, 4, 116, 62)
	UI.place(content, UI.button("", pause_pressed.emit, false, 27, "pause"), 1030, 4, 74, 65)
	UI.place(content, UI.panel(UI.LINE), 0, 88, 1104, 1)
	_offers = Catalog.items()
	for i in _offers.size():
		var item: Dictionary = _offers[i]
		var b := UI.button("", _select.bind(i))
		b.name = item.id
		b.focus_entered.connect(_select.bind(i))
		UI.place(content, b, 0, 114 + i * 104, 454, 94)
		var title := UI.label(item.name.to_upper(), 31)
		UI.place(b, title, 24, 5, 273, 48)
		var detail: String = "50 protection" if item.id == Catalog.ARMOR_ID else str(item.info)
		UI.place(b, UI.label(detail, 19, UI.BODY, UI.MUTED), 25, 47, 292, 36)
		var cost := UI.label("", 25, UI.BOLD, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
		cost.name = "Price"
		UI.place(b, cost, 297, 17, 132, 58)
		_rows.append(b)
	_build_preview(content)
	_buy = UI.button("BUY", _purchase, false, 27)
	UI.place(content, _buy, 480, 530, 301, 94)
	UI.place(content, UI.button("READY", ready_pressed.emit, true, 34, "check"), 800, 530, 304, 94)

func _build_preview(content: Control) -> void:
	var plate := UI.panel(UI.INK, UI.LINE)
	UI.place(content, plate, 480, 114, 624, 396)
	var mat := TextureRect.new()
	mat.texture = preload("res://art/field/canvas.webp")
	mat.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	UI.place(plate, mat, 0, 0, 624, 396)
	var gradient := GradientTexture2D.new()
	gradient.fill_to = Vector2.DOWN
	gradient.gradient = Gradient.new()
	gradient.gradient.offsets = PackedFloat32Array([0.0, 0.30, 0.55, 0.90, 1.0])
	gradient.gradient.colors = PackedColorArray([Color("151910d9"), Color("19191200"),
			Color("14151000"), Color("14160fe4"), Color("141610ed")])
	var edges := TextureRect.new()
	edges.texture = gradient
	UI.place(plate, edges, 0, 0, 624, 396)
	_name = UI.label("", 43, UI.DISPLAY)
	UI.place(plate, _name, 30, 14, 540, 60)
	_stats = UI.label("", 22, UI.BODY, UI.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	UI.place(plate, _stats, 12, 306, 600, 42)
	_hint = UI.label("", 20, UI.BODY, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	UI.place(plate, _hint, 12, 344, 600, 38)
	_armor = TextureRect.new()
	_armor.texture = preload("res://art/field/vest.webp")
	_armor.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_armor.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	UI.place(plate, _armor, 159, 47, 306, 272)
	_stage = SubViewport.new()
	_stage.size = Vector2i(768, 348)
	_stage.transparent_bg = true
	_stage.own_world_3d = true
	_stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_stage)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = 0.54
	_camera.far = 8.0
	_stage.add_child(_camera)
	_camera.look_at_from_position(Vector3(-2, 0.50, -0.86), Vector3.ZERO)
	_shadow = TextureRect.new()
	_shadow.texture = _stage.get_texture()
	_shadow.modulate = Color(0.02, 0.02, 0.01, 0.39)
	_shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	UI.place(plate, _shadow, 25, 76, 580, 263)
	_preview = TextureRect.new()
	_preview.texture = _stage.get_texture()
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	UI.place(plate, _preview, 22, 64, 580, 263)

func show_offers(credits: int, owned: Array, round_text: String) -> void:
	_round.text = round_text
	show()
	_selected = 0
	refresh(credits, owned)
	_rows[0].grab_focus()

func set_timer(value: String, urgent: bool) -> void:
	_timer.text = value
	_timer.modulate = HUD.RED if urgent else UI.PAPER

func refresh(credits: int, owned: Array) -> void:
	_owned = owned
	_balance = credits
	_credit.text = str(credits)
	for i in _offers.size():
		var item: Dictionary = _offers[i]
		var price: Label = _rows[i].get_node("Price")
		var have: bool = item.id == Catalog.SIDEARM_ID or owned.has(item.id)
		price.text = "EQUIPPED" if have else str(item.price)
		price.modulate = Color("cdd9a2") if have else (UI.MUTED if item.price > credits else HUD.GOLD)
	_select(_selected)

func _select(index: int) -> void:
	_selected = index
	for i in _rows.size():
		var style := UI.box(UI.TILE, UI.GOLD, 2, 2) if index == i else UI.box(UI.PANEL, UI.LINE)
		_rows[i].add_theme_stylebox_override("normal", style)
	var item: Dictionary = _offers[index]
	var armor: bool = item.id == Catalog.ARMOR_ID
	_name.text = item.name.to_upper()
	_stats.text = "Absorbs half of incoming damage, up to 50 points" if armor else item.info
	var sidearm: bool = item.id == Catalog.SIDEARM_ID
	var have := sidearm or _owned.has(item.id)
	var locked: bool = _balance < item.price
	_buy.disabled = have or locked
	_buy.text = "EQUIPPED" if have else ("NEED %d MORE" % (item.price - _balance) if locked else "BUY   /   %d" % item.price)
	_hint.text = "Equipped for this round" if have else ("Armor lasts one round" if armor else "Replaces your primary for this round")
	if sidearm:
		_hint.text = "Free sidearm · Available every round"
	if _displayed_id == item.id:
		return
	_displayed_id = item.id
	if _model:
		_model.queue_free()
		_model = null
	_armor.visible = armor
	_preview.visible = not armor
	_shadow.visible = not armor
	if not armor:
		_camera.size = 0.98 if sidearm else 0.54
		_model = Art.preview(item.id)
		_stage.add_child(_model)
		_stage.render_target_update_mode = SubViewport.UPDATE_ONCE

func _purchase() -> void:
	purchased.emit(_offers[_selected].id)
	_rows[_selected].grab_focus()

func focus_selected() -> void:
	_rows[_selected].grab_focus()
