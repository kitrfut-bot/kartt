extends Node

var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL ", label)
		failures += 1
	else:
		print("ok ", label)

func _ready() -> void:
	var setup := Settings.practice
	check(setup.round_time == 120 and setup.buy_time == 15 and setup.rounds_to_win == 4, "default clocks and target")
	setup.red_size = 0
	setup.blue_size = 7
	setup.starting_coins = 100000
	setup.round_time = 301
	setup.buy_time = 61
	setup.rounds_to_win = 14
	var capped := setup.locked_copy()
	check(capped.red_size == 1 and capped.blue_size == 4 and capped.starting_coins == 99999, "roster and coins capped")
	check(capped.round_time == 300 and capped.buy_time == 60 and capped.rounds_to_win == 13, "time and win limits")
	setup.blue_size = 1
	setup.red_size = 2
	setup.starting_coins = 0
	setup.round_time = 30
	setup.buy_time = 5
	setup.rounds_to_win = 1
	var game = preload("res://scenes/main.tscn").instantiate()
	add_child(game)
	var mm: MatchManager = game.match_mgr
	check(game.bots_root.get_child_count() == 2 and mm.time_left == 5.0, "1v2 practice with short buy")
	check(mm.player_coins == 0 and not mm.try_buy(&"rifle"), "zero credits")
	setup.round_time = 300
	setup.rounds_to_win = 12
	mm.ready_up()
	check(mm.time_left == 30 and mm.rules.rounds_to_win == 1, "lobby changes cannot alter live match")
	for b in game.bots_root.get_children():
		b.take_damage(1000.0, b.position, true, game.player)
	await get_tree().create_timer(5.0).timeout
	check(mm.phase == MatchManager.Phase.MATCH_END and mm.score == [1, 0], "first-to-one stops at final board")
	get_tree().paused = false
	game.queue_free()
	await get_tree().process_frame
	setup.starting_coins = 3500
	setup.red_size = 1
	game = preload("res://scenes/main.tscn").instantiate()
	add_child(game)
	mm = game.match_mgr
	check(mm.field_gear.grenades == 1 and mm.field_gear.walls == 2 and not mm.field_gear.active, "round inventory")
	check(mm.try_buy(&"m590") and mm.try_buy(&"grenade") and mm.try_buy(&"wall") and mm.try_buy(&"armor"), "round loadout")
	check(mm.field_gear.grenades == 2 and mm.field_gear.walls == 3 and game.player.armor == 50, "charges plus armor equipped")
	mm.ready_up()
	check(mm.field_gear.active and not mm.try_buy(&"wall"), "live charges and buy lock")
	var enemy: Bot = game.bots_root.get_child(0)
	enemy.take_damage(1000.0, enemy.position, false, game.player)
	await get_tree().create_timer(5.0).timeout
	check(mm.field_gear.grenades == 1 and mm.field_gear.walls == 2 and game.player.armor == 0, "gear resets between rounds")
	var previous := mm.player_coins
	game.hud._buy_panel._rebuy.pressed.emit()
	check(mm.player_coins == previous - 1450 and game.player.weapons.current().id == &"m590" and game.player.armor == 50 and mm.field_gear.walls == 3 and mm.field_gear.grenades == 2, "rebuy button restores all categories and debits once")
	get_tree().quit(int(failures > 0))
