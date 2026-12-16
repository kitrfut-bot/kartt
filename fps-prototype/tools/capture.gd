## Saves screenshots of key moments (needs a renderer, e.g. xvfb + Mesa):
##   xvfb-run -a godot --path . --fixed-fps 60 res://tools/capture.tscn -- /tmp/shots [--victory-only]
extends Node

var out_dir := "/tmp/shots"
var main: Node
var player: Player

func shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [out_dir, shot_name])
	print("saved ", shot_name, "  ", img.get_size())

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func press_event(action: StringName, down: bool) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = down
	Input.parse_input_event(e)

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	if args.has("--low"):
		Settings.quality = 0
		Settings.apply_graphics()
	_run()

func _run() -> void:
	await get_tree().process_frame
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(main)
	await frames(4 if OS.get_cmdline_user_args().has("--victory-only") else 30)
	player = main.player
	var mm: MatchManager = main.match_mgr

	if OS.get_cmdline_user_args().has("--victory-only"):      # quick path to the end screen
		mm.ready_up()
		await frames(5)
		mm.sim.score = [3, 0]
		for b in main.bots_root.get_children():
			var bot := b as Bot
			if bot != null and bot.team == Bot.TEAM_RED and bot.is_alive():
				bot.take_damage(1000.0, bot.global_position, true, player)
		await frames(5)
		mm.sim.ticks_left = 2
		await frames(6)
		await shot("06_victory")
		await _finish()
		return

	await shot("01_buy_menu")
	mm.try_buy(&"rifle")
	await frames(10)
	await shot("02_after_buying_rifle")

	mm.ready_up()
	await frames(60 * 4)
	# face the middle so the squads are in view
	await shot("03_live_round")

	mm.close_buy_menu()
	player.weapons.set_loadout(Catalog.weapon(&"sniper"))
	press_event(&"aim", true)
	await frames(40)
	await shot("04_sniper_scope")
	press_event(&"aim", false)
	await frames(20)

	# win rounds quickly to reach the victory screen
	mm.sim.score = [3, 0]
	for b in main.bots_root.get_children():
		var bot := b as Bot
		if bot != null and bot.team == Bot.TEAM_RED and bot.is_alive():
			bot.take_damage(1000.0, bot.global_position, true, player)
	await frames(60)
	await shot("05_round_won_banner")
	await frames(60 * 5)
	await shot("06_victory")
	await _finish()

func _finish() -> void:
	# Let the mixer release playing streams before the fixed-frame capture exits.
	for voice in SFX.get_children():
		if voice is AudioStreamPlayer or voice is AudioStreamPlayer3D:
			voice.stop()
	await get_tree().create_timer(0.15, true).timeout
	get_tree().quit(0)
