extends Node

signal outgoing(peer: int, kind: String, data: Dictionary)
signal view(room_id: String, peers: Array, state: Dictionary)
signal closed(room_id: String)

const Room := preload("res://scripts/rooms/room.gd")
const Profiles := preload("res://scripts/economy/profile_store.gd")
const Match := preload("res://scripts/combat/match.gd")
const GRACE_MS := 30000

var _profiles: Profiles
var _sessions := {} # peer -> authenticated player ID
var _peers := {} # player ID -> connected peer
var _rooms := {}
var _max_matches := 2
var _memberships := {} # player ID -> Room
var _deadlines := {}
var _limits := {}


func _init(directory: String = "user://server/profiles") -> void:
	var limit := OS.get_environment("MAX_MATCHES").strip_edges()
	if limit.is_valid_int() and limit.to_int() > 0:
		_max_matches = limit.to_int()
	_profiles = Profiles.new(directory)


func _process(_delta: float) -> void:
	if not _deadlines.is_empty():
		_expire(Time.get_ticks_msec())


func _expire(now: int) -> void:
	for id in _deadlines.keys():
		if now >= _deadlines[id]:
			_leave(id)


func _allowed(peer: int, channel: String, limit: int) -> bool:
	var now := Time.get_ticks_msec()
	if not _limits.has(peer) or now >= _limits[peer].until:
		_limits[peer] = {"until": now + 1000, "commands": 0, "frames": 0}
	_limits[peer][channel] += 1
	return _limits[peer][channel] <= limit


func request(peer: int, op: String, data: Dictionary) -> void:
	if peer <= 1 or not _allowed(peer, "commands", 32):
		return
	var error := ""
	if op == "hello":
		error = _login(peer, data)
	elif not _sessions.has(peer):
		error = "Sign in first."
	else:
		error = _dispatch(_sessions[peer], op, data)
	if not error.is_empty():
		outgoing.emit(peer, "notice", {"message": error})


func frame(peer: int, data: Dictionary) -> void:
	if not _sessions.has(peer) or not _allowed(peer, "frames", 120):
		return
	var id: String = _sessions[peer]
	var room: Room = _memberships.get(id)
	if room and room.game:
		room.game.frame(id, data)


func _login(peer: int, data: Dictionary) -> String:
	if _sessions.has(peer):
		return "Already signed in."
	if not data.get("token", "") is String or not data.get("name", "") is String:
		return "Invalid sign-in."
	var auth := _profiles.authenticate(data.get("token", ""), data.get("name", ""))
	if auth.has("error"):
		return auth.error
	var id: String = auth.id
	if _peers.has(id):
		return "Account already connected."
	_expire(Time.get_ticks_msec())
	_peers[id] = peer
	_sessions[peer] = id
	_deadlines.erase(id)
	_profile(id, auth.token)
	if auth.get("recovered", false):
		_send(id, "notice", {"message": "Saved sign-in not recognized. A new profile was created on this server."})
	_notify_friends(id)
	var room: Room = _memberships.get(id)
	if room:
		room.players[id].online = true
		_broadcast(room)
		if room.game:
			room.game.set_online(id, true)
	return ""


func lost(peer: int) -> void:
	_limits.erase(peer)
	if not _sessions.has(peer):
		return
	var id: String = _sessions[peer]
	_sessions.erase(peer)
	_peers.erase(id)
	_notify_friends(id)
	var room: Room = _memberships.get(id)
	if room:
		_deadlines[id] = Time.get_ticks_msec() + GRACE_MS
		room.players[id].online = false
		room.players[id].ready = false
		if room.game:
			room.game.set_online(id, false)
		_broadcast(room)


func _send(id: String, kind: String, data: Dictionary) -> void:
	if _peers.has(id):
		outgoing.emit(_peers[id], kind, data)


func _profile(id: String, token: String = "") -> void:
	if not _peers.has(id):
		return
	var profile := _profiles.public_profile(id, _peers)
	if not token.is_empty():
		profile.token = token
	_send(id, "profile", profile)


func _notify_friends(id: String) -> void:
	for other in _profiles.account(id).friends:
		_profile(other)


func _broadcast(room: Room) -> void:
	var snapshot := room.snapshot()
	for id in room.players:
		_send(id, "room", snapshot)


func _dispatch(id: String, op: String, data: Dictionary) -> String:
	var room: Room = _memberships.get(id)
	if not data.get("id", "") is String or data.get("id", "").length() > 24:
		return "Invalid ID."
	var target: String = data.get("id", "")
	match op:
		"create", "join":
			if room:
				return "Leave your current room first."
			return _enter(id, op, data)
		"leave":
			if room:
				_leave(id)
			return ""
		"match_buy", "switch":
			if not room or not room.game:
				return "No match in progress."
			room.game.command(id, op, {"id": target})
			return ""
	if room and room.game:
		return "Unavailable during a match."
	var error := ""
	match op:
		"rename":
			if not data.get("name") is String:
				return "Invalid name."
			error = _profiles.rename(id, data.name)
			if error.is_empty():
				_profile(id)
				_notify_friends(id)
				if room:
					room.players[id].name = _profiles.account(id).name
					_broadcast(room)
		"buy", "equip":
			error = _profiles.shop(id, target, op == "buy")
			if error.is_empty():
				_profile(id)
		"friend", "unfriend":
			target = target.strip_edges().to_upper()
			error = _profiles.contact(id, target, op == "friend")
			if error.is_empty():
				_profile(id)
				_profile(target)
				if op == "friend" and not target in _profiles.account(id).friends:
					_send(id, "notice", {"message": "Friend request sent."})
		_:
			if not room:
				return "Join a room first."
			return _room_action(room, id, op, target, data)
	return error


func _enter(id: String, op: String, data: Dictionary) -> String:
	var password = data.get("password", "")
	if not password is String or password.length() > 32:
		return "Room passwords may contain up to 32 characters."
	var room: Room
	if op == "create":
		var rules := Room.validated(data.get("settings", {}))
		if rules.is_empty():
			return "Invalid room settings."
		var crypto := Crypto.new()
		var code := crypto.generate_random_bytes(3).hex_encode().to_upper()
		while _rooms.has(code):
			code = crypto.generate_random_bytes(3).hex_encode().to_upper()
		if code.length() != 6:
			return "Unable to create room."
		room = Room.new(code, id, rules, password)
	else:
		var code: String = data.get("id", "")
		room = _rooms.get(code.strip_edges().to_upper())
		if not room:
			return "Room not found."
	var error := room.join(id, _profiles.account(id).name, password)
	if not error.is_empty():
		return error
	_rooms[room.id] = room
	_memberships[id] = room
	_broadcast(room)
	return ""


func _room_action(room: Room, id: String, op: String, target: String, data: Dictionary) -> String:
	if op in ["configure", "kick", "transfer", "start"] and id != room.owner:
		return "Only the room owner can do that."
	var error := ""
	match op:
		"kick", "transfer":
			if not room.players.has(target) or id == target:
				return "Select another room member."
			if op == "kick":
				_leave(target, true)
				return ""
			if not _peers.has(target):
				return "New owner must be online."
			room.owner = target
			room.reset_readiness()
		"invite":
			if not target in _profiles.account(id).friends:
				return "Invite a friend by their player ID."
			if not _peers.has(target) or _memberships.has(target):
				return "Friend is offline or already in a room."
			error = room.invite(id, target)
			if not error.is_empty():
				return error
			_send(target, "invite", {"id": room.id, "name": room.players[id].name})
			_send(id, "notice", {"message": "Invitation sent."})
			return ""
		"configure":
			error = room.configure(data.get("settings"))
		"team":
			error = room.assign(id, target, data.get("team"))
		"ready":
			if not data.get("ready") is bool:
				return "Invalid ready state."
			room.players[id].ready = data.ready
		"start":
			error = room.start_error()
			if not error.is_empty():
				return error
			var active := 0
			for other: Room in _rooms.values():
				if other.game:
					active += 1
			if active >= _max_matches:
				return "Server at match capacity. Try again when a match ends."
			_start(room)
			return ""
		_:
			return "Unknown request."
	if error.is_empty():
		_broadcast(room)
	return error


func _leave(id: String, kicked: bool = false) -> void:
	var room: Room = _memberships[id]
	_memberships.erase(id)
	_deadlines.erase(id)
	room.remove(id, kicked)
	_send(id, "room", {})
	if kicked:
		_send(id, "notice", {"message": "The owner removed you from the room."})
	if room.players.is_empty():
		_rooms.erase(room.id)
		if room.game:
			_close(room)
	else:
		if room.game:
			room.game.remove_player(id)
		_broadcast(room)


func _start(room: Room) -> void:
	var game := Match.new()
	var players := room.players.values().duplicate(true)
	for member in players:
		member.equipped = _profiles.account(member.id).equipped
	room.game = game
	game.updated.connect(_updated.bind(room))
	game.effect.connect(_effect.bind(room))
	game.finished.connect(_finished.bind(room))
	game.rejected.connect(_rejected.bind(room))
	add_child(game)
	_broadcast(room)
	game.setup(room.settings.duplicate(), players)


func _updated(state: Dictionary, room: Room) -> void:
	if not room.game:
		return
	var peers := []
	for id in room.players:
		if _peers.has(id):
			peers.append(_peers[id])
	view.emit(room.id, peers, state)


func _effect(event: Dictionary, room: Room) -> void:
	for id in room.players:
		_send(id, "effect", event)


func _rejected(id: String, message: String, room: Room) -> void:
	if room.players.has(id):
		_send(id, "notice", {"message": message})


func _close(room: Room) -> void:
	room.game.queue_free()
	room.game = null
	room.reset_readiness()
	closed.emit(room.id)


func _finished(winner: int, room: Room) -> void:
	if not room.game:
		return
	_close(room)
	var saved := _profiles.award(room.players, winner)
	for id in room.players:
		if saved:
			_profile(id)
		else:
			_send(id, "notice", {"message": Profiles.SAVE_ERROR})
	_broadcast(room)
