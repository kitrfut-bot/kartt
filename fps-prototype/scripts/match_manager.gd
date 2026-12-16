class_name MatchManager
extends Node
## Clash Squad rules: two squads of four, first to 4 round wins. Each round has a buy phase
## (spend coins on a gun and armor, everyone frozen), a live phase (eliminate the other squad
## before the clock runs out; if it does, the squad with more total health wins), and a short
## result screen. Coins carry over: kills pay out, and each round pays a win or loss income.
## All match state lives here, in one place, so a networked version has a single authority to port.

signal buy_menu_changed(open: bool)
signal match_ended(victory: bool)

enum Phase { IDLE, BUY, LIVE, ROUND_END, MATCH_END }

const ROUNDS_TO_WIN := 4
const BUY_TIME := 20.0
const LIVE_TIME := 100.0
const ROUND_END_TIME := 4.5
const START_COINS := 1000
const KILL_REWARD := 200
const HEADSHOT_BONUS := 50
const WIN_INCOME := 1100
const LOSS_INCOME := 700
const DRAW_INCOME := 900
const BOT_SCENE := preload("res://scenes/bot.tscn")
const BOT_WEIGHTS := {&"rifle": 4.0, &"smg": 3.0, &"sniper": 2.0}

var phase := Phase.IDLE
var round_no := 0
var score: Array[int] = [0, 0]           ## [blue, red]
var player_coins := START_COINS
var player_kills := 0
var player_headshots := 0
var time_left := 0.0

var _player: Player
var _level: Level
var _hud: HUD
var _bots_root: Node3D
var _bot_coins := {}                     ## "team:slot" -> coins
var _owned: Array[StringName] = []       ## what the player bought this round
var _match_done := false

func setup(player: Player, level: Level, hud: HUD, bots_root: Node3D) -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE       # the clock must stop while the game is paused
	_player = player
	_level = level
	_hud = hud
	_bots_root = bots_root
	player.died.connect(_on_player_died)
	hud.buy_requested.connect(try_buy)
	hud.ready_requested.connect(ready_up)

# ------------------------------------------------------------------ match and round flow

func start_match() -> void:
	score = [0, 0]
	round_no = 0
	player_coins = START_COINS
	player_kills = 0
	player_headshots = 0
	_match_done = false
	_bot_coins.clear()
	for slot in 4:
		_bot_coins["%d:%d" % [Bot.TEAM_BLUE, slot]] = START_COINS
		_bot_coins["%d:%d" % [Bot.TEAM_RED, slot]] = START_COINS
	_hud.set_match_score(0, 0)
	_hud.set_coins(player_coins)
	start_round()

func start_round() -> void:
	round_no += 1
	_clear_bots()
	_hud.clear_feed()
	_owned.clear()
	_player.reset_for_round(_level.blue_spawns[0], 0.0)
	for slot in range(1, 4):
		_spawn_bot(Bot.TEAM_BLUE, slot)
	for slot in 4:
		_spawn_bot(Bot.TEAM_RED, slot)
	phase = Phase.BUY
	time_left = BUY_TIME
	_hud.set_round(round_no, ROUNDS_TO_WIN)
	_hud.set_match_score(score[0], score[1])
	_hud.set_coins(player_coins)
	_refresh_alive()
	_hud.show_message("ROUND %d" % round_no, 1.6)
	SFX.play(&"round_start", -6.0)
	open_buy_menu()

func ready_up() -> void:
	if phase == Phase.BUY:
		_begin_live()

func _begin_live() -> void:
	phase = Phase.LIVE
	time_left = LIVE_TIME
	_player.frozen = false
	for b in _bots():
		b.frozen = false
	close_buy_menu()
	_hud.show_message("FIGHT!", 1.2, Color(1.0, 0.85, 0.3))
	SFX.play(&"round_live", -6.0)

func _process(delta: float) -> void:
	var tick := ceili(time_left)
	if phase in [Phase.BUY, Phase.LIVE] and tick in [4, 3, 2] and ceili(time_left - delta) < tick:
		SFX.play(&"countdown", -7.0)
	match phase:
		Phase.BUY:
			time_left -= delta
			_hud.set_timer_text("BUY   %d" % ceili(maxf(time_left, 0.0)), time_left <= 3.0)
			if time_left <= 0.0:
				_begin_live()
		Phase.LIVE:
			time_left -= delta
			_hud.set_timer_text("%d:%02d" % [int(maxf(time_left, 0.0)) / 60, int(maxf(time_left, 0.0)) % 60], time_left <= 15.0)
			_update_spectate()
			_check_round_end()
		Phase.ROUND_END:
			time_left -= delta
			if time_left <= 0.0:
				if _match_done:
					_end_match()
				else:
					start_round()

func _check_round_end() -> void:
	var blue := _alive_count(Bot.TEAM_BLUE)
	var red := _alive_count(Bot.TEAM_RED)
	if red == 0:
		_end_round(Bot.TEAM_BLUE)
	elif blue == 0:
		_end_round(Bot.TEAM_RED)
	elif time_left <= 0.0:
		var blue_hp := _team_hp(Bot.TEAM_BLUE)
		var red_hp := _team_hp(Bot.TEAM_RED)
		_end_round(Bot.TEAM_BLUE if blue_hp > red_hp else (Bot.TEAM_RED if red_hp > blue_hp else -1))

func _end_round(winner: int) -> void:
	phase = Phase.ROUND_END
	time_left = ROUND_END_TIME
	if winner >= 0:
		score[winner] += 1
	player_coins += _income(Bot.TEAM_BLUE, winner)
	for key: String in _bot_coins:
		_bot_coins[key] += _income(int(key.split(":")[0]), winner)
	_player.frozen = true
	for b in _bots():
		b.frozen = true
	_hud.set_match_score(score[0], score[1])
	_hud.set_coins(player_coins)
	_match_done = score[0] >= ROUNDS_TO_WIN or score[1] >= ROUNDS_TO_WIN
	if winner == Bot.TEAM_BLUE:
		_hud.show_message("ROUND WON", 3.5, Color(0.5, 1.0, 0.55))
		SFX.play(&"round_win", -4.0)
	elif winner == Bot.TEAM_RED:
		_hud.show_message("ROUND LOST", 3.5, HUD.RED)
		SFX.play(&"round_lose", -4.0)
	else:
		_hud.show_message("DRAW", 3.5)

func _income(team: int, winner: int) -> int:
	if winner < 0:
		return DRAW_INCOME
	return WIN_INCOME if team == winner else LOSS_INCOME

func _end_match() -> void:
	phase = Phase.MATCH_END
	var victory := score[0] > score[1]
	SFX.play(&"victory" if victory else &"defeat", -4.0)
	_hud.show_match_end(victory, score[0], score[1], player_kills, player_headshots)
	match_ended.emit(victory)

# ------------------------------------------------------------------ buying

func open_buy_menu() -> void:
	if phase != Phase.BUY:
		return
	_hud.show_buy(player_coins, _owned)
	buy_menu_changed.emit(true)

func close_buy_menu() -> void:
	_hud.hide_buy()
	buy_menu_changed.emit(false)

func toggle_buy_menu() -> void:
	if phase != Phase.BUY:
		return
	if _hud.is_buy_open():
		close_buy_menu()
	else:
		open_buy_menu()

## Player purchase. Returns false (and changes nothing) if it isn't allowed or affordable.
func try_buy(id: StringName) -> bool:
	if phase != Phase.BUY:
		return false
	if id == Catalog.ARMOR_ID:
		if _player.armor >= _player.max_armor or player_coins < Catalog.ARMOR_PRICE:
			return false
		player_coins -= Catalog.ARMOR_PRICE
		_player.add_armor(Catalog.ARMOR_POINTS)
		_owned.append(id)
	else:
		if not Catalog.WEAPON_IDS.has(id) or _owned.has(id):
			return false
		var w := Catalog.weapon(id)
		if player_coins < w.price:
			return false
		player_coins -= w.price
		for other in Catalog.WEAPON_IDS:
			_owned.erase(other)                      # a new primary replaces the old one
		_owned.append(id)
		_player.weapons.set_loadout(w)
	SFX.play(&"buy", -4.0)
	_hud.set_coins(player_coins)
	_hud.refresh_buy(player_coins, _owned)
	return true

func _spawn_bot(team: int, slot: int) -> void:
	var b := BOT_SCENE.instantiate() as Bot
	b.team = team
	b.slot = slot
	b.bot_name = ("B%d" if team == Bot.TEAM_BLUE else "R%d") % (slot + 1)
	b.position = (_level.blue_spawns if team == Bot.TEAM_BLUE else _level.red_spawns)[slot]
	b.rotation.y = 0.0 if team == Bot.TEAM_BLUE else PI
	b.initial_state = Bot.State.SEARCH                # head for the middle and meet the other squad
	b.initial_goal = Vector3(randf_range(-7.0, 7.0), 0.0, randf_range(-4.0, 4.0))
	_bot_buy(b)
	_bots_root.add_child(b)
	b.died.connect(_on_bot_died)

## Bots shop like players: a random affordable primary (weighted), then armor if they can.
func _bot_buy(b: Bot) -> void:
	var key := "%d:%d" % [b.team, b.slot]
	var coins: int = _bot_coins[key]
	var affordable: Array[StringName] = []
	var total := 0.0
	for id in Catalog.WEAPON_IDS:
		if Catalog.price(id) <= coins:
			affordable.append(id)
			total += BOT_WEIGHTS[id]
	var pick: StringName = Catalog.SIDEARM_ID
	if not affordable.is_empty():
		var roll := randf() * total
		for id in affordable:
			roll -= BOT_WEIGHTS[id]
			if roll <= 0.0:
				pick = id
				break
		if pick == Catalog.SIDEARM_ID:
			pick = affordable[-1]
		coins -= Catalog.price(pick)
	if coins >= Catalog.ARMOR_PRICE and randf() < 0.7:
		b.armor = Catalog.ARMOR_POINTS
		coins -= Catalog.ARMOR_PRICE
	b.weapon_id = pick
	_bot_coins[key] = coins

# ------------------------------------------------------------------ events

func _on_bot_died(bot: Bot, head: bool, killer: Combatant) -> void:
	var reward := KILL_REWARD + (HEADSHOT_BONUS if head else 0)
	var tail := "  (headshot)" if head else ""
	if killer is Player:
		player_coins += reward
		player_kills += 1
		if head:
			player_headshots += 1
		_hud.set_coins(player_coins)
		_hud.add_feed("You  >  %s%s" % [bot.bot_name, tail], HUD.GOLD)
	elif killer is Bot:
		var k := killer as Bot
		_bot_coins["%d:%d" % [k.team, k.slot]] += reward
		_hud.add_feed("%s  >  %s%s" % [k.bot_name, bot.bot_name, tail], HUD.BLUE if k.team == Bot.TEAM_BLUE else HUD.RED)
	_refresh_alive()

func _on_player_died(killer: Combatant) -> void:
	if killer is Bot:
		var k := killer as Bot
		_bot_coins["%d:%d" % [k.team, k.slot]] += KILL_REWARD
		_hud.add_feed("%s  >  You" % k.bot_name, HUD.RED)
	_hud.show_message("YOU DIED", 2.0, HUD.RED)
	_refresh_alive()

## While dead, ride along with a living teammate until the round ends.
func _update_spectate() -> void:
	if not _player.dead:
		return
	var current: Variant = _player.spectate_target          # dead bots free themselves after a few seconds
	if is_instance_valid(current) and (current as Bot).is_alive():
		return
	_player.spectate_target = null
	for b in _bots():
		if b.team == Bot.TEAM_BLUE:
			_player.spectate_target = b
			return

# ------------------------------------------------------------------ helpers

func _bots() -> Array[Bot]:
	var out: Array[Bot] = []
	for c in _bots_root.get_children():
		var b := c as Bot
		if b != null and b.is_alive():
			out.append(b)
	return out

func _clear_bots() -> void:
	for c in _bots_root.get_children():
		c.remove_from_group("combatants")             # leave the groups now, not at end of frame
		c.remove_from_group("bots")
		c.queue_free()

func _alive_count(team: int) -> int:
	var n := 0
	for node in get_tree().get_nodes_in_group("combatants"):
		var c := node as Combatant
		if c != null and c.team == team and c.is_alive():
			n += 1
	return n

func _team_hp(team: int) -> float:
	var total := 0.0
	for node in get_tree().get_nodes_in_group("combatants"):
		var c := node as Combatant
		if c != null and c.team == team and c.is_alive():
			total += c.hp()
	return total

func _refresh_alive() -> void:
	_hud.set_alive(_alive_count(Bot.TEAM_BLUE), _alive_count(Bot.TEAM_RED))
