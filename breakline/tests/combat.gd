extends SceneTree

# godot --headless --fixed-fps 60 --path . --script res://tests/combat.gd
const Match := preload("res://scripts/combat/match.gd")
const Room := preload("res://scripts/rooms/room.gd")

var game: Match
var checks := 0
var failures := 0
var events := []
var results := []
var snapshots := 0
var rejected := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func _run() -> void:
	await _team_round()
	await _head_only()
	await _equipment()
	await _round_outcomes()
	print("Combat checks: %d, failures: %d" % [checks, failures])
	quit(1 if failures else 0)

func _ticks(count: int) -> void:
	for i in count:
		await physics_frame

func _create(overrides: Dictionary) -> void:
	events.clear()
	results.clear()
	rejected = 0
	game = Match.new()
	root.add_child(game)
	game.effect.connect(func(event: Dictionary): events.append(event))
	game.finished.connect(func(winner: int): results.append(winner))
	game.rejected.connect(func(_id: String, _message: String): rejected += 1)
	game.updated.connect(func(_state: Dictionary): snapshots += 1)
	var rules := Room.validated(overrides)
	var players := [
		{"id": "a", "team": 0, "online": true, "equipped": "ump"},
		{"id": "b", "team": 1, "online": true, "equipped": "mp40"},
	]
	if rules.b == 2:
		players.append({"id": "c", "team": 1, "online": true, "equipped": "ump"})
	game.setup(rules, players)
	await _ticks(10)
	_check(game.fighters.a.is_on_floor() and game.fighters.b.is_on_floor(), "Map spawn floor")
	_check(game.fighters.a.yaw == 0.0 and game.fighters.b.yaw == PI, "Opposite spawns")
	# A clear lane above the real arena keeps aiming checks independent of map edits.
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(50.0, 1.0, 50.0)
	floor_body.position.y = 39.5
	floor_body.add_child(shape)
	game.world.add_child(floor_body)
	game.fighters.a.position = Vector3(0, 40.05, 5)
	game.fighters.b.position = Vector3(0, 40.05, -5)
	if rules.b == 2:
		game.fighters.c.position = Vector3(1.5, 40.05, -5)
	await _ticks(10)

func _go_live() -> void:
	game.remaining = 0.0
	await physics_frame
	_check(game.phase == "live", "Round starts")

func _fire(pitch: float, yaw := 0.0) -> void:
	game.frame("a", {"fire": true, "ads": true, "pitch": pitch, "yaw": yaw})
	await physics_frame
	game.frame("a", {})

func _team_round() -> void:
	await _create({"b": 2, "revive": 1.0, "rounds": 3})
	var a = game.fighters.a
	var b = game.fighters.b
	var c = game.fighters.c
	_check(b.snapshot().inventory == ["ump", "mp40"], "Free equipped loadout")
	game.command("a", "switch", {"id": "awm"})
	game.command("a", "match_buy", {"id": "awm", "cost": -1})
	game.command("a", "match_buy", {"id": "awm"})
	game.command("a", "match_buy", {"id": "mag7"})
	_check(rejected == 3 and a.coins == 0 and a.weapon.id == "awm", "Server shop and ownership")
	game.frame("a", {"fire": true, "move": Vector2.UP})
	await physics_frame
	_check(events.is_empty() and a.position.z == 5.0, "Buy freeze")
	await _go_live()
	game.command("b", "match_buy", {"id": "awm"})
	_check(rejected == 4, "Shop closed in combat")
	await _fire(-0.06)
	_check(b.hp == 12 and events.back().type == "hit" and not events.back().head, "Body hit")
	await _fire(0.0)
	_check(a.snapshot().ammo == 4, "Server fire interval")
	await _ticks(70)
	await _fire(0.0)
	_check(b.status == "down" and events.back().type == "knock" and events.back().head, "Knock")
	await _ticks(30)
	for i in 30:
		game.frame("c", {"revive": true})
		await physics_frame
	_check(is_equal_approx(c.progress, 0.5) and b.progress == c.progress, "Shared revive progress")
	game.frame("c", {})
	await physics_frame
	_check(b.progress == 0.0 and c.progress == 0.0, "Release interrupts revive")
	for i in 61:
		game.frame("c", {"revive": true})
		await physics_frame
	_check(b.status == "up" and b.hp == 40 and events.back().type == "revive", "Successful revive")
	await _fire(0.0)
	await _ticks(70)
	await _fire(0.0, -atan(1.5 / 10.0))
	_check(b.status == "out" and c.status == "out" and a.kills == 2, "Wipe clears knocked players")
	_check(game.phase == "result" and game.score == [1, 0], "Round result")
	game.remaining = 0.0
	await physics_frame
	_check(game.phase == "buy" and game.round_number == 2 and b.hp == 100, "Round respawn")
	_check(a.snapshot().ammo == 5 and a.coins == 900, "Ammo refill, kill and round rewards")
	await _go_live()
	game.remaining = 0.0
	await physics_frame
	_check(game.phase == "result" and game.score == [1, 1], "Timeout tiebreak")
	game.remove_player("a")
	_check(game.phase == "final" and game.winner == 1, "Forfeit")
	game.remaining = 0.0
	await _ticks(3)
	_check(results == [1], "One final result after display")
	game.free()

func _head_only() -> void:
	await _create({"map": 1, "head_only": true, "ammo": false, "throwables": false, "rounds": 1})
	var a = game.fighters.a
	_check(a.snapshot().reserve == -1 and a.walls == -1 and a.grenades == -1, "Unlimited stock")
	game.command("a", "match_buy", {"id": "awm"})
	await _go_live()
	game.frame("a", {"move": Vector2(INF, NAN), "yaw": NAN, "fire": true})
	game.frame("a", {"hp": 999, "coins": 999, "pos": Vector3.ZERO, "fire": 1})
	await physics_frame
	_check(a.hp == 100 and a.coins == 0 and a.position.is_finite() and events.is_empty(), "Invalid intent")
	game.frame("b", {"crouch": true})
	await _fire(0.0)
	_check(game.fighters.b.crouched and game.fighters.b.hp == 100, "Current crouch pose blocks a standing-height hit")
	game.frame("b", {})
	await _ticks(70)
	await _fire(-0.06)
	_check(game.fighters.b.hp == 100 and events.back().type == "shot", "Body damage disabled")
	await _ticks(70)
	game.frame("a", {"grenade": true, "pitch": -0.28})
	await _ticks(135)
	_check(a.grenades == -1 and game.fighters.b.hp == 100 and events.back().type == "explosion", "Head-only blast immunity")
	game.frame("a", {"reload": true, "jump": true})
	game.frame("a", {})
	await physics_frame
	_check(a.reload_left > 0 and a.velocity.y > 0, "Input latches across packets")
	await _ticks(153)
	_check(a.snapshot().ammo == 5 and a.snapshot().reserve == -1, "Unlimited reserve reload")
	await _fire(0.0)
	_check(game.phase == "final" and game.winner == 0 and events.back().head, "Solo headshot victory")
	game.free()

func _equipment() -> void:
	await _create({"walls": 1, "grenades": 1})
	var a = game.fighters.a
	await _go_live()
	game.frame("a", {"wall": true})
	game.frame("a", {})
	await physics_frame
	_check(a.walls == 0 and game.world.walls().size() == 1, "Wall placement and stock")
	var other := Match.Space.new()
	root.add_child(other)
	other.setup(1)
	_check(other.visible_between(a.eye(), game.fighters.b.eye()), "Barriers are isolated by room")
	other.free()
	snapshots = 0
	await _ticks(60)
	_check(snapshots == 20, "Snapshots at 20 Hz, got %d" % snapshots)
	await _fire(0.0)
	_check(events.back().type == "shot" and events.back().end.z > 2.5, "Wall blocks shots")
	await _ticks(6)
	game.frame("a", {"reload": true})
	await _ticks(100)
	_check(a.snapshot().ammo == 30 and a.snapshot().reserve == 119, "Finite reserve reload")
	game.frame("a", {"grenade": true})
	game.frame("a", {})
	await physics_frame
	_check(a.grenades == 0 and game.world.grenades().size() == 1, "Grenade placement and stock")
	await _ticks(135)
	_check(game.world.grenades().is_empty() and events.back().type == "explosion", "Grenade detonation")
	game.frame("a", {"move": Vector2.ONE})
	game.set_online("a", false)
	game.frame("a", {"move": Vector2.ONE, "fire": true})
	await _ticks(15)
	_check(a.position.z == 5.0 and a.snapshot().ammo == 30, "Disconnect cancels input")
	game.set_online("a", true)
	for i in 45:
		game.frame("a", {"move": Vector2.DOWN, "sprint": true})
		await physics_frame
	_check(a.position.z < 4.0 and a.position.z > 3.0, "Reconnect and server movement collision")
	game.free()

func _round_outcomes() -> void:
	await _create({"rounds": 1})
	await _go_live()
	game.frame("a", {"grenade": true, "pitch": -0.28})
	await _ticks(135)
	_check(game.winner == 0 and game.fighters.b.status == "out", "Grenade splash damage")
	game.free()
	await _create({"rounds": 1})
	for id in ["a", "b"]:
		game.command(id, "match_buy", {"id": "awm"})
	await _go_live()
	for id in ["a", "b"]:
		game.frame(id, {"fire": true, "ads": true})
		game.frame(id, {})
	await physics_frame
	_check(game.phase == "final" and game.winner == -1 and game.score == [0, 0], "Simultaneous elimination draw")
	game.free()
