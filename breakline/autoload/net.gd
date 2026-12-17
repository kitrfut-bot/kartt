extends Node

signal connection_changed
signal profile_changed
signal room_changed
signal received(state: Dictionary)
signal effect(event: Dictionary)
signal notice(message: String)
signal invitation(data: Dictionary)

const Stream := preload("res://scripts/networking/match_stream.gd")
const PREF_FILE := "user://breakline.cfg"
const PORT := 24770
const WAKE_MS := 90000
const RACING_HOST := "server189.onrender.com"
const PUBLIC_PORT := 443
const PROTOCOL := "breakline-1"
const LOCAL := ["localhost", "127.0.0.1", "::1"]

var dedicated := false
var online := false
var connecting := false
var default_host := ""
var default_port := PUBLIC_PORT
var host := ""
var port := PUBLIC_PORT
var profile: Dictionary = {}
var room: Dictionary = {}
var snapshot: Dictionary = {}
var prefs := {
	"camera": 1.0, "ads": 0.65, "scope": 0.35, "assist": 0.3,
	"quality": 1, "music": 0.4, "sound": 0.8, "fpp": false,
}
var _settings := ConfigFile.new()
var _service: Node
var _offline: Node
var _spawner := MultiplayerSpawner.new()
var _streams := Node.new()
var _pending := {}
var _args := {}
var _deadline := 0
var _wake_until := 0
var _retry_at := 0
var _reconnect := false

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		_args[parts[0]] = parts[1] if parts.size() > 1 else ""
	dedicated = _args.has("server") or OS.has_feature("dedicated_server")
	if not dedicated:
		_settings.load(PREF_FILE)
		if OS.has_feature("web"):
			var location = JavaScriptBridge.get_interface("window").location
			var local_http: bool = location.protocol == "http:" and location.hostname in LOCAL
			default_host = ("ws://" if local_http else "wss://") + str(location.hostname)
			default_port = (80 if local_http else PUBLIC_PORT) if location.port == "" else int(location.port)
			host = default_host
		else:
			var config := ConfigFile.new()
			if config.load("res://server.cfg") == OK:
				default_host = str(config.get_value("network", "host", "")).strip_edges().trim_suffix("/").replace("https://", "wss://")
				default_port = int(config.get_value("network", "port", PUBLIC_PORT))
			host = _args.get("host", _settings.get_value("network", "host", default_host))
			if host.trim_prefix("wss://").to_lower() == RACING_HOST:
				host = default_host
		for key in prefs:
			var val = _settings.get_value("preferences", key, prefs[key])
			if typeof(val) == typeof(prefs[key]):
				prefs[key] = val
	if dedicated:
		port = int(_args.get("port", PORT))
	elif _args.has("host"):
		port = int(_args.get("port", PUBLIC_PORT if host.begins_with("wss://") else PORT))
	else:
		port = default_port if OS.has_feature("web") else int(_settings.get_value("network", "port", default_port))
	multiplayer.server_relay = false
	multiplayer.max_sync_packet_size = 8192
	_streams.name = "Matches"
	add_child(_streams)
	_spawner.name = "MatchSpawner"
	_spawner.spawn_path = ^"../Matches"
	_spawner.spawn_function = _new_stream
	add_child(_spawner)

func start() -> void:
	if dedicated:
		multiplayer.peer_connected.connect(_joined)
		multiplayer.peer_disconnected.connect(_lost)
		var err := _listen()
		if err != OK:
			push_error("Cannot start dedicated server: " + error_string(err))
			get_tree().quit(1)
		return
	multiplayer.connected_to_server.connect(_authenticate)
	multiplayer.connection_failed.connect(_disconnected)
	multiplayer.server_disconnected.connect(_disconnected)
	apply_quality()
	if not host.is_empty():
		connect_to(host, port)

func _listen() -> Error:
	var socket := _args.has("websocket")
	var secure := _args.has("cert") and _args.has("key")
	var options: TLSOptions
	if secure:
		var cert := X509Certificate.new()
		var key := CryptoKey.new()
		if cert.load(_args.cert) != OK or key.load(_args.key) != OK:
			return ERR_CANT_OPEN
		options = TLSOptions.server(key, cert)
	elif _args.has("cert") or _args.has("key"):
		return ERR_INVALID_PARAMETER
	var peer: MultiplayerPeer
	var err: Error
	var transport: String
	if socket:
		var ws := WebSocketMultiplayerPeer.new()
		ws.supported_protocols = PackedStringArray([PROTOCOL])
		var address := "0.0.0.0" if secure or _args.has("behind-proxy") else "127.0.0.1"
		err = ws.create_server(port, address, options)
		peer = ws
		transport = "WSS" if secure else "WebSocket on " + address
	else:
		var enet := ENetMultiplayerPeer.new()
		if not secure:
			enet.set_bind_ip("127.0.0.1")
		err = enet.create_server(port, 256)
		if err == OK and secure:
			err = enet.host.dtls_server_setup(options)
		peer = enet
		transport = "ENet DTLS" if secure else "ENet loopback"
	if err != OK:
		return err
	_service = load("res://server/service.gd").new()
	add_child(_service)
	_service.outgoing.connect(_send)
	_service.view.connect(_publish)
	_service.closed.connect(_close_match)
	multiplayer.multiplayer_peer = peer
	print("Breakline listening on %d (%s)" % [port, transport])
	return OK

func _joined(id: int) -> void:
	if multiplayer.multiplayer_peer is WebSocketMultiplayerPeer:
		multiplayer.multiplayer_peer.get_peer(id).heartbeat_interval = 10.0
	_pending[id] = Time.get_ticks_msec() + 10000
	print("Connected: ", id)

func _lost(id: int) -> void:
	_pending.erase(id)
	_service.lost(id)
	print("Disconnected: ", id)

func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if dedicated:
		for id in _pending.keys():
			if now > _pending[id]:
				_pending.erase(id)
				multiplayer.multiplayer_peer.disconnect_peer(id)
	elif _retry_at > 0 and now >= _retry_at:
		if now >= _wake_until:
			_retry_at = 0
			_disconnected()
		else:
			_dial()
	elif connecting and now >= _deadline:
		_disconnected()

func connect_to(address: String, server_port: int) -> void:
	if dedicated or _offline:
		return
	address = address.strip_edges().trim_suffix("/").replace("https://", "wss://")
	var hostname := address.trim_prefix("wss://").trim_prefix("ws://")
	if hostname.to_lower().trim_suffix(".") == RACING_HOST:
		notice.emit("Use your new Breakline service, not the racing server.")
		return
	if OS.has_feature("web") and not address.begins_with("wss://") and not (hostname in LOCAL and address.begins_with("ws://")):
		notice.emit("Enter the HTTPS address of your Breakline service.")
		return
	if hostname.is_empty() or hostname.contains("/") or hostname.contains("@") or hostname.contains(":") and hostname != "::1" or server_port < 1 or server_port > 65535:
		notice.emit("Enter a server address and port (1–65535).")
		return
	_reset()
	if address != host or server_port != port:
		_reconnect = false
	host = address
	port = server_port
	_wake_until = Time.get_ticks_msec() + WAKE_MS if host.begins_with("wss://") else 0
	_dial()

func _dial() -> void:
	_retry_at = 0
	var socket := host.begins_with("wss://") or host.begins_with("ws://")
	_deadline = _wake_until if _wake_until else Time.get_ticks_msec() + 7500
	connecting = true
	connection_changed.emit()
	var ca: X509Certificate
	if _args.has("ca"):
		ca = X509Certificate.new()
		if ca.load(_args.ca) != OK:
			_disconnected()
			return
	var peer: MultiplayerPeer
	var err: Error
	if socket:
		var ws := WebSocketMultiplayerPeer.new()
		ws.supported_protocols = PackedStringArray([PROTOCOL])
		ws.handshake_timeout = WAKE_MS / 1000.0
		err = ws.create_client("%s:%d/breakline" % [host, port], null if OS.has_feature("web") else TLSOptions.client(ca))
		peer = ws
	else:
		var enet := ENetMultiplayerPeer.new()
		err = enet.create_client(host, port)
		# Install DTLS before the first ENet poll. Plaintext is loopback-only.
		if err == OK and (not LOCAL.has(host) or ca != null):
			err = enet.host.dtls_client_setup(host, TLSOptions.client(ca))
		peer = enet
	if err != OK:
		_disconnected()
		return
	multiplayer.multiplayer_peer = peer

func _reset() -> void:
	online = false
	connecting = false
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	for stream in _streams.get_children():
		stream.free()
	snapshot = {}
	profile = {}
	if not room.is_empty():
		room = {}
		room_changed.emit()

func _disconnected() -> void:
	if not online and not connecting or _retry_at > 0:
		return
	var now := Time.get_ticks_msec()
	if online and _reconnect:
		_wake_until = now + WAKE_MS
	_reset()
	if _wake_until > now:
		connecting = true
		_retry_at = mini(_wake_until, now + 1500)
	else:
		_reconnect = false
		notice.emit("Server unavailable. Check the address or try again.")
	connection_changed.emit()

func _identity_key() -> String:
	return ("%s:%d" % [host, port]).sha256_text()

func _authenticate() -> void:
	print("Connected to server")
	if multiplayer.multiplayer_peer is WebSocketMultiplayerPeer:
		var ws: WebSocketPeer = multiplayer.multiplayer_peer.get_peer(1)
		if ws.get_selected_protocol() != PROTOCOL:
			_wake_until = 0
			_disconnected()
			notice.emit("This host does not run a compatible Breakline server.")
			return
		ws.heartbeat_interval = 10.0
	_request.rpc_id(1, "hello", {
		"token": _settings.get_value("sessions", _identity_key(), ""),
		"name": _args.get("name", "Rookie"),
	})

func start_offline(rules: Dictionary, difficulty: int) -> void:
	if dedicated or _offline or not room.is_empty():
		return
	var nickname: String = profile.get("name", "Player")
	_retry_at = 0
	_reconnect = false
	_reset()
	_offline = load("res://scripts/offline/local_match.gd").new()
	add_child(_offline)
	_offline.updated.connect(_local_state)
	_offline.effect.connect(effect.emit)
	_offline.finished.connect(_end_offline)
	_offline.rejected.connect(_local_rejection)
	# Local matches never touch account credentials, unlocks or the server wallet.
	profile = {"id": "local", "name": nickname}
	room = _offline.make_room(rules.duplicate(), nickname)
	_offline.begin(room, difficulty)
	room_changed.emit()

func _local_state(state: Dictionary) -> void:
	snapshot = state
	received.emit(state)

func _local_rejection(id: String, message: String) -> void:
	if id == "local":
		notice.emit(message)

func _end_offline(_winner := -1) -> void:
	if not _offline:
		return
	_offline.set_physics_process(false)
	_offline.queue_free()
	_offline = null
	snapshot = {}
	profile = {}
	room = {}
	room_changed.emit()

func command(op: String, data: Dictionary = {}) -> void:
	if _offline:
		if op == "leave":
			_end_offline()
		elif op in ["match_buy", "switch"]:
			_offline.command("local", op, data)
	elif online:
		_request.rpc_id(1, op, data)
	else:
		notice.emit("Connect to a server to play online.")

func input_frame(data: Dictionary) -> void:
	if _offline:
		_offline.frame("local", data)
	elif online and room.get("playing", false):
		_frame.rpc_id(1, data)

@rpc("any_peer", "call_remote", "reliable")
func _request(op: String, data: Dictionary) -> void:
	if dedicated:
		_service.request(multiplayer.get_remote_sender_id(), op, data)

@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _frame(data: Dictionary) -> void:
	if dedicated:
		_service.frame(multiplayer.get_remote_sender_id(), data)

func _send(peer: int, kind: String, data: Dictionary) -> void:
	if multiplayer.get_peers().has(peer):
		if kind == "profile":
			_pending.erase(peer)
		if kind == "effect" and data.get("type") == "shot":
			_tracer.rpc_id(peer, data)
		else:
			_message.rpc_id(peer, kind, data)

@rpc("authority", "call_remote", "unreliable", 2)
func _tracer(data: Dictionary) -> void:
	if room.get("playing", false):
		effect.emit(data)

@rpc("authority", "call_remote", "reliable")
func _message(kind: String, data: Dictionary) -> void:
	match kind:
		"profile":
			if data.has("token"):
				_settings.set_value("sessions", _identity_key(), data.token)
				data.erase("token")
				save_prefs()
			profile = data
			if not online:
				_wake_until = 0
				online = true
				_reconnect = true
				connecting = false
				connection_changed.emit()
			profile_changed.emit()
		"room":
			room = data
			if not room.get("playing", false):
				snapshot = {}
			room_changed.emit()
		"effect":
			effect.emit(data)
		"notice":
			notice.emit(data.message)
		"invite":
			invitation.emit(data)

func _new_stream(id: String) -> Node:
	var stream := Stream.new()
	stream.name = id
	if not dedicated:
		stream.sync.synchronized.connect(_receive.bind(stream))
	return stream

func _receive(stream: Node) -> void:
	if room.get("id") != str(stream.name) or not room.get("playing", false):
		return
	snapshot = stream.read_state()
	if not snapshot.is_empty():
		received.emit(snapshot)

func _publish(id: String, peers: Array, state: Dictionary) -> void:
	var stream := _streams.get_node_or_null(id)
	if not stream:
		stream = _spawner.spawn(id)
	stream.publish(peers, state)

func _close_match(id: String) -> void:
	var stream := _streams.get_node_or_null(id)
	if stream:
		stream.queue_free()

func save_prefs() -> void:
	for key in prefs:
		_settings.set_value("preferences", key, prefs[key])
	_settings.set_value("network", "host", host)
	_settings.set_value("network", "port", port)
	if _settings.save(PREF_FILE) != OK:
		notice.emit("Unable to save local preferences.")
	apply_quality()

func apply_quality() -> void:
	var quality := clampi(prefs.quality, 0, 2)
	get_viewport().scaling_3d_scale = [0.6, 0.82, 1.0][quality]
	get_viewport().msaa_3d = Viewport.MSAA_2X if quality == 2 else Viewport.MSAA_DISABLED
	RenderingServer.directional_shadow_atlas_set_size([512, 1024, 2048][quality], true)
	Engine.max_fps = 30 if quality == 0 else 60
