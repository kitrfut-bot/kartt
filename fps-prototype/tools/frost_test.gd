extends Node

const Evo := preload("res://scripts/frost_evo.gd")
const Gallery := preload("res://scripts/weapons.gd")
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
	for id in Catalog.WEAPON_IDS + [Catalog.SIDEARM_ID]:
		menu.find_child(id, true, false).pressed.emit()
		var complete := true
		for level in range(1, 8):
			menu.find_child("Level%d" % level, true, false).pressed.emit()
			complete = complete and menu._id == id and menu._model.material_override != null
			for i in Evo.EFFECTS.size():
				complete = complete and Evo.unlocked(level, Evo.EFFECTS[i]) == (i < level)
		check(complete, "%s shows seven cumulative Evo levels" % id)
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
	w.switch_to(0)
	for i in 22:
		await get_tree().physics_frame
	w.shot_fired.emit(game.player.position, 0.0)
	check(fx._playing.has(&"spread"), "shot triggers the ice burst")
	var first: Bot = game.bots_root.get_child(0)
	var last: Bot = game.bots_root.get_child(1)
	first.take_damage(20, game.player.position, false, game.player)
	check(fx._playing.has(&"hit") and not fx._playing.has(&"confirm"), "hit is not a kill")
	first.take_damage(300, game.player.position, false, game.player)
	check(fx._playing.has(&"confirm") and not fx._playing.has(&"quatra"), "non-final elimination confirms")
	check(game.hud._feed.get_child_count() == 1, "one feed row per kill")
	last.take_damage(300, game.player.position, true, game.player)
	for i in 4:
		await get_tree().physics_frame
	check(fx._playing.has(&"quatra") and fx.is_visible_in_tree() and mm.phase == mm.Phase.ROUND_END,
		"last enemy triggers Quatra at the round break")
	for i in 150:
		await get_tree().physics_frame
	check(not game.hud._combat.visible and game.hud._round_panel.modulate.a == 1.0, "round results follow the finale")
	get_tree().quit(int(failures > 0))
