extends Node

var failures := 0

func check(ok: bool, label: String) -> void:
	if ok:
		print("ok ", label)
	else:
		printerr("FAIL ", label)
		failures += 1

func _ready() -> void:
	var rules := Settings.practice
	rules.blue_size = 2
	rules.red_size = 2
	rules.headshot_only = true
	rules.friendly_fire = true
	rules.rounds_to_win = 1
	rules.starting_coins = 0
	var game = preload("res://scenes/main.tscn").instantiate()
	add_child(game)
	var mm: MatchManager = game.match_mgr
	var me: Player = game.player
	var ally: Bot = game.bots_root.get_child(0)
	var first: Bot = game.bots_root.get_child(1)
	var second: Bot = game.bots_root.get_child(2)
	first.take_damage(100, me.position, true, me)
	check(first.hp() == 200, "no damage during buy")
	mm.ready_up()
	for bot in game.bots_root.get_children():
		bot.set_physics_process(false)
	var blocked := first.hit_body.hit(15, me.position, me, me.weapons.current())
	check(blocked.get("blocked", false) and first.hp() == 200, "body hit rejected in headshot mode")
	ally.take_damage(25, me.position, true, me)
	check(ally.hp() == 175 and mm.sim.stat(0, "damage") == 0, "friendly fire costs HP but earns no stats")
	first.armor = Catalog.ARMOR_POINTS
	first.take_damage(20, me.position, false, me, &"grenade")
	check(first.hp() == 185 and first.armor == Catalog.ARMOR_POINTS - 5, "vest reduces explosion 25% even with headshot-only bullets")
	first.take_damage(250, me.position, true, me)
	check(first.knocked and not first.is_standing() and mm.sim.stat(0, "knocks") == 1, "knock registered separately")
	check(mm.player_coins == 0, "knock does not pay a kill twice")
	second.take_damage(210, me.position, true, me)
	for tick in 5:
		await get_tree().physics_frame
	check(mm.phase == mm.Phase.ROUND_END and mm.score == [1, 0], "no standing enemy ends round")
	var result := mm.sim.report()[0]
	check(result.mvp and result.knocks == 1 and result.kills == 1 and result.headshots == 1 and result.damage == 400, "summary counts only actual enemy HP damage")
	check(mm.player_coins == Rewards.KILL + Rewards.HEADSHOT_BONUS + Rewards.WIN, "elimination reward plus win income")
	var hp := me.hp()
	me.take_damage(50, first.position, true, first)
	check(me.hp() == hp, "summary freezes damage")
	game.queue_free()
	await get_tree().process_frame
	rules.headshot_only = false
	game = preload("res://scenes/main.tscn").instantiate()
	add_child(game)
	mm = game.match_mgr
	mm.ready_up()
	first = game.bots_root.get_child(1)
	ally = game.bots_root.get_child(0)
	first.take_damage(250, game.player.position, true, game.player)
	first.take_damage(10, ally.position, false, ally)
	first._tick_bleed(30.0)
	check(mm.player_kills == 1 and mm.player_coins == 250 and mm.sim.stat(1, "kills") == 0, "nonlethal follow-up cannot steal bleed credit")
	get_tree().quit(int(failures > 0))
