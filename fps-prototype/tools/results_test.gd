## godot --path . res://tools/results_test.tscn -- --capture
extends Node

var _hud := HUD.new()
var _failures := 0
var _actions: Array[String] = []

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

func _capture(state: String) -> void:
	if "--capture" not in OS.get_cmdline_user_args() or DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute("/tmp/verify")
	await RenderingServer.frame_post_draw
	var path := "/tmp/verify/results_%s.png" % state
	_check(get_viewport().get_texture().get_image().save_png(path) == OK, path)

func _labels(root: Node) -> Array[String]:
	var labels: Array[String] = []
	for label: Label in root.find_children("*", "Label", true, false):
		labels.append(label.text)
	return labels

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var backdrop := TextureRect.new()
	backdrop.texture = preload("res://art/field/vista.webp")
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_hud)
	_hud.restart_requested.connect(func() -> void: _actions.append("restart"))
	_hud.lobby_requested.connect(func() -> void: _actions.append("lobby"))
	_hud.set_round(5, 4)
	_hud.set_match_score(3, 2)
	_hud.set_timer_text("1:05")
	_hud.set_alive(3, 2)
	_hud.set_coins(1250)
	_hud.set_charges(1, -1)
	_hud._on_health_changed(74, 100)
	_hud._on_armor_changed(55, 100)
	_hud._on_ammo_changed(17, 90, "")
	_hud._weapon_label.text = "AK-47"
	var rows: Array[Dictionary] = []
	var names := ["You", "Iris", "Vex", "Atlas", "Drift", "Echo", "Solar", "Glitch"]
	for i in names.size():
		rows.append({"name": names[i], "team": 0 if i < 4 else 1, "kills": (7 - i) % 4,
				"knocks": (6 + i) % 4, "headshots": (7 - i) % 2, "damage": 382 - i * 47, "mvp": i == 0})
	for i in 5:
		_hud.add_feed(str(i), HUD.BLUE)
	_hud.add_elimination("Vex", "Solar", "Grenade", false, HUD.BLUE)
	_hud.add_elimination("Drift", "Atlas", "M590", false, HUD.RED)
	_hud.add_elimination("You", "Echo", "AK-47", true, HUD.GOLD)
	_check(_hud._feed.get_child_count() == 5 and "Echo" in _labels(_hud._feed), "feed caps and shows victim")
	_hud.clear_feed()
	await get_tree().process_frame
	_hud.add_elimination("Vex", "Solar", "Grenade", false, HUD.BLUE)
	_hud.add_elimination("Drift", "Atlas", "M590", false, HUD.RED)
	_hud.add_elimination("You", "Echo", "AK-47", true, HUD.GOLD)
	_hud.set_rescue("HOLD TO REVIVE   /   IRIS", 0.47)
	_check(_hud._rescue.visible and is_equal_approx(_hud._rescue_bar.value, 0.47), "revive progress")
	_hud._reticle.show_hit(false, false)
	_check(_hud._reticle._hit_color() == Color.WHITE, "white body hit")
	_hud._reticle.show_hit(false, true)
	_check(_hud._reticle._hit_color() == Color(1.0, 0.85, 0.2), "gold headshot")
	_hud.show_damage(102, true)
	_check("102" in _labels(_hud._combat), "damage number")
	await _capture("combat")
	_hud._reticle.scope_amount = 1.0
	_hud._reticle.show_hit(true, true)
	_check(_hud._reticle._hit_color() == Color(1.0, 0.2, 0.2), "red kill takes precedence")
	await _capture("scope")
	_hud._reticle.scope_amount = 0.0
	_hud.set_rescue("", 0)
	_check(not _hud._rescue.visible, "rescue can hide")
	await get_tree().create_timer(0.75).timeout
	_check("102" not in _labels(_hud._combat), "damage fades")
	_hud.show_recap("Drift   /   M590   /   94 DMG   HEADSHOT")
	await _capture("recap")
	_check(_hud._recap.visible, "shows recap")
	_hud.show_round_report(0, rows)
	var board := _hud._round_board
	_check(not _hud._recap.visible and board.is_visible_in_tree() and board.title.text == "ROUND WON",
			"summary replaces recap")
	_check(_labels(board._lines.get_child(1)) == ["BLUE", "You", "MVP", "3", "2", "1", "382"],
			"round stats and MVP")
	await _capture("round")
	_hud.show_pause(true)
	_check(not board.is_visible_in_tree(), "pause covers summary")
	_hud.show_pause(false)
	_hud.show_round_report(-1, [rows[0], rows[4]])
	_check(board.title.text == "DRAW" and board._lines.get_child_count() == 3, "draw with small squads")
	await _capture("draw")
	_hud.show_round_report(1, rows)
	_check(board.title.text == "ROUND LOST", "round lost")
	_hud.set_round(6, 4)
	_check(not board.is_visible_in_tree() and _hud._charges.is_visible_in_tree(), "round restores gear HUD")
	_hud.show_recap("Last death")
	_hud.set_round(7, 4)
	_check(not _hud._recap.visible, "round resets recap")
	rows[0].damage = 1248
	_hud.set_final_report(rows)
	_hud.show_match_end(true, 4, 2, 3, 1)
	get_tree().paused = true
	await get_tree().process_frame
	_check(_hud._over_label.text == "VICTORY" and _hud._restart_button.has_focus(), "victory and focus")
	var final := _hud._final_board
	_check("1248" in _labels(final) and final._lines.get_child_count() == 9, "match totals for both squads")
	await _capture("final")
	_click(_hud._restart_button)
	_click(final.find_child("MAIN MENU", true, false))
	_check(_actions == ["restart", "lobby"], "play again and main menu while paused")
	_hud.show_match_end(false, 2, 4, 3, 1)
	_check(_hud._over_label.text == "DEFEAT", "defeat")
	get_tree().paused = false
	if DisplayServer.get_name() != "headless":
		await get_tree().create_timer(0.4).timeout
	get_tree().quit(1 if _failures else 0)
