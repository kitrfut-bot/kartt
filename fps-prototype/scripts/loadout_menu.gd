class_name LoadoutMenu
extends Control

signal purchased(id: StringName)
signal ready_pressed
signal pause_pressed

const UI := preload("res://scripts/game_ui.gd")
const Art := preload("res://scripts/viewmodel_art.gd")
const GrenadeArt := preload("res://scripts/grenade_art.gd")

enum Category { GUNS, THROWABLES, ARMOR }

var _tabs: Array[Button] = []
var _rows: Array[Button] = []
var _categories: Array[int] = []
var _category := -1
var _unlimited: Array[StringName] = []
var _rebuy: Button
var _rebuy_cost := -1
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
var _inspect_time := 0.0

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
	if Net.active_rules().grenades < 0:
		_unlimited.append(&"grenade")
	_build_catalog(content)
	_rebuy = UI.button("", _rebuy_loadout, false, 26)
	_rebuy.add_theme_color_override("font_disabled_color", UI.MUTED)
	_rebuy.name = "Rebuy"
	UI.place(content, _rebuy, 0, 530, 454, 94)
	_build_preview(content)
	_buy = UI.button("BUY", _purchase, false, 27)
	_buy.add_theme_color_override("font_disabled_color", UI.MUTED)
	UI.place(content, _buy, 480, 530, 301, 94)
	UI.place(content, UI.button("READY", ready_pressed.emit, true, 34, "check"), 800, 530, 304, 94)

func _build_catalog(content: Control) -> void:
	var titles := ["GUNS", "THROWABLES", "ARMOR"]
	var widths := [126, 186, 126]
	var x := 0
	for i in titles.size():
		var tab := UI.button(titles[i], _open_category.bind(i), false, 23)
		UI.place(content, tab, x, 114, widths[i], 56)
		x += widths[i] + 8
		_tabs.append(tab)
	_offers = Catalog.items()
	for i in _offers.size():
		var item: Dictionary = _offers[i]
		var category := Category.GUNS
		if item.id == Catalog.ARMOR_ID:
			category = Category.ARMOR
		elif item.id in Catalog.GEAR:
			category = Category.THROWABLES
		var slot := _categories.count(category)
		_categories.append(category)
		var row := UI.button("", _select.bind(i))
		row.add_theme_stylebox_override("normal", UI.box(UI.PANEL, UI.LINE))
		row.name = item.id
		row.focus_entered.connect(_select.bind(i))
		_rows.append(row)
		var title := UI.label(item.name.to_upper(), 27)
		var price := UI.label("", 22, UI.BOLD, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
		price.name = "Price"
		if item.id == Catalog.SIDEARM_ID:
			UI.place(content, row, 0, 458, 454, 52)
			UI.place(row, title, 16, 0, 174, 52)
			UI.place(row, price, 290, 0, 148, 52)
		elif category == Category.GUNS:
			UI.place(content, row, (slot % 2) * 231, 182 + floori(slot / 2.0) * 92, 223, 84)
			UI.place(row, title, 16, 7, 108, 38)
			UI.place(row, price, 118, 7, 89, 38)
			var stats := UI.label(item.info, 17, UI.BOLD, UI.MUTED)
			UI.place(row, stats, 16, 43, 191, 30)
		else:
			UI.place(content, row, 0, 182 + slot * 104, 454, 94)
			UI.place(row, title, 20, 8, 268, 42)
			UI.place(row, price, 290, 0, 144, 94)
			var detail := "+1 charge this round"
			if category == Category.ARMOR:
				detail = "%d protection" % int(Catalog.ARMOR_POINTS)
			elif item.id in _unlimited:
				detail = "Unlimited this round"
			UI.place(row, UI.label(detail, 19, UI.BODY, UI.MUTED), 20, 47, 270, 36)

func _open_category(category: int) -> void:
	_select(_categories.find(category))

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
	if Net.active_rules().map_id == 1:
		var stamp := UI.panel(Color("28291fff"), Color("ad9264"))
		UI.place(plate, stamp, 407, 27, 191, 56)
		UI.place(stamp, UI.label("FOUNDRY 01", 26, UI.DISPLAY, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER), 0, 1, 191, 54)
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
	set_process(false)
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
	_select(0)
	refresh(credits, owned)
	focus_selected()

func set_timer(value: String, urgent: bool) -> void:
	_timer.text = value
	_timer.modulate = HUD.RED if urgent else UI.PAPER

func set_rebuy(cost: int) -> void:
	_rebuy_cost = cost
	_update_rebuy()

func _update_rebuy() -> void:
	var available := _rebuy_cost >= 0 and _owned.is_empty()
	_rebuy.disabled = not available or _balance < _rebuy_cost
	_rebuy.text = "REBUY LAST LOADOUT   /   %d" % _rebuy_cost if available else "REBUY UNAVAILABLE"

func refresh(credits: int, owned: Array) -> void:
	_owned = owned
	_balance = credits
	_credit.text = str(credits)
	_update_rebuy()
	for i in _offers.size():
		var item: Dictionary = _offers[i]
		var price: Label = _rows[i].get_node("Price")
		price.text = str(item.price)
		price.modulate = UI.MUTED if item.price > credits else HUD.GOLD
		if item.id == Catalog.SIDEARM_ID or item.id in _unlimited or owned.has(item.id):
			price.text = "EQUIPPED"
			if item.id == Catalog.SIDEARM_ID:
				price.text = "INCLUDED"
			elif item.id in _unlimited:
				price.text = "UNLIMITED"
			price.modulate = Color("cdd9a2")
	_select(_selected)

func _select(index: int) -> void:
	var category := _categories[index]
	if _category != category:
		_category = category
		for i in _tabs.size():
			UI.decorate(_tabs[i], i == category)
		for i in _rows.size():
			_rows[i].visible = _categories[i] == category
	if index != _selected or _displayed_id == &"":
		_rows[_selected].add_theme_stylebox_override("normal", UI.box(UI.PANEL, UI.LINE))
		_selected = index
		_rows[index].add_theme_stylebox_override("normal", UI.box(UI.TILE, UI.GOLD, 2, 2))
	var item: Dictionary = _offers[index]
	var armor := category == Category.ARMOR
	var sidearm: bool = item.id == Catalog.SIDEARM_ID
	var unlimited: bool = item.id in _unlimited
	var have := sidearm or _owned.has(item.id)
	var locked: bool = _balance < item.price
	_name.text = item.name.to_upper()
	_stats.text = item.info
	_buy.disabled = have or locked or unlimited
	_buy.text = "EQUIPPED" if have else ("NEED %d MORE" % (item.price - _balance) if locked else "BUY   /   %d" % item.price)
	if unlimited:
		_buy.text = "UNLIMITED"
		_stats.text = "Unlimited charges · No purchase needed"
		_hint.text = "One second between uses"
	elif sidearm:
		_hint.text = "Free sidearm · Available every round"
	elif category == Category.THROWABLES:
		_hint.text = "Bonus charge equipped" if have else "One bonus charge per round"
	elif have:
		_hint.text = "Equipped for this round"
	else:
		_hint.text = "Armor lasts one round" if armor else "Replaces your primary for this round"
	if _displayed_id == item.id:
		return
	_displayed_id = item.id
	if _model:
		_model.queue_free()
		_model = null
	_armor.visible = armor
	_preview.visible = not armor
	_shadow.visible = not armor
	var inspect := Art.has_action(item.id)
	_inspect_time = 0.0
	set_process(inspect)
	if not armor:
		var eye := Vector3(-2, 0.81, -1.37) if inspect else Vector3(-2, 0.50, -0.86)
		_camera.look_at_from_position(eye, Vector3.ZERO)
		_camera.size = 0.48 if inspect else (0.98 if sidearm else 0.54)
		_model = _grenade_preview() if category == Category.THROWABLES else Art.preview(item.id)
		Settings.Evo.apply(_model, item.id, Settings.evo_level(item.id))
		_stage.add_child(_model)
		_stage.render_target_update_mode = SubViewport.UPDATE_ONCE

# Play one short inspection, then leave the viewport cached on mobile.
func _process(delta: float) -> void:
	_inspect_time += delta
	var weight := Art.action_weight(_displayed_id, _inspect_time * 0.42, 0.0)
	Art.pose_action(_model, _displayed_id, weight)
	_stage.render_target_update_mode = SubViewport.UPDATE_ONCE
	if _inspect_time >= 0.56 or not is_visible_in_tree():
		set_process(false)

func _grenade_preview() -> MeshInstance3D:
	var model := GrenadeArt.shell(true)
	var ring := GrenadeArt.pull()
	ring.position = Vector3(0, 0.065, 0.016)
	model.add_child(ring)
	model.scale = Vector3.ONE * 2.72
	model.rotation.y = -1.08
	model.position = -model.get_aabb().get_center() * model.scale
	return model

func _purchase() -> void:
	if not _buy.disabled:
		purchased.emit(_offers[_selected].id)
		focus_selected()

func _rebuy_loadout() -> void:
	if not _rebuy.disabled:
		purchased.emit(&"rebuy")
		focus_selected()

func focus_selected() -> void:
	_rows[_selected].grab_focus()
