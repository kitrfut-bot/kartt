extends Node

const Evo := preload("res://scripts/frost_evo.gd")
const Gallery := preload("res://scripts/weapons.gd")
const Bloom := preload("res://scripts/frost_bloom.gd")
const Avatar := preload("res://scripts/practice_avatar.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", label)
	else:
		print("ok ", label)

func _ready() -> void:
	var config := ConfigFile.new()
	Settings.evo_levels = {&"rifle":7, &"pistol":2}
	var path := "user://test-evo.cfg"
	Settings.save(path)
	Settings.evo_levels.clear()
	check(config.load(path) == OK, "saved skin preferences")
	Settings.restore(config)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	check(Settings.evo_level(&"rifle") == 7 and Settings.evo_level(&"pistol") == 2, "levels persist independently")
	var data := Evo.clean_levels({"rifle":7.0, "sniper":1.1, "pistol":8, "other":3, "smg":true})
	check(data.size() == 1 and data.get(&"rifle") == 7, "cosmetic roster accepts only valid catalog levels")
	var menu := Gallery.new()
	add_child(menu)
	var toggle := menu.find_child("ShowInLobby", true, false) as Button
	check(toggle.button_pressed, "Evo rifle shown by default")
	menu._select_gun(&"sniper")
	menu._select_level(4, false)
	check(not toggle.button_pressed, "lobby selection follows the displayed weapon and level")
	toggle.pressed.emit()
	Settings.save(path)
	toggle.pressed.emit()
	check(Settings.lobby_gun == &"" and not toggle.button_pressed, "lobby gun can be hidden")
	config.load(path)
	Settings.restore(config)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	check(Settings.lobby_gun == &"sniper" and Settings.lobby_level == 4 and Settings.evo_level(&"sniper") == 0,
			"lobby preview persists without changing match skins")
	for id in Catalog.WEAPON_IDS + [Catalog.SIDEARM_ID]:
		menu.find_child(id, true, false).pressed.emit()
		var complete := true
		for level in range(1, 8):
			menu.find_child("Level%d" % level, true, false).pressed.emit()
			complete = complete and menu._id == id and menu._model.material_override != null
			for i in Evo.EFFECTS.size():
				complete = complete and Evo.unlocked(level, Evo.EFFECTS[i]) == (i < level)
			var layers = menu._effects._playing
			if level == 5:
				var sample: HBoxContainer = menu._effects._sample.get_child(0)
				check(sample.get_child(0).text == "MIZAN" and sample.get_child(2).text == "AMAN"
						and sample.get_child(1).texture.region.position.y == 104 * Evo.SKINS.keys().find(id),
						"%s previews MIZAN and AMAN with the selected weapon" % id)
			elif level == 6:
				check(layers[&"confirm"].gun == id and layers[&"confirm"].tint == Evo.effect_color(id),
						"%s previews its elimination medal" % id)
			elif level == 7:
				check(layers[&"final"].gun == id and layers[&"quatra"].gun == id,
						"%s previews matching final and crown layers" % id)
		check(complete, "%s shows seven cumulative Evo levels" % id)
		var regular := Bloom._build(id, false)
		var final := Bloom._build(id, true)
		check(regular.get_surface_count() == 1 and final.get_surface_count() == 1
				and regular.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] != final.surface_get_arrays(0)[Mesh.ARRAY_VERTEX],
				"%s builds distinct elimination and final geometry" % id)
	menu.queue_free()
	await get_tree().process_frame

	Settings.practice.blue_size = 1
	Settings.practice.red_size = 2
	Settings.practice.knock_revive = false
	var game = preload("res://scenes/main.tscn").instantiate()
	add_child(game)
	var mm: MatchManager = game.match_mgr
	var w: WeaponController = game.player.weapons
	var fx = game.hud._frost
	check(mm.try_buy(&"rifle") and w._models[0].material_override != null, "equipped finish on first-person model")
	for child in game.player.get_children():
		if child is Avatar:
			check(child._evo_level == 7 and child._shotgun != null, "third-person skin matches")
	check(not fx._playing.has(&"switch"), "shop does not trigger switch FX")
	mm.ready_up()
	for bot in game.bots_root.get_children():
		bot.set_physics_process(false)
	w.switch_to(1)
	for i in 22:
		await get_tree().physics_frame
	check(w.current().id == &"pistol" and fx._playing.has(&"switch"), "switch animation on equipped sidearm")
	w.shot_fired.emit(game.player.position, 0.0)
	check(not fx._playing.has(&"spread"), "level two does not play level three effects")
	w._mags[w._index] -= 1
	w.start_reload()
	check(fx._playing.has(&"reload") and not game.hud._reload_bar.visible, "Evo reload replaces the standard bar")
	w.switch_to(0)
	check(not fx._playing.has(&"reload"), "switch cancels the reload effect")
	for i in 22:
		await get_tree().physics_frame
	w.shot_fired.emit(game.player.position, 0.0)
	check(fx._playing.has(&"spread"), "shot triggers the ice burst")
	var first: Bot = game.bots_root.get_child(0)
	var last: Bot = game.bots_root.get_child(1)
	first.take_damage(20, game.player.position, false, game.player)
	check(fx._playing.has(&"hit") and not fx._playing.has(&"confirm"), "hit is not a kill")
	first.take_damage(300, game.player.position, false, game.player)
	check(fx._playing.has(&"confirm") and fx._playing[&"confirm"].gun == &"rifle"
			and not fx._playing.has(&"final") and mm.has_node("FrostBloom"),
		"ordinary elimination uses the rifle signature without a final shot")
	check(game.hud._feed.get_child_count() == 1, "one feed row per kill")
	last.take_damage(300, game.player.position, true, game.player)
	for i in 4:
		await get_tree().physics_frame
	check(fx._playing.has(&"final") and fx._playing.has(&"quatra") and fx.is_visible_in_tree() and mm.phase == mm.Phase.ROUND_END,
		"last enemy triggers Quatra at the round break")
	for i in 150:
		await get_tree().physics_frame
	check(not game.hud._combat.visible and game.hud._round_panel.modulate.a == 1.0, "round results follow the finale")
	check(not mm.has_node("FrostBloom"), "elimination effects expire")
	game.queue_free()
	await get_tree().process_frame
	await _duel()
	await _custom_duel()
	get_tree().quit(int(failures > 0))

func _duel() -> void:
	Settings.practice.red_size = 1
	Settings.evo_levels.clear()
	var game = preload("res://scenes/main.tscn").instantiate()
	add_child(game)
	var w: WeaponController = game.player.weapons
	var fx = game.hud._frost
	game.match_mgr.ready_up()
	w._mags[0] -= 1
	w.start_reload()
	check(game.hud._reload_bar.visible and not fx._playing.has(&"reload"), "standard finish keeps ordinary reload")
	for id in Evo.SKINS:
		Settings.evo_levels[id] = 1
		w.set_loadout(Catalog.weapon(id))
		w._mags[0] -= 1
		w.start_reload()
		var start := Fx._active
		w._tracer(Vector3.ZERO, Vector3.FORWARD * 6, id)
		check(fx._playing.has(&"reload") and Fx._active > start and Fx._slots[start].kind == Fx.Kind.FROST,
			"%s level one reload and ice trail" % id)
	var opponent: Bot = game.bots_root.get_child(0)
	opponent.take_damage(400, game.player.position, false, game.player)
	check(fx._playing.has(&"final") and not fx._playing.has(&"quatra") and game.match_mgr.has_node("FrostBloom"),
		"1v1 grants a final shot on the first elimination even at level one")
	game.queue_free()
	await get_tree().process_frame

func _custom_duel() -> void:
	var setup := PracticeRules.new()
	setup.blue_size = 1
	setup.red_size = 1
	var players := [{"name":"Blue", "id":1, "team":0}, {"name":"Red", "id":2, "team":1, "evo":{&"pistol":1}}]
	var arena := preload("res://server/arena.gd").new()
	add_child(arena)
	arena.setup(setup, false, players)
	arena.accept_frame(1, {"ready":true})
	arena.accept_frame(2, {"ready":true})
	var events := []
	arena.effect.connect(func(event): events.append(JSON.parse_string(JSON.stringify(event))))
	var blue: Player = arena._actors[0]
	blue.take_damage(400, blue.position, false, arena._actors[4])
	var last := arena.state()
	arena.queue_free()
	await get_tree().process_frame
	Net.room = {"rules":setup, "players":players}
	Net.match_info = Net.room
	Net.player_id = 2
	var game = preload("res://scenes/online.tscn").instantiate()
	add_child(game)
	game.match_mgr._snapshot(last)
	for event in events:
		game.match_mgr._effect(event)
	check(game.hud._frost._playing.has(&"final") and game.hud._frost._playing[&"final"].gun == &"pistol"
			and game.match_mgr.has_node("FrostBloom"),
		"Custom 1v1 plays the server-confirmed red player's Final Shot")
	game.queue_free()
	Net.leave_room()
	await get_tree().process_frame
