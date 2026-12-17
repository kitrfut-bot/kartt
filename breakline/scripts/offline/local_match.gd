extends "res://scripts/combat/match.gd"

const Bot := preload("res://scripts/offline/bot.gd")
const Routes := preload("res://scripts/offline/routes.gd")
const NAMES := ["Finch", "Drift", "Kite", "Rook", "Flint", "Echo", "Pike"]
const PICKS := ["mp40", "m590", "mag7", "m1887", "awm", "ump"]

var _routes := Routes.new()
var _bots: Array[Bot] = []
var _last_round := 0
var _barriers: Array = []

func make_room(rules: Dictionary, nickname: String) -> Dictionary:
	var roster := []
	var names := NAMES.duplicate()
	names.shuffle()
	for team in 2:
		var count: int = rules.a if team == 0 else rules.b
		for slot in count:
			var human := team == 0 and slot == 0
			roster.append({
				"id": "local" if human else "bot_%d_%d" % [team, slot],
				"name": nickname if human else "BOT " + str(names.pop_back()),
				"team": team, "online": true, "equipped": "ump",
			})
	return {"settings": rules, "players": roster, "playing": true, "offline": true}

func begin(room: Dictionary, difficulty: int) -> void:
	setup(room.settings, room.players)
	_routes.build(world.arena, settings.map)
	var picks := PICKS.duplicate()
	picks.shuffle()
	for player in room.players:
		if player.id != "local":
			_bots.append(Bot.new(fighters[player.id], difficulty, picks[_bots.size() % picks.size()]))
	effect.connect(_sound_cue)

func _sound_cue(event: Dictionary) -> void:
	if event.type == "shot":
		for bot in _bots:
			if fighters.has(event.id) and bot.actor.team != fighters[event.id].team:
				bot.hear(event.pos)

func _physics_process(delta: float) -> void:
	if phase == "buy" and round_number != _last_round:
		_last_round = round_number
		for bot in _bots:
			bot.reset(world.arena.spawn_point(1 - bot.actor.team, randi_range(0, 3)))
			var choice := bot.preferred
			if bot.actor.stock.has(choice):
				command(bot.actor.id, "switch", {"id": choice})
			elif bot.actor.coins >= Catalog.get_weapon(choice).cost:
				command(bot.actor.id, "match_buy", {"id": choice})
	if phase == "live":
		var walls := world.walls()
		if walls != _barriers:
			_barriers = walls
			_routes.update_walls(walls)
		for bot in _bots:
			bot.step(delta, self, _routes)
	super._physics_process(delta)
