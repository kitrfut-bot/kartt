extends Node

# Each instance has its own data directory, credentials and real ENet connection.
var is_host := false
var code_file: String
var phase := "login"
var account := ""
var origin: Vector3
var elapsed := 0.0
var saw_fire := false

func _ready() -> void:
	is_host = OS.get_cmdline_user_args().has("--owner")
	code_file = OS.get_environment("ROOM_FILE")
	Net.notice.connect(func(message):
		if phase == "bad password" and message == "Incorrect room password.":
			phase = "join"
			Net.command("join", {"id": _code(), "password": "squad"})
		else:
			_fail(message)
	)
	Net.effect.connect(func(event):
		if event.type == "shot" and event.id == account:
			saw_fire = true
	)
	Net.start()

func _code() -> String:
	return FileAccess.get_file_as_string(code_file).strip_edges()

func _fail(message: String) -> void:
	push_error("%s: %s" % [phase, message])
	get_tree().quit(1)
	set_process(false)

func _process(dt: float) -> void:
	elapsed += dt
	if elapsed > 32:
		_fail("Timeout")
		return
	if not Net.online:
		return
	for stream in Net.get_node("Matches").get_children():
		if str(stream.name) != _code():
			_fail("Foreign match replicated")
			return
	match phase:
		"login":
			account = Net.profile.id
			if is_host:
				Net.command("create", {"password": "squad", "settings": {"rounds": 1, "coins": 12500, "map": int(OS.get_environment("ARENA"))}})
				phase = "create"
			elif FileAccess.file_exists(code_file):
				phase = "bad password"
				Net.command("join", {"id": _code(), "password": "incorrect"})
		"create":
			if not Net.room.is_empty():
				var file := FileAccess.open(code_file, FileAccess.WRITE)
				file.store_string(Net.room.id)
				file.close()
				phase = "ready"
		"join":
			if not Net.room.is_empty():
				phase = "replication"
				Net.command("ready", {"ready": true})
		"ready":
			if Net.room.players.size() == 2 and Net.room.players[1].ready:
				Net.command("start")
				phase = "replication"
		"replication":
			if not Net.snapshot.is_empty():
				if Net.snapshot.players.size() != 2 or Net.snapshot.players[account].coins != 12500:
					_fail("Unexpected player or initial balance")
					return
				phase = "reconnect" if not is_host else "live"
				if not is_host:
					Net.connect_to(Net.host, Net.port)
		"reconnect":
			if account != Net.profile.id:
				_fail("Identity changed on reconnect")
			elif not Net.snapshot.is_empty():
				phase = "live"
		"live":
			if Net.snapshot.get("phase") == "live":
				origin = Net.snapshot.players[account].pos
				phase = "movement"
		"movement":
			Net.input_frame({"move": Vector2(0.2, 0.9), "fire": true})
			var p: Dictionary = Net.snapshot.players[account]
			if p.pos.distance_to(origin) > 0.5 and p.ammo < 30 and saw_fire:
				phase = "finish"
				if not is_host:
					Net.command("leave")
		"finish":
			if (is_host and Net.snapshot.get("phase") == "final" and Net.snapshot.winner == 0) or (not is_host and Net.room.is_empty()):
				print("PASS: ", "owner" if is_host else "guest")
				get_tree().quit()
