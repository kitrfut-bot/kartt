extends Node

var failures := 0
var game
var capture := false

func frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func check(ok: bool, label: String) -> void:
	if ok:
		print("ok ", label)
	else:
		printerr("FAIL ", label)
		failures += 1

func shot(label: String) -> void:
	if capture:
		await RenderingServer.frame_post_draw
		var path := "/tmp/verify/%s.png" % label
		check(get_viewport().get_texture().get_image().save_png(path) == OK, "Captured " + label)

func button(key: StringName, held: bool, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 1
	event.position = get_viewport().get_screen_transform() * game.touch._layout(game.touch._ui.size)[key][0]
	event.pressed = held
	event.canceled = canceled
	Input.parse_input_event(event)
	await frames(3)

func drag(key: StringName, offset: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	var transform := get_viewport().get_screen_transform()
	event.index = 1
	event.position = transform * (game.touch._layout(game.touch._ui.size)[key][0] + offset)
	event.relative = transform.basis_xform(offset)
	Input.parse_input_event(event)
	await frames(3)

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	capture = args.has("--capture") and DisplayServer.get_name() != "headless"
	if capture:
		DirAccess.make_dir_recursive_absolute("/tmp/verify")
		Settings.quality = 0
		Settings.apply_graphics()
	Settings.practice.unlimited_ammo = true
	game = preload("res://scenes/main.tscn").instantiate()
	add_child(game)
	var mm: MatchManager = game.match_mgr
	await frames(3)
	check(mm.try_buy(&"m590"), "equip from shop")
	mm.ready_up()
	await frames(5)
	check(game.player.third_person, "match starts in third person")
	game.touch.set_enabled(true)
	await button(&"view_toggle", true)
	await button(&"view_toggle", false)
	check(not game.player.third_person, "touch enters first person")
	await shot("practice_fpp")
	await button(&"view_toggle", true)
	await button(&"view_toggle", false)
	check(game.player.third_person, "touch toggles shoulder view")
	var shoulder: float = game.player.shoulder_side
	await button(&"free_look", true)
	await button(&"free_look", false)
	check(game.player.shoulder_side == -shoulder, "eye tap swaps shoulders")
	await frames(3)
	await shot("practice_tpp")
	var view: Vector3 = game.player.camera_rig.global_basis.z
	var body: Vector3 = game.player.global_basis.z
	await button(&"free_look", true)
	await drag(&"free_look", Vector2.LEFT * 95)
	check(Input.is_action_pressed("free_look") and view.angle_to(game.player.camera_rig.global_basis.z) > 0.25
			and body.is_equal_approx(game.player.global_basis.z), "eye drag orbits without turning the player")
	await button(&"free_look", false)
	await frames(21)
	check(not Input.is_action_pressed("free_look") and view.angle_to(game.player.camera_rig.global_basis.z) < 0.02
			and game.player.shoulder_side == -shoulder, "releasing an eye drag returns the view without swapping")
	await button(&"free_look", true)
	await button(&"free_look", false, true)
	check(not Input.is_action_pressed("free_look") and game.player.shoulder_side == -shoulder,
			"canceling an eye press cannot swap shoulders")
	for key in [&"lean_left", &"lean_right"]:
		await button(key, true)
		var side := -1 if key == &"lean_left" else 1
		check(game.player.lean_amount * side > 0.0, "%s leans while held" % key)
		await button(key, false)
		await frames(3)
		check(is_zero_approx(game.player.lean_amount), "%s releases" % key)
	for expected in [Player.Stance.PRONE, Player.Stance.STAND, Player.Stance.CROUCH, Player.Stance.STAND]:
		await button(&"prone", true)
		if expected == Player.Stance.CROUCH or game.player.stance == Player.Stance.CROUCH:
			await drag(&"prone", Vector2.UP * 60)
		await button(&"prone", false)
		check(game.player.stance == expected, "touch toggles stance: %s" % Player.Stance.keys()[expected])
	await button(&"grenade", true)
	check(mm.field_gear._view._preview.visible, "touch previews arc")
	await shot("practice_arc")
	await button(&"grenade", false)
	check(mm.field_gear.grenades == 0, "touch releases throwable")
	await button(&"view_toggle", true)
	await button(&"view_toggle", false)
	check(not game.player.third_person, "return to first person")
	game.queue_free()
	for voice in SFX.get_children():
		if voice is AudioStreamPlayer or voice is AudioStreamPlayer3D:
			voice.stop()
	await get_tree().create_timer(0.18).timeout
	get_tree().quit(int(failures > 0))
