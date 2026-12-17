extends SceneTree

var failures := 0

func check(value: bool, label: String) -> void:
	if not value:
		printerr("FAIL ", label)
		failures += 1
	else:
		print("ok ", label)

func _initialize() -> void:
	var a := RoundSimulation.new()
	var b := RoundSimulation.new()
	var setup := PracticeRules.new()
	setup.blue_size = 2
	setup.red_size = 1
	a.start(setup)
	b.start(setup)
	check(not a.buy(2, &"rifle") and not a.buy(0, &"unknown"), "unknown actor or item rejected")
	check(a.buy(0, &"rifle") and not a.buy(0, &"armor") and a.coins[0] == 100, "atomic purchase")
	check(b.coins[0] == 1000 and b.gear[0].is_empty(), "independent balances and gear")
	for i in 15 * 30:
		a.tick(2, 1, 400, 200)
	check(a.phase == a.Phase.LIVE and not a.buy(1, &"rifle"), "exact buy timeout and lock")
	a.record_kill(0, 1, true)
	check(a.coins[0] == 100, "no team kill income")
	for i in 120 * 30:
		a.tick(1, 1, 50, 50)
	check(a.phase == a.Phase.ROUND_END and a.score == [0, 0], "HP tie at timeout")
	for i in 135:
		a.tick(1, 1, 50, 50)
	check(a.round_no == 1 and a.coins[0] == 1000 and a.gear[0].is_empty(), "tie replays the same round")
	a.ready_up()
	a.record_damage(0, 1, 50.0, true)
	a.record_damage(0, 4, 96.5, true)
	a.record_kill(0, 4, true)
	a.tick(1, 0, 20, 0)
	check(a.coins[0] == 2350 and a.coins[4] == 2600 and a.stat(0, "kills") == 1, "headshot, win and loss income")
	check(b.phase == b.Phase.BUY and b.score == [0, 0] and b.stat(0, "kills") == 0, "independent clocks and scores")
	var rows := a.report()
	check(rows[0].mvp and rows[0].damage == 97 and rows[0].knocks == 1 and rows[0].headshots == 1, "MVP, enemy damage, knocks and headshot tally")
	for i in 135:
		a.tick(1, 1, 200, 200)
	check(a.report()[0].damage == 0 and a.report(true)[0].damage == 97, "round stats reset, final stats retained")
	var c := RoundSimulation.new()
	c.start(setup)
	check(c.buy(0, &"smg") and c.buy(0, &"grenade"), "primary and grenade purchased")
	check(not c.buy(0, &"grenade") and not c.buy(0, &"rebuy"), "no duplicate bonus or early rebuy")
	check(c.buy(0, &"armor"), "vest purchased")
	c.ready_up()
	c.tick(1, 0, 200, 0)
	for i in 135:
		c.tick(1, 1, 200, 200)
	check(c.rebuy_cost() == 950, "rebuy is previous round loadout")
	c.coins[0] = 949
	check(not c.buy(0, &"rebuy") and c.coins[0] == 949 and c.gear[0].is_empty(), "no partial rebuy")
	c.coins[0] = 950
	check(c.buy(0, &"rebuy") and c.coins[0] == 0 and c.gear[0] == [&"smg", &"grenade", &"armor"], "exact rebuy charge and items")
	setup.grenades = -1
	c.start(setup)
	check(not c.buy(0, &"grenade") and c.rebuy_cost() == -1, "no redundant purchase with unlimited stock or stale rebuy")
	quit(int(failures > 0))
