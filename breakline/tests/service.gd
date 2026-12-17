extends SceneTree

# godot --headless --path . --script res://tests/service.gd
const Service := preload("res://server/service.gd")
const Room := preload("res://scripts/rooms/room.gd")
const Catalog := preload("res://scripts/weapons/catalog.gd")

var service: Service
var events := {}
var failed := 0
var checks := 0
var folder := "user://service-test-" + Crypto.new().generate_random_bytes(8).hex_encode()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	OS.unset_environment("MAX_MATCHES")
	_start()
	for test in [_settings, _recovery, _accounts, _rooms, _matches, _capacity]:
		if test.call() != true:
			_check(false, "Aborted: " + str(test))
	service.free()
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	print("Service checks: %d, failures: %d" % [checks, failed])
	quit(1 if failed else 0)


func _start() -> void:
	events.clear()
	service = Service.new(folder)
	root.add_child(service)
	service.outgoing.connect(func(peer: int, kind: String, data: Dictionary):
		if not events.has(peer):
			events[peer] = {}
		events[peer][kind] = data
	)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(label)


func _rejected(peer: int, op: String, data: Dictionary = {}) -> void:
	if events.has(peer):
		events[peer].erase("notice")
	service.request(peer, op, data)
	_check(events.get(peer, {}).has("notice"), "Expected rejection: " + op)


func _new(peer: int, nickname: String) -> Dictionary:
	service.request(peer, "hello", {"name": nickname, "token": "", "coins": 999999})
	return events[peer].profile


func _settings() -> bool:
	_check(Room.validated({}) == Room.DEFAULTS, "Default rules")
	for a in range(1, 5):
		for b in range(1, 5):
			var rules := Room.validated({"a": a, "b": b})
			var room := Room.new("TEST", "0", rules, "")
			var counts := [0, 0]
			for i in a + b:
				room.join(str(i), "Player", "")
				counts[room.players[str(i)].team] += 1
			_check(counts == [a, b] and room.full(), "Assignment %dv%d" % [a, b])
	for invalid in [null, [], {"a": 0}, {"b": 5}, {"coins": 1000000}, {"rounds": 26},
			{"head_only": 1}, {"ammo": "yes"}, {"throwables": []}, {"walls": -1},
			{"grenades": 100}, {"revive": NAN}, {"revive": INF}, {"map": 2}, {"extra": true}]:
		_check(Room.validated(invalid).is_empty(), "Invalid rules: " + str(invalid))
	return true


func _recovery() -> bool:
	for unknown in ["invalid", "a".repeat(64)]:
		service.request(5, "hello", {"token": unknown, "name": "Cove", "coins": 999999})
		var replacement: Dictionary = events[5].profile
		_check(events[5].notice.message.contains("new profile"), "Explain replaced sign-in")
		_check(replacement.token.length() == 64 and replacement.token != unknown, "Issue fresh credential")
		_check(replacement.name == "Cove" and replacement.coins != 999999, "Recover to server defaults")
		service.lost(5)
		events.erase(5)
		service.request(5, "hello", {"token": replacement.token})
		_check(events[5].profile.id == replacement.id and not events[5].has("notice"), "Reconnect after recovery")
		service.lost(5)
		events.erase(5)
	return true


func _accounts() -> bool:
	_rejected(2, "create")
	_rejected(2, "hello", {"token": 1})
	var a := _new(2, "Ash")
	var b := _new(3, "Bay")
	_check(a.coins != 999999 and a.owned == ["ump"] and a.equipped == "ump", "Initial inventory")
	_rejected(4, "hello", {"token": a.token})
	_rejected(2, "equip", {"id": "mp40"})
	_rejected(2, "buy", {"id": "unknown"})
	_rejected(2, "buy", {"id": "awm", "price": 0})
	service.request(2, "buy", {"id": "mp40", "price": -100})
	service.request(2, "equip", {"id": "mp40"})
	_rejected(2, "buy", {"id": "mp40"})
	service.request(2, "rename", {"name": "Ridge"})
	_rejected(2, "rename", {"name": "x\ny"})
	service.request(2, "friend", {"id": b.id})
	_check(events[3].profile.requests == [{"id": a.id, "name": "Ridge"}], "Pending request")
	service.request(3, "friend", {"id": a.id})
	_check(events[2].profile.friends == [{"id": b.id, "name": "Bay", "online": true}], "Reciprocal acceptance")
	service.lost(3)
	_check(not events[2].profile.friends[0].online, "Offline presence")
	var file := folder.path_join(a.id + ".json")
	_check(not FileAccess.get_file_as_string(file).contains(a.token), "No raw account token on disk")
	service.free()
	_start()
	service.request(2, "hello", {"token": a.token, "name": "Not the stored name"})
	var restored: Dictionary = events[2].profile
	_check(restored.id == a.id and restored.name == "Ridge", "Persistent identity")
	_check(restored.coins == a.coins - Catalog.get_weapon("mp40").price, "Exactly one purchase")
	_check(restored.equipped == "mp40" and "mp40" in restored.owned, "Persistent loadout")
	service.request(3, "hello", {"token": b.token})
	_check(events[2].profile.friends[0].online and not events[2].profile.has("token"), "Persistent friendship and presence")
	service.request(2, "unfriend", {"id": b.id})
	_check(events[2].profile.friends.is_empty() and events[3].profile.friends.is_empty(), "Mutual removal")
	return true


func _rooms() -> bool:
	var a := _new(10, "North")
	var b := _new(11, "South")
	var c := _new(12, "East")
	service.request(10, "friend", {"id": b.id})
	service.request(11, "friend", {"id": a.id})
	_rejected(10, "create", {"settings": {"coins": -1}})
	service.request(10, "create", {"password": "test", "settings": {"coins": 99999, "ammo": false}})
	var room: Dictionary = events[10].room
	var code: String = room.id
	_check(room.locked and not room.has("password") and not room.settings.ammo, "Private settings")
	_rejected(10, "invite", {"id": c.id})
	service.request(10, "invite", {"id": b.id})
	_check(events[11].invite == {"id": code, "name": a.name}, "Private invitation")
	_rejected(11, "join", {"id": code, "password": "bad"})
	service.request(11, "join", {"id": code, "password": "test", "team": 0})
	_check(events[10].room.players[1].team == 1, "Server assigns teams")
	_rejected(12, "join", {"id": code, "password": "test"})
	_rejected(11, "configure", {"settings": {"a": 2}})
	_rejected(11, "kick", {"id": a.id})
	_rejected(11, "team", {"id": a.id, "team": 1})
	_rejected(10, "start")
	service.request(11, "ready", {"ready": true})
	service.request(10, "team", {"id": b.id, "team": 0})
	_check(events[10].room.players[0].team == 1 and not events[10].room.players[1].ready, "Reassignment invalidates readiness")
	service.request(10, "configure", {"settings": {"a": 2, "revive": 2.5}})
	service.request(12, "join", {"id": code, "password": "test"})
	_rejected(10, "configure", {"settings": {"a": 1}})
	service.request(10, "transfer", {"id": b.id})
	service.request(11, "kick", {"id": c.id})
	_check(events[12].room.is_empty() and events[10].room.owner == b.id, "Owner transfer and kick")
	_rejected(12, "join", {"id": code, "password": "test"})
	service.lost(11)
	_check(not events[10].room.players[1].online, "Disconnected slot retained")
	service.request(13, "hello", {"token": b.token})
	_check(events[13].room.id == code and events[13].room.owner == b.id, "Reconnected owner")
	service.lost(13)
	service._expire(Time.get_ticks_msec() + Service.GRACE_MS + 1)
	_check(events[10].room.owner == a.id and events[10].room.players.size() == 1, "Expired slot and ownership migration")
	service.request(10, "leave", {})
	_rejected(10, "join", {"id": code, "password": "test"})
	return true


func _ready_room(host: int, map_id: int = 0) -> String:
	service.request(host, "create", {"settings": {"map": map_id}})
	var code: String = events[host].room.id
	service.request(host + 1, "join", {"id": code})
	service.request(host + 1, "ready", {"ready": true})
	return code


func _matches() -> bool:
	var audiences := {}
	var states := {}
	var closed := []
	service.view.connect(func(code: String, peers: Array, state: Dictionary):
		audiences[code] = peers
		states[code] = state
	)
	service.closed.connect(func(code: String): closed.append(code))
	var a := _new(20, "Ash")
	var b := _new(21, "Bay")
	_new(22, "Coast")
	_new(23, "Dawn")
	service.request(20, "buy", {"id": "mp40"})
	service.request(20, "equip", {"id": "mp40"})
	var balance: int = events[20].profile.coins
	for host in [20, 22]:
		_ready_room(host, 0 if host == 20 else 1)
		service.request(host, "start", {})
	var code: String = events[20].room.id
	var second: String = events[22].room.id
	_check(audiences[code] == [20, 21] and audiences[second] == [22, 23], "Separate match audiences")
	_new(25, "Elm")
	_new(26, "Fern")
	var third := _ready_room(25)
	_rejected(25, "start")
	_check("capacity" in events[25].notice.message and not events[25].room.playing, "Third room waits at capacity")
	_check(not service._rooms[third].game and not audiences.has(third), "Rejected match never starts")
	_check(states[code].players[a.id].weapon == "mp40", "Owned loadout on start")
	_rejected(20, "configure", {"settings": {"coins": 999999}})
	_rejected(21, "switch", {"id": "awm"})
	_rejected(20, "buy", {"id": "m590"})
	var game: Node = service._rooms[code].game
	service.request(21, "match_buy", {"id": "mp40", "cost": -1})
	service.frame(21, {"yaw": 0.5, "id": a.id})
	game._physics_process(0.06)
	_check(states[code].players[b.id].coins == 1500 - Catalog.get_weapon("mp40").cost, "Authoritative match price")
	_check(is_equal_approx(states[code].players[b.id].yaw, 0.5) and states[code].players[a.id].yaw != 0.5, "Authenticated frame owner")
	service.lost(21)
	game._physics_process(0.06)
	_check(audiences[code] == [20], "No views for disconnected peers")
	service.request(24, "hello", {"token": b.token})
	service.request(24, "switch", {"id": "ump"})
	game._physics_process(0.06)
	_check(audiences[code] == [20, 24] and events[24].room.playing, "Recover active match on a new peer")
	_check(events[24].profile.coins == b.coins and states[code].players[b.id].weapon == "ump", "Separate match and permanent balances")
	service.request(24, "leave", {})
	game._physics_process(10.0)
	_check(closed == [code] and not events[20].room.playing and events[22].room.playing, "Independent match cleanup")
	_check(events[20].profile.coins == balance + 300, "Winner reward")
	service.request(25, "start", {})
	_check(events[25].room.playing and audiences[third] == [25, 26], "Retry after a match finishes")
	service.request(22, "leave", {})
	service.request(23, "leave", {})
	_check(closed == [code, second], "Abandoned match cleanup")
	service.free()
	_start()
	service.request(20, "hello", {"token": a.token})
	_check(events[20].profile.coins == balance + 300, "Persisted reward")
	return true


func _capacity() -> bool:
	service.free()
	OS.set_environment("MAX_MATCHES", "1")
	_start()
	OS.unset_environment("MAX_MATCHES")
	for host in [30, 32]:
		_new(host, "Host%d" % host)
		_new(host + 1, "Guest%d" % host)
		_ready_room(host)
	service.request(30, "start", {})
	_check(events[30].room.playing, "Waiting rooms do not consume capacity")
	_rejected(32, "start")
	_check(not events[32].room.playing, "Configured single-match limit")
	service.request(30, "leave", {})
	service.request(31, "leave", {})
	service.request(32, "start", {})
	_check(events[32].room.playing, "Retry after a match is abandoned")
	return true
