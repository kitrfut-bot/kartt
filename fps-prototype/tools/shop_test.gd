## godot --path . res://tools/shop_test.tscn -- --capture
extends Node

var _menu := LoadoutMenu.new()
var _failures := 0
var _requests: Array[StringName] = []

func _check(ok: bool, label: String) -> void:
	if ok:
		print("ok ", label)
	else:
		_failures += 1
		printerr("FAIL ", label)

func _click(button: Button) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = button.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		get_viewport().push_input(event, true)

func _capture(name_suffix := "") -> void:
	if "--capture" not in OS.get_cmdline_user_args() or DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute("/tmp/verify")
	await RenderingServer.frame_post_draw
	var path := "/tmp/verify/shop%s.png" % name_suffix
	_check(get_viewport().get_texture().get_image().save_png(path) == OK, path)

func _ready() -> void:
	var backdrop := TextureRect.new()
	backdrop.texture = preload("res://art/field/vista.webp")
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_menu)
	_menu.purchased.connect(func(id: StringName): _requests.append(id))
	_menu.ready_pressed.connect(func(): _requests.append(&"ready"))
	_menu.pause_pressed.connect(func(): _requests.append(&"pause"))
	_menu.set_timer("00:15", false)
	_menu.set_rebuy(-1)
	_menu.show_offers(1000, [], "ROUND 01    /    FIRST TO 4")
	await get_tree().process_frame
	_click(_menu._rebuy)
	_check(_menu._rebuy.disabled and _requests.is_empty(), "no rebuy on first round")
	_menu.set_rebuy(1250)
	_click(_menu._rebuy)
	_check(_menu._rebuy.disabled and _requests.is_empty(), "insufficient balance blocks rebuy")
	_menu.show_offers(1550, [], "ROUND 02    /    FIRST TO 4")
	_check(not _menu._rebuy.disabled and "1250" in _menu._rebuy.text, "affordable rebuy shows cost")
	await _capture()
	var guns := Catalog.WEAPON_IDS + [Catalog.SIDEARM_ID]
	for i in guns.size():
		_click(_menu._rows[i])
		var item: Dictionary = _menu._offers[i]
		_check(item.id == guns[i] and _menu._name.text == item.name.to_upper()
				and _menu._model != null and _menu._model.mesh != null and _menu._stats.text == item.info,
				"preview and stats: %s" % guns[i])
	_click(_menu._buy)
	_check(_menu._buy.disabled and _requests.is_empty(), "included pistol is inspection only")
	_click(_menu._tabs[1])
	_check(not _menu._rows[0].visible and _menu._displayed_id == &"grenade", "throwables tab")
	await _capture("_grenade")
	_click(_menu._buy)
	_menu.refresh(1400, [&"grenade"])
	_click(_menu._buy)
	_check(_menu._buy.disabled and _menu._rebuy.disabled and _requests == [&"grenade"],
			"one bonus charge; purchase disables rebuy")
	_click(_menu.find_child("wall", true, false))
	await _capture("_wall")
	_click(_menu._buy)
	_check(_requests.pop_back() == &"wall", "wall purchase")
	_click(_menu._tabs[2])
	await _capture("_armor")
	_check(_menu._armor.visible and not _menu._preview.visible and _menu._model == null, "armor preview")
	_click(_menu._buy)
	_check(_requests.pop_back() == &"armor", "armor purchase")
	_click(_menu._tabs[0])
	_check(_menu._rows[0].visible and _menu._preview.visible and not _menu._armor.visible, "guns tab")
	_menu._select(_menu._offers.size() - 1)
	_check(_menu._rows[-1].visible and _menu._armor.visible, "global selection switches category")
	_menu.set_rebuy(1250)
	_menu.show_offers(1250, [], "ROUND 03")
	_check(_menu._rows[0].has_focus(), "opening restores guns and focus")
	_click(_menu._rebuy)
	_menu.refresh(0, [&"rifle", &"armor"])
	_click(_menu._rebuy)
	_check(_requests.pop_back() == &"rebuy" and _requests == [&"grenade"] and _menu._buy.disabled,
			"rebuy emits once and refreshes equipped items")
	_click(_menu.find_child("pause", true, false))
	_click(_menu.find_child("READY", true, false))
	_check(_requests == [&"grenade", &"pause", &"ready"], "pause and ready")
	_menu.queue_free()
	await get_tree().process_frame
	Settings.practice.grenades = -1
	Settings.practice.walls = -1
	_menu = LoadoutMenu.new()
	add_child(_menu)
	_menu.show_offers(1000, [], "ROUND 01")
	_click(_menu._tabs[1])
	_check(_menu._buy.disabled and _menu._buy.text == "UNLIMITED", "no bonus grenade for unlimited supply")
	_click(_menu.find_child("wall", true, false))
	_check(_menu._displayed_id == &"wall" and _menu._buy.disabled, "no bonus wall for unlimited supply")
	if DisplayServer.get_name() != "headless":
		await get_tree().create_timer(0.35).timeout
	get_tree().quit(1 if _failures else 0)
