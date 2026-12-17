extends RefCounted
## The public roster contains no transport or reconnect credentials.

const Evo := preload("res://scripts/frost_evo.gd")

var code: String
var host: int
var rules: PracticeRules
var bots: bool
var players := {}
var game: Node3D

static func whole(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and value >= low and value <= high and int(value) == value

func _init(key: String, creator: int, setup: PracticeRules, fill: bool) -> void:
	code = key
	host = creator
	rules = setup
	bots = fill

func snapshot() -> Dictionary:
	return {"code":code, "host":host, "rules":rules.to_room_dict(), "bots":bots,
		"players":players.values().duplicate(true)}

func update_rules(id: int, setup: PracticeRules, fill: Variant) -> String:
	if id != host:
		return "Only the host can change mods."
	if not setup or not fill is bool:
		return "Invalid room settings."
	if _count(0) > setup.blue_size or _count(1) > setup.red_size:
		return "Move players before reducing a team below its current size."
	if rules.to_room_dict() != setup.to_room_dict() or bots != fill:
		rules = setup
		bots = fill
		reset_readiness()
	return ""

func _count(team: int) -> int:
	var total := 0
	for member in players.values():
		if member.team == team:
			total += 1
	return total

func join(id: int, nickname: String, evo: Variant = {}) -> String:
	if game:
		return "A match is already in progress."
	if players.size() >= rules.blue_size + rules.red_size:
		return "Room is full."
	var team := int(_count(0) > _count(1))
	if _count(team) >= rules.team_size(team):
		team = 1 - team
	players[id] = {"id":id, "name":nickname, "team":team, "evo":Evo.clean_levels(evo),
		"ready":false, "connected":true}
	return ""

func remove(id: int) -> void:
	players.erase(id)
	if host == id and not players.is_empty():
		host = players.keys()[0]
		for member in players.values():
			if member.connected:
				host = member.id
				break

func reset_readiness() -> void:
	for member in players.values():
		member.ready = false

func pick_team(id: int, team: Variant) -> String:
	if not whole(team, 0, 1):
		return "Choose Blue or Red."
	if players[id].team == team:
		return ""
	if _count(int(team)) >= rules.team_size(int(team)):
		if id != host:
			return "That team is full."
		# The host can swap sides in a full room; everyone must confirm again.
		for member in players.values():
			if member.team == team:
				member.team = 1 - int(team)
				break
	players[id].team = int(team)
	reset_readiness()
	return ""

func start_error(id: int) -> String:
	if id != host:
		return "Only the host can start."
	if not bots and players.size() < rules.blue_size + rules.red_size:
		return "Fill both teams before starting."
	for member in players.values():
		if not member.connected or not member.ready:
			return "Everyone must be connected and ready."
	return ""
