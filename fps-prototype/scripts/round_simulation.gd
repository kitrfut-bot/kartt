class_name RoundSimulation
extends RefCounted
## One instance per match. The arena supplies standing counts and HP at each tick.

enum Phase { IDLE, BUY, LIVE, ROUND_END, MATCH_END }
const HZ := 30
const SUMMARY_SECONDS := 4.5
const SLOTS := 4
const DRAW := -1
const HUMAN := 0

var rules := PracticeRules.new()
var phase := Phase.IDLE
var round_no := 0
var score: Array[int] = [0, 0]
var ticks_left := 0
var winner := DRAW
var coins: Dictionary[int, int] = {}
var gear: Dictionary[int, Array] = {}
var last_loadout: Array[StringName] = []
var _totals := {}
var _round := {}

static func actor_id(team: int, slot: int) -> int:
	return team * SLOTS + slot

func start(setup: PracticeRules) -> void:
	rules = setup.locked_copy()
	gear.clear()
	last_loadout.clear()
	score = [0, 0]
	coins.clear()
	_totals.clear()
	for team in 2:
		for slot in (rules.blue_size if team == 0 else rules.red_size):
			var actor := actor_id(team, slot)
			coins[actor] = rules.starting_coins
			_totals[actor] = _empty_row(actor)
	_begin_round()

func _begin_round() -> void:
	round_no = score[0] + score[1] + 1
	winner = DRAW
	if gear.has(HUMAN) and not gear[HUMAN].is_empty():
		last_loadout.assign(gear[HUMAN])
	gear.clear()
	_round.clear()
	for actor in coins:
		_round[actor] = _empty_row(actor)
		var loadout: Array[StringName] = []
		gear[actor] = loadout
	phase = Phase.BUY
	ticks_left = rules.buy_time * HZ

func ready_up() -> void:
	if phase != Phase.BUY:
		return
	phase = Phase.LIVE
	ticks_left = rules.round_time * HZ

func tick(blue: int, red: int, blue_hp: float, red_hp: float) -> void:
	if phase == Phase.IDLE or phase == Phase.MATCH_END:
		return
	ticks_left -= 1
	match phase:
		Phase.BUY:
			if ticks_left <= 0:
				ready_up()
		Phase.LIVE:
			if blue == 0 or red == 0:
				_finish(DRAW if blue == red else (0 if blue > 0 else 1))
			elif ticks_left <= 0:
				_finish(DRAW if is_equal_approx(blue_hp, red_hp) else (0 if blue_hp > red_hp else 1))
		Phase.ROUND_END:
			if ticks_left <= 0:
				if score.max() >= rules.rounds_to_win:
					phase = Phase.MATCH_END
				else:
					_begin_round()

func _finish(team: int) -> void:
	winner = team
	phase = Phase.ROUND_END
	ticks_left = int(SUMMARY_SECONDS * HZ)
	if team != DRAW:
		score[team] += 1
	for actor in coins:
		var won := (actor < SLOTS) == (team == 0)
		coins[actor] += Rewards.DRAW if team == DRAW else (Rewards.WIN if won else Rewards.LOSS)

func rebuy_cost() -> int:
	if phase != Phase.BUY or last_loadout.is_empty() or not gear[HUMAN].is_empty():
		return -1
	var cost := 0
	for item in last_loadout:
		cost += Catalog.price(item)
	return cost

func buy(actor: int, item: StringName) -> bool:
	if phase != Phase.BUY or not coins.has(actor) or item in gear[actor]:
		return false
	if item == &"rebuy":
		var cost := rebuy_cost()
		if actor != HUMAN or cost < 0 or coins[actor] < cost:
			return false
		coins[actor] -= cost
		gear[actor].assign(last_loadout)
		return true
	if item != Catalog.ARMOR_ID and item not in Catalog.WEAPON_IDS and item not in Catalog.GEAR:
		return false
	if (item == &"grenade" and rules.grenades < 0) or (item == &"wall" and rules.walls < 0):
		return false
	var price := Catalog.price(item)
	if coins[actor] < price:
		return false
	coins[actor] -= price
	if item in Catalog.WEAPON_IDS:
		for other in Catalog.WEAPON_IDS:
			gear[actor].erase(other)
	gear[actor].append(item)
	return true

func _empty_row(actor: int) -> Dictionary:
	var team := 0 if actor < SLOTS else 1
	var label := ("B%d" if team == 0 else "R%d") % (actor % SLOTS + 1)
	return {"name": "You" if actor == HUMAN else label, "team": team, "kills": 0,
			"knocks": 0, "headshots": 0, "damage": 0.0, "mvp": false}

func _opponents(actor: int, victim: int) -> bool:
	return phase == Phase.LIVE and coins.has(actor) and coins.has(victim) and (actor < SLOTS) != (victim < SLOTS)

func record_damage(actor: int, victim: int, amount: float, down: bool) -> void:
	if not _opponents(actor, victim) or not is_finite(amount) or amount <= 0.0:
		return
	for row in [_totals[actor], _round[actor]]:
		row.damage += amount
		row.knocks += int(down)

func record_kill(actor: int, victim: int, head: bool) -> void:
	if not _opponents(actor, victim):
		return
	for row in [_totals[actor], _round[actor]]:
		row.kills += 1
		row.headshots += int(head)
	coins[actor] += Rewards.KILL + (Rewards.HEADSHOT_BONUS if head else 0)

func stat(actor: int, key: String) -> int:
	return int(_totals.get(actor, {}).get(key, 0))

func report(final := false) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var best := -1
	var best_score := 0
	for source in (_totals if final else _round).values():
		var row: Dictionary = source.duplicate()
		row.damage = roundi(row.damage)
		var points := int(row.kills) * 100 + int(row.knocks) * 50 + int(row.damage)
		if points > best_score:
			best_score = points
			best = rows.size()
		rows.append(row)
	if best >= 0:
		rows[best].mvp = true
	return rows
