extends RefCounted

const Rules := preload("res://resources/settings/room_rules.gd")
const DEFAULTS := Rules.DEFAULTS
const LIMITS := Rules.LIMITS

var id: String
var owner: String
var settings: Dictionary
var players := {}
var game: Node
var _password_hash: String
var _kicked := {}
var _invited_until := {}


static func validated(changes: Variant, base: Dictionary = DEFAULTS) -> Dictionary:
	if not changes is Dictionary or changes.size() > DEFAULTS.size():
		return {}
	var result := base.duplicate()
	for key in changes:
		if not key is String or not DEFAULTS.has(key):
			return {}
		var value = changes[key]
		if LIMITS.has(key):
			if not value is int or value < LIMITS[key][0] or value > LIMITS[key][1]:
				return {}
		elif key == "revive":
			if not (value is float or value is int) or not is_finite(value) or value < 1 or value > 10:
				return {}
			value = float(value)
		elif not value is bool:
			return {}
		result[key] = value
	return result


func _init(code: String, creator: String, rules: Dictionary, password: String) -> void:
	id = code
	owner = creator
	settings = rules
	if not password.is_empty():
		_password_hash = (id + password).sha256_text()


func snapshot() -> Dictionary:
	return {
		"id": id, "owner": owner, "settings": settings.duplicate(),
		"players": players.values().duplicate(true), "playing": game != null,
		"locked": not _password_hash.is_empty(),
	}


func _size(team: int) -> int:
	var count := 0
	for player in players.values():
		if player.team == team:
			count += 1
	return count


func full() -> bool:
	return players.size() >= settings.a + settings.b


func join(player: String, display_name: String, password: String) -> String:
	if game:
		return "A match is already in progress."
	if _kicked.has(player):
		return "You were removed from this room."
	if not _password_hash.is_empty() and _password_hash != (id + password).sha256_text():
		return "Incorrect room password."
	if full():
		return "Room is full."
	var a := _size(0)
	var b := _size(1)
	var team := 1 if a >= settings.a or (b < a and b < settings.b) else 0
	players[player] = {
		"id": player, "name": display_name, "team": team, "online": true, "ready": false,
	}
	return ""


func invite(actor: String, target: String) -> String:
	if full():
		return "Room is full."
	if _kicked.has(target) and owner != actor:
		return "Only the owner can invite a removed player back."
	var now := Time.get_ticks_msec()
	if now < _invited_until.get(target, 0):
		return "An invitation was just sent."
	_invited_until[target] = now + 5000
	_kicked.erase(target)
	return ""


func remove(player: String, kicked: bool) -> void:
	if kicked:
		_kicked[player] = true
	players.erase(player)
	_invited_until.erase(player)
	if owner == player and not players.is_empty():
		owner = players.keys()[0]
		for candidate in players.values():
			if candidate.online:
				owner = candidate.id
				break


func reset_readiness() -> void:
	for player in players.values():
		player.ready = false


func configure(changes: Variant) -> String:
	var rules := validated(changes, settings)
	if rules.is_empty():
		return "Invalid room settings."
	if players.size() > rules.a + rules.b:
		return "Not enough slots for everyone."
	settings = rules
	# Preserve existing teams unless a new capacity forces a move.
	for team in [0, 1]:
		var excess := _size(team) - int(settings.a if team == 0 else settings.b)
		for player in players.values():
			if excess > 0 and player.team == team:
				player.team = 1 - team
				excess -= 1
	reset_readiness()
	return ""


func assign(actor: String, target: String, team: Variant) -> String:
	if not players.has(target) or not team is int or team not in [0, 1]:
		return "Invalid team or player."
	if actor != target and owner != actor:
		return "Only the owner can assign other players."
	if team == players[target].team:
		return ""
	if _size(team) >= (settings.a if team == 0 else settings.b):
		if actor != owner:
			return "That team is full."
		# The owner can rearrange a full lobby without opening an extra slot.
		for other in players.values():
			if other.team == team:
				other.team = 1 - team
				break
	players[target].team = team
	reset_readiness()
	return ""


func start_error() -> String:
	if not full():
		return "Fill every team slot before starting."
	for player in players.values():
		if not player.online or (player.id != owner and not player.ready):
			return "Everyone must be connected and ready."
	return ""
