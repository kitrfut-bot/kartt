extends RefCounted
## The public roster contains no transport or reconnect credentials.

var code: String
var host: int
var map_index: int
var team_size: int
var bots: bool
var players := {}
var game: Node3D

static func whole(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and value >= low and value <= high and int(value) == value

static func valid_settings(data: Dictionary) -> bool:
	return whole(data.get("map"), 0, 1) and whole(data.get("size"), 1, 4) and data.get("bots") is bool

func _init(key: String, creator: int, settings: Dictionary) -> void:
	code = key
	host = creator
	map_index = int(settings.map)
	team_size = int(settings.size)
	bots = settings.bots

func snapshot() -> Dictionary:
	return {"code":code, "host":host, "map":map_index, "size":team_size, "bots":bots,
		"players":players.values().duplicate(true)}

func _count(team: int) -> int:
	var total := 0
	for member in players.values():
		if member.team == team:
			total += 1
	return total

func join(id: int, nickname: String) -> String:
	if game:
		return "A match is already in progress."
	if players.size() >= team_size * 2:
		return "Room is full."
	players[id] = {"id":id, "name":nickname, "team":int(_count(0) > _count(1)),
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
	if _count(int(team)) >= team_size:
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
	if not bots and players.size() < team_size * 2:
		return "Fill both teams before starting."
	for member in players.values():
		if not member.connected or not member.ready:
			return "Everyone must be connected and ready."
	return ""
