extends Node
## Offline play never opens a socket. A temporary drop keeps the current scene and seat.

signal room_changed(room: Dictionary)
signal match_started(info: Dictionary)
signal snapshot(state: Dictionary)
signal effect(event: Dictionary)
signal notice(text: String)
signal closed

const Stream := preload("res://scripts/networking/match_stream.gd")
const SERVER_URL := "wss://server9239.onrender.com"

var server_mode := false
var player_id := 0
var room := {}
var match_info := {}
var online := false
var _url := SERVER_URL
var _socket: WebSocketPeer
var _pending := {}
var _token := ""
var _deadline := 0
var _retry_at := 0
var _retry_until := 0

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	set_process(false)
	var port := Stream.PORT
	server_mode = OS.has_feature("dedicated_server")
	for arg in OS.get_cmdline_user_args():
		if arg == "--server":
			server_mode = true
		elif arg.begins_with("--port="):
			port = arg.trim_prefix("--port=").to_int()
		elif arg.begins_with("--url="):
			_url = arg.trim_prefix("--url=").trim_suffix("/")
	if not _url.ends_with(Stream.PATH):
		_url += Stream.PATH
	if server_mode:
		_listen.call_deferred(port)

func _listen(port: int) -> void:
	if get_tree().current_scene:
		get_tree().current_scene.queue_free()
	var service: Node = load("res://server/service.gd").new()
	add_child(service)
	var err: Error = service.listen(port)
	if err != OK:
		push_error("Cannot start Breakline: " + error_string(err))
		get_tree().quit(1)

func active_rules() -> PracticeRules:
	return match_info.get("rules", Settings.practice)

func create_room(nickname: String, rules: PracticeRules, bots: bool) -> void:
	_begin({"op":"create", "name":nickname, "rules":rules.to_room_dict(), "bots":bots})

func apply_mods(rules: PracticeRules, bots: bool) -> void:
	_send({"op":"mods", "rules":rules.to_room_dict(), "bots":bots})

func join_room(nickname: String, code: String) -> void:
	_begin({"op":"join", "name":nickname, "code":code.strip_edges().to_upper()})

func pick_team(team: int) -> void:
	_send({"op":"team", "team":team})

func ready_up(ready: bool) -> void:
	_send({"op":"ready", "ready":ready})

func start_match() -> void:
	_send({"op":"start"})

func send_frame(frame: Dictionary) -> void:
	if not match_info.is_empty():
		_send({"op":"frame", "frame":frame})

func leave_room() -> void:
	# A close frame can arrive in the same poll as the last command.
	_reset(Stream.LEAVE)

func _begin(request: Dictionary) -> void:
	if server_mode or _socket or not _token.is_empty():
		return
	request.evo = Settings.evo_levels.duplicate()
	_pending = request
	_deadline = Time.get_ticks_msec() + 70000
	set_process(true)
	_connect_socket()

func _connect_socket() -> void:
	_socket = Stream.socket()
	if _retry_until:
		_deadline = Time.get_ticks_msec() + 6000
		_pending = {"op":"resume", "id":player_id, "token":_token}
	if _socket.connect_to_url(_url) != OK:
		_fail("Invalid server address.")

func _send(data: Dictionary) -> void:
	if online and _socket and _socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_socket.send_text(JSON.stringify(data))

func _reset(code := 1000) -> void:
	set_process(false)
	if _socket:
		_socket.close(code)
		_socket.poll()
		_socket = null
	_pending = {}
	_token = ""
	player_id = 0
	room = {}
	match_info = {}
	online = false
	_retry_until = 0
	_retry_at = 0

func _fail(message: String) -> void:
	_reset()
	closed.emit()
	notice.emit(message)

func _disconnected() -> void:
	if _socket:
		_socket.close()
		_socket = null
	online = false
	var now := Time.get_ticks_msec()
	_retry_at = now + 1000
	if _token.is_empty():
		# Retry a cold server, but never send a create request twice.
		if _pending.is_empty() or _retry_at >= _deadline:
			_fail("Could not reach the server. Check your connection and try again.")
		return
	if not _retry_until:
		_retry_until = now + Stream.GRACE_MS
		notice.emit("Connection lost. Reconnecting…")

func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if _retry_until and now >= _retry_until:
		_fail("Reconnect time expired.")
		return
	if not _socket:
		if now >= _retry_at:
			_connect_socket()
		return
	_socket.poll()
	if _socket.get_ready_state() == WebSocketPeer.STATE_CLOSED or (not online and now >= _deadline):
		_disconnected()
		return
	if _socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	if not _pending.is_empty():
		if _socket.get_selected_protocol() != Stream.PROTOCOL:
			_fail("Incompatible Breakline server.")
			return
		_socket.send_text(JSON.stringify(_pending))
		_pending = {}
	while _socket and _socket.get_available_packet_count() > 0:
		var packet := _socket.get_packet()
		if _socket.was_string_packet():
			var message = JSON.parse_string(packet.get_string_from_utf8())
			if message is Dictionary:
				_receive(message)
		elif not match_info.is_empty():
			var state := Stream.unpack(packet)
			if not state.is_empty():
				snapshot.emit(state)

func _receive(message: Dictionary) -> void:
	match message.get("op"):
		"joined":
			player_id = int(message.id)
			_token = message.token
			online = true
		"room":
			var was_playing := not match_info.is_empty()
			room = message.room
			# Godot parses JSON numbers as floats, even for integer roster IDs.
			room.host = int(room.host)
			room.rules = PracticeRules.from_room_dict(room.get("rules"))
			if not room.rules:
				_fail("Invalid room settings.")
				return
			for player in room.players:
				player.id = int(player.id)
				player.team = int(player.team)
			match_info = room if message.playing else {}
			if _retry_until:
				_retry_until = 0
				if was_playing and match_info.is_empty():
					leave_room()
					closed.emit()
					return
				notice.emit("Reconnected.")
			room_changed.emit(room)
			if not match_info.is_empty() and not was_playing:
				match_started.emit(match_info)
		"effect":
			if not match_info.is_empty():
				effect.emit(message.event)
		"notice":
			notice.emit(message.text)
		"reject":
			_fail(message.text)
