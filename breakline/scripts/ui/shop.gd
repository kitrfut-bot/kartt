extends Control

const Catalog := preload("res://scripts/weapons/catalog.gd")
const UI := preload("res://scripts/ui/ui.gd")
const CATEGORIES := {"ump": "SMG", "mp40": "SMG", "m590": "SHOTGUN", "m1887": "SHOTGUN", "mag7": "SHOTGUN", "awm": "SNIPER"}

var _id: String
var _loadout := false
var _back: Callable
var _connect: Callable
var _model: Node3D

func open(loadout: bool, back: Callable, connect_action: Callable) -> void:
	_back = back
	_connect = connect_action
	_id = Net.profile.get("equipped", "ump")
	_loadout = loadout
	Net.profile_changed.connect(_build)
	_build()

func _build() -> void:
	if not is_inside_tree():
		return
	UI.clear(self)
	var body := UI.window(self, "LOADOUT" if _loadout else "WEAPON SHOP", "backpack" if _loadout else "shopping-bag", Vector2(1100, 704), _back)
	var header: Control = body.get_child(0)
	var wallet := UI.row(header)
	header.move_child(wallet, header.get_child_count() - 2)
	UI.icon(wallet, "coin", 33)
	UI.title(wallet, str(Net.profile.get("coins", "—")), 31)
	var panels := UI.row(body, 20)
	UI.expand(panels, true)
	var items := UI.col(panels, 10)
	items.custom_minimum_size.x = 336
	var inventory: Array = Net.profile.get("owned", ["ump"])
	var active: String = Net.profile.get("equipped", "ump")
	for id in Catalog.ids():
		var spec := Catalog.get_weapon(id)
		var unlocked := inventory.has(id)
		if _loadout and not unlocked:
			continue
		var item := UI.button(items, "", _select.bind(id), "", false, 336, 73)
		item.stripe = id == _id
		item.fill = Color("#2d424e") if id == _id else UI.CARD
		var content := UI.row(item)
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		content.offset_left = 24
		content.offset_right = -20
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.expand(UI.title(content, spec.title, 27))
		if unlocked:
			UI.title(content, "EQUIPPED" if id == active else "OWNED", 20, UI.LIME if id == active else UI.MUTED)
		else:
			UI.icon(content, "coin", 25)
			UI.title(content, str(spec.price), 21)
	UI.spacer(items)
	UI.button(items, "SHOP" if _loadout else "LOADOUT", func():
		_loadout = not _loadout
		_select(active)
	, "shopping-bag" if _loadout else "backpack")
	var view := UI.panel(panels, Color("#192933"), 26, 18)
	UI.expand(view.get_parent())
	var preview := UI.col(view, 10)
	var weapon := Catalog.get_weapon(_id)
	UI.title(preview, CATEGORIES[_id] + "   /   " + ("INVENTORY" if inventory.has(_id) else "LOCKED"), 21, UI.LIME)
	UI.label(preview, weapon.title, 53, Color.WHITE, UI.DISPLAY)
	_preview(preview)
	var reading := UI.row(preview, 28)
	for pair in [["DAMAGE", str(weapon.damage) if weapon.pellets == 1 else "%d × %d" % [weapon.damage, weapon.pellets]], ["MAGAZINE", str(weapon.magazine)], ["RELOAD", "%ss" % weapon.reload_time]]:
		var stat := UI.col(reading, 0)
		UI.expand(stat)
		UI.title(stat, pair[0], 20, UI.MUTED)
		UI.title(stat, pair[1], 32)
	if not Net.online:
		UI.button(preview, "CONNECT TO SERVER", _connect, "globe", true)
	elif active == _id:
		UI.button(preview, "EQUIPPED   /   BACK", _back, "check", true)
	elif inventory.has(_id):
		UI.button(preview, "EQUIP", Net.command.bind("equip", {"id": _id}), "check", true)
	else:
		UI.button(preview, "UNLOCK   /   %d COINS" % weapon.price, _confirm, "lock-keyhole-open", true)

func _select(id: String) -> void:
	_id = id
	_build()

func _confirm() -> void:
	var weapon := Catalog.get_weapon(_id)
	var modal := Control.new()
	UI.full(self, modal)
	var window := UI.window(modal, "CONFIRM PURCHASE", "shopping-bag", Vector2(640, 290), modal.queue_free)
	UI.label(window, "Unlock %s permanently for %d coins?" % [weapon.title, weapon.price], 22)
	var footer := UI.row(window)
	UI.expand(UI.button(footer, "CANCEL", modal.queue_free))
	UI.expand(UI.button(footer, "PURCHASE", func():
		Net.command("buy", {"id": _id})
		modal.queue_free()
	, "check", true))

func _preview(parent: Control) -> void:
	var frame := SubViewportContainer.new()
	frame.stretch = true
	frame.custom_minimum_size = Vector2(530, 225)
	UI.expand(frame, true)
	parent.add_child(frame)
	var viewport := SubViewport.new()
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	frame.add_child(viewport)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-42, -30, 0)
	light.light_energy = 1.4
	viewport.add_child(light)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#bed9ee")
	env.environment.ambient_light_energy = 0.88
	viewport.add_child(env)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.7 if _id == "awm" else 1.25
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.position = Vector3(0.10, 0.04, 2)
	viewport.add_child(camera)
	_model = Catalog.model(_id)
	_model.rotation = Vector3(-0.12, -1.36, 0.1)
	viewport.add_child(_model)
	var tween := create_tween().bind_node(_model).set_loops()
	tween.tween_property(_model, "rotation:y", -1.88, 3.0).set_trans(Tween.TRANS_SINE)
	tween.tween_property(_model, "rotation:y", -1.36, 3.0).set_trans(Tween.TRANS_SINE)
