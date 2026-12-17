extends SceneTree
## Drive the actual lobby, WebSocket autoload, match scene and controls on each peer.

var net: Node
var host := false
var code_file := ""
var stage := "startup"
var shot_seen := false
var blast_seen := false
var remote_moved := false
var captured := false

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--code-file="):
			code_file = arg.trim_prefix("--code-file=")
		elif arg == "--host-player":
			host = true
	create_timer(55.0).timeout.connect(func(): fail("timeout at " + stage))
	run.call_deferred()

func fail(message: String) -> void:
	printerr("FAIL ", message)
	quit(1)

func checkpoint(message: String) -> void:
	stage = message
	print("ok ", message)

func capture(label: String) -> void:
	if DisplayServer.get_name() == "headless" or not host:
		return
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(code_file.get_base_dir() + "/" + label + ".png")
	RenderingServer.render_loop_enabled = false

func run() -> void:
	net = root.get_node("Net")
	var settings := root.get_node("Settings")
	settings.evo_levels = {&"m590":7, &"pistol":3} if host else {&"smg":5, &"pistol":2}
	net.notice.connect(func(message): print("notice ", message))
	net.effect.connect(func(event):
		if event.type == "shot":
			shot_seen = true
		if event.type == "blast":
			blast_seen = true)
	net.snapshot.connect(func(state):
		for actor in state.actors:
			if int(actor.peer) != net.player_id and absf(actor.p[2]) < 20.5:
				remote_moved = true)
	change_scene_to_file("res://scenes/lobby.tscn")
	await scene_changed
	current_scene._modes[1].pressed.emit()
	current_scene._arenas[0].pressed.emit()
	current_scene._play.pressed.emit()
	await process_frame
	var panel = current_scene._room
	panel._name_field.text = "Swift" if host else "Comet"
	if host:
		panel.find_child("1v1", true, false).pressed.emit()
		panel.find_child("PRACTICE MODS", true, false).pressed.emit()
		var mods = panel._mods
		mods.find_child("rounds_to_win_plus", true, false).pressed.emit()
		mods.find_child("KIT + MAP", true, false).pressed.emit()
		mods.find_child("map_id", true, false).pressed.emit()
		mods.find_child("grenades_plus", true, false).pressed.emit()
		mods.find_child("unlimited_ammo", true, false).pressed.emit()
		mods.find_child("APPLY", true, false).pressed.emit()
		await capture("entry")
		panel.find_child("CREATE ROOM", true, false).pressed.emit()
		while net.room.is_empty():
			await process_frame
		var f := FileAccess.open(code_file, FileAccess.WRITE)
		f.store_string(net.room.code)
		f.close()
	else:
		while not FileAccess.file_exists(code_file) or FileAccess.get_file_as_string(code_file).is_empty():
			await process_frame
		panel._code.text = FileAccess.get_file_as_string(code_file)
		panel.find_child("JOIN ROOM", true, false).pressed.emit()
	while net.room.is_empty() or net.room.players.size() < 2:
		await process_frame
	var rules: PracticeRules = net.room.rules
	if rules.blue_size != 1 or rules.red_size != 1 or rules.map_id != 1 or rules.rounds_to_win != 5 or not rules.unlimited_ammo:
		fail("host mods not shared on create")
		return
	checkpoint("two peers joined a 1v1 Foundry room with mods")
	if host:
		panel.find_child("SWITCH SIDE", true, false).pressed.emit()
	else:
		panel.find_child("VIEW MODS", true, false).pressed.emit()
		var view = panel._mods
		var target = view.find_child("rounds_to_win", true, false)
		if not target is Label or target.text != "5" or view.find_child("APPLY", true, false):
			fail("guest mod controls are editable")
			return
		view.find_child("DONE", true, false).pressed.emit()
	while int(net.room.players[0].team) != 1:
		await process_frame
	checkpoint("changed sides")
	panel.find_child("READY UP", true, false).pressed.emit()
	if host:
		while not net.room.players.all(func(p): return p.ready):
			await process_frame
		panel.find_child("PRACTICE MODS", true, false).pressed.emit()
		var editor = panel._mods
		editor.find_child("starting_coins_plus", true, false).pressed.emit()
		editor.find_child("buy_time_plus", true, false).pressed.emit()
		editor.find_child("round_time_plus", true, false).pressed.emit()
		editor.find_child("COMBAT", true, false).pressed.emit()
		editor.find_child("aim_assist", true, false).pressed.emit()
		editor.find_child("camera_mode", true, false).pressed.emit()
		editor.find_child("camera_mode", true, false).pressed.emit()
		editor.find_child("headshot_only", true, false).pressed.emit()
		editor.find_child("friendly_fire", true, false).pressed.emit()
		editor.find_child("knock_revive", true, false).pressed.emit()
		editor.find_child("bot_difficulty", true, false).pressed.emit()
		editor.find_child("APPLY", true, false).pressed.emit()
	while net.room.rules.starting_coins != 1500:
		await process_frame
	if not panel.find_child("READY UP", true, false):
		fail("changing mods must reset readiness")
		return
	checkpoint("room changes reset readiness")
	panel.find_child("READY UP", true, false).pressed.emit()
	if host:
		while not net.room.players.all(func(p): return p.ready):
			await process_frame
		await capture("room")
		panel.find_child("START MATCH", true, false).pressed.emit()
	await scene_changed
	var game = current_scene
	var mm = game.match_mgr
	while not game.hud.is_buy_open():
		await process_frame
	if mm.rules == null or game.level.blue_spawns[2].x != 13.0:
		fail("incorrect arena")
		return
	var expected := {
		"blue_size":1, "red_size":1, "map_id":1, "rounds_to_win":5, "starting_coins":1500,
		"buy_time":20, "round_time":135, "grenades":2, "unlimited_ammo":true, "aim_assist":2,
		"camera_mode":2, "headshot_only":true, "friendly_fire":true, "knock_revive":false, "bot_difficulty":2,
	}
	if mm.rules.to_room_dict() != expected or game.player.rules.to_room_dict() != expected \
			or mm.player_coins != 1500 or mm.field_gear.grenades != 2 or mm.time_left <= 15 or mm.time_left > 20:
		fail("host mods missing from the active match")
		return
	if mm._remote.size() != 1 or mm._remote.values()[0].avatar._evo_level != (2 if host else 3):
		fail("remote sidearm skin missing at spawn")
		return
	checkpoint("both room and match use the applied mods")
	# Both clients must inspect the starting skin before either replaces it.
	var marker := code_file + (".host" if host else ".guest")
	var peer_marker := code_file + (".guest" if host else ".host")
	FileAccess.open(marker, FileAccess.WRITE).close()
	while not FileAccess.file_exists(peer_marker):
		await process_frame
	var order := &"m590" if host else &"smg"
	mm.try_buy(order)
	while game.player.weapons.current().id != order:
		await process_frame
	checkpoint("server confirmed purchase")
	mm.ready_up()
	while mm.phase != RoundSimulation.Phase.LIVE:
		await process_frame
	Input.action_press("view_toggle")
	await process_frame
	await process_frame
	Input.action_release("view_toggle")
	if not game.player.third_person or game.player.weapons.reserve() != -1 or mm.time_left <= 120 or mm.time_left > 135:
		fail("live camera lock, unlimited reserve or clock")
		return
	for remote in mm._remote.values():
		if remote.rules.to_room_dict() != expected:
			fail("remote avatar missing match rules")
			return
		if remote.avatar._evo_level != (5 if host else 7) or not remote.avatar._shotgun:
			fail("remote skin does not match owner's choice")
			return
	checkpoint("distinct player finishes visible in Custom")
	checkpoint("live camera lock, unlimited reserve and custom round clock")
	if host:
		var id := int(net.player_id)
		net._socket.close()
		while net.online:
			await process_frame
		while not net.online:
			await process_frame
		if net.player_id != id or game.player.weapons.current().id != order or net.active_rules().to_room_dict() != expected:
			fail("reconnection lost seat, mods or loadout")
			return
		if mm._remote.values()[0].avatar._evo_level != 5:
			fail("reconnection lost remote finish")
			return
		checkpoint("reconnected to the same seat")
	else:
		await create_timer(2.5).timeout
	Input.action_press("move_forward")
	await create_timer(0.52).timeout
	Input.action_release("move_forward")
	Input.action_press("fire")
	await create_timer(0.14).timeout
	Input.action_release("fire")
	while not shot_seen or not remote_moved:
		await process_frame
	checkpoint("movement and shot effects replicated")
	await capture("live")
	if host:
		Input.action_press("grenade")
	while mm.phase != RoundSimulation.Phase.ROUND_END:
		await process_frame
	Input.action_release("grenade")
	if not blast_seen or mm.score[0] != 1:
		fail("blast and winner must agree")
		return
	checkpoint("grenade, elimination and round score confirmed")
	while mm.phase != RoundSimulation.Phase.BUY:
		await process_frame
	if game.player.dead or game.player.health != 200 or mm.round_no != 2:
		fail("round reset")
		return
	if mm.rules.to_room_dict() != expected or mm.field_gear.grenades != 2 or game.player.weapons.reserve() != -1 \
			or not game.player.third_person or mm.time_left <= 15:
		fail("round reset lost active mods")
		return
	checkpoint("next round restored 200 HP and kept the room mods")
	await create_timer(0.3).timeout
	game._lobby()
	await scene_changed
	if net.active_rules().map_id != 0 or net.active_rules().rounds_to_win != 4:
		fail("room mods changed offline practice")
		return
	checkpoint("left room for lobby with offline settings intact")
	current_scene.queue_free()
	for voice in root.get_node("SFX").get_children():
		if voice is AudioStreamPlayer or voice is AudioStreamPlayer3D:
			voice.stop()
	await create_timer(0.18).timeout
	quit()
