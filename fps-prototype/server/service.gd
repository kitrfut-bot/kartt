extends Node
## One Render process owns the room directory, reconnect seats and all simulation.

const Room := preload("res://scripts/rooms/room.gd")
const Stream := preload("res://scripts/networking/match_stream.gd")
const Arena := preload("res://server/arena.gd")
const CODE_CHARS := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
const MAX_PEERS := 128
const MAX_ROOMS := 32

class Connection:
	var socket := Stream.socket()
	var id := 0
	var deadline := Time.get_ticks_msec() + 10000
	var window := 0
	var packets := 0

class Seat:
	var room: Room
	var peer: Connection
	var token: String
	var expires := 0

var _listener := TCPServer.new()
var _peers: Array[Connection] = []
var _rooms := {}
var _seats := {}
var _next_id := 1
var _crypto := Crypto.new()

func listen(port: int) -> Error:
	if port < 1 or port > 65535:
		return ERR_INVALID_PARAMETER
	var err := _listener.listen(port, "127.0.0.1")
	if err == OK:
		print("Breakline listening on 127.0.0.1:%d%s (%s)" % [port, Stream.PATH, Stream.PROTOCOL])
	return err

func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	for id in _seats.keys():
		var seat: Seat = _seats[id]
		if not seat.peer and now >= seat.expires:
			_leave(id)
	while _listener.is_connection_available() and _peers.size() < MAX_PEERS:
		var peer := Connection.new()
		var tcp := _listener.take_connection()
		tcp.set_no_delay(true)
		if peer.socket.accept_stream(tcp) == OK:
			_peers.append(peer)
	for i in range(_peers.size() - 1, -1, -1):
		var peer := _peers[i]
		if not _poll(peer, now):
			_peers.remove_at(i)
			if peer.id:
				if peer.socket.get_close_code() == Stream.LEAVE:
					_leave(peer.id)
				else:
					_lost(peer.id, now)

func _poll(peer: Connection, now: int) -> bool:
	var socket := peer.socket
	socket.poll()
	if not peer.id and now >= peer.deadline:
		return false
	if socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return socket.get_ready_state() == WebSocketPeer.STATE_CONNECTING
	if not peer.id:
		var url := socket.get_requested_url()
		if socket.get_selected_protocol() != Stream.PROTOCOL or url.substr(url.find("/", 6)) != Stream.PATH:
			socket.close(1002)
			return false
	if now >= peer.window:
		peer.window = now + 1000
		peer.packets = 0
	while socket.get_available_packet_count() > 0:
		var packet := socket.get_packet()
		peer.packets += 1
		if peer.packets > 90 or not socket.was_string_packet() or packet.size() > 2048:
			return false
		var json := JSON.new()
		if json.parse(packet.get_string_from_utf8()) != OK or not json.data is Dictionary:
			return false
		var data: Dictionary = json.data
		if not data.get("op") is String:
			return false
		if not peer.id:
			var error := _enter(peer, data)
			if not error.is_empty():
				socket.send_text(JSON.stringify({"op":"reject", "text":error}))
				return true
		elif data.op == "leave":
			_leave(peer.id)
			peer.id = 0
			return false
		else:
			_command(peer, data)
	return true

func _code() -> String:
	var code := ""
	while code.is_empty() or _rooms.has(code):
		code = ""
		for byte in _crypto.generate_random_bytes(6):
			code += CODE_CHARS[byte % CODE_CHARS.length()]
	return code

func _enter(peer: Connection, data: Dictionary) -> String:
	var seat: Seat
	if data.op == "resume":
		if not Room.whole(data.get("id"), 1, 2147483647) or not data.get("token") is String:
			return "Invalid reconnect request."
		var id := int(data.id)
		seat = _seats.get(id)
		if not seat or seat.token != data.token:
			return "This seat is no longer available."
		# A network handoff can leave the old connection waiting on its heartbeat.
		if seat.peer:
			seat.peer.id = 0
			seat.peer.socket.close()
		peer.id = id
		seat.room.players[id].connected = true
	else:
		if not data.get("name") is String:
			return "Enter a callsign."
		var nickname: String = data.name.strip_edges()
		if nickname.is_empty() or nickname.length() > 16 or nickname != nickname.strip_escapes():
			return "Use a callsign of 1–16 characters."
		var room: Room
		if data.op == "create":
			var rules := PracticeRules.from_room_dict(data.get("rules"))
			if not rules or not data.get("bots") is bool:
				return "Invalid room settings."
			if _rooms.size() >= MAX_ROOMS:
				return "Server full. Try again later."
			room = Room.new(_code(), _next_id, rules, data.bots)
		elif data.op == "join" and data.get("code") is String:
			room = _rooms.get(data.code)
			if not room:
				return "Room not found. Check the code."
		else:
			return "Create a room or join by code."
		var error := room.join(_next_id, nickname, data.get("evo"))
		if not error.is_empty():
			return error
		peer.id = _next_id
		_next_id += 1
		seat = Seat.new()
		seat.token = _crypto.generate_random_bytes(24).hex_encode()
		seat.room = room
		_rooms[room.code] = room
		_seats[peer.id] = seat
	seat.peer = peer
	peer.socket.send_text(JSON.stringify({"op":"joined", "id":peer.id, "token":seat.token}))
	_publish_room(seat.room)
	return ""

func _lost(id: int, now: int) -> void:
	var seat: Seat = _seats[id]
	seat.peer = null
	seat.expires = now + Stream.GRACE_MS
	var member: Dictionary = seat.room.players[id]
	member.connected = false
	member.ready = false
	_publish_room(seat.room)

func _leave(id: int) -> void:
	var room: Room = _seats[id].room
	_seats.erase(id)
	room.remove(id)
	if room.players.is_empty():
		_rooms.erase(room.code)
		if room.game:
			room.game.get_parent().queue_free()
			room.game = null
	else:
		if room.game:
			room.game.retire(id)
		_publish_room(room)

func _command(peer: Connection, data: Dictionary) -> void:
	var room: Room = _seats[peer.id].room
	if room.game:
		if data.op == "frame" and data.get("frame") is Dictionary:
			room.game.accept_frame(peer.id, data.frame)
		return
	var error := ""
	match data.op:
		"mods":
			error = room.update_rules(peer.id, PracticeRules.from_room_dict(data.get("rules")), data.get("bots"))
		"team":
			error = room.pick_team(peer.id, data.get("team"))
		"ready":
			if not data.get("ready") is bool:
				return
			room.players[peer.id].ready = data.ready
		"start":
			error = room.start_error(peer.id)
			if error.is_empty():
				_start(room)
		_:
			return
	if error.is_empty():
		_publish_room(room)
	else:
		peer.socket.send_text(JSON.stringify({"op":"notice", "text":error}))

func _start(room: Room) -> void:
	var world := SubViewport.new()
	world.world_3d = World3D.new()
	world.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(world)
	var arena := Arena.new()
	room.game = arena
	world.add_child(arena)
	arena.snapshot.connect(_snapshot.bind(room))
	arena.effect.connect(_effect.bind(room))
	arena.finished.connect(_finished.bind(room))
	arena.setup(room.rules, room.bots, room.players.values())

func _finished(room: Room) -> void:
	room.game.get_parent().queue_free()
	room.game = null
	room.reset_readiness()
	_publish_room(room)

func _publish_room(room: Room) -> void:
	_broadcast(room, {"op":"room", "room":room.snapshot(), "playing":room.game != null})

func _effect(event: Dictionary, room: Room) -> void:
	_broadcast(room, {"op":"effect", "event":event})

func _broadcast(room: Room, message: Dictionary) -> void:
	var text := JSON.stringify(message)
	for id in room.players:
		var peer: Connection = _seats[id].peer
		if peer and peer.socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
			peer.socket.send_text(text)

func _snapshot(state: Dictionary, room: Room) -> void:
	var packet := Stream.pack(state)
	for id in room.players:
		var peer: Connection = _seats[id].peer
		if peer and peer.socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
			peer.socket.send(packet)
