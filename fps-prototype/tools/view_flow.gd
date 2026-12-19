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

func button(key: StringName, held: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 1
	event.position = get_viewport().get_screen_transform() * game.touch._layout(game.touch._ui.size)[key][0]
	event.pressed = held
	Input.parse_input_event(event)
	await frames(3)

func drag_button(key: StringName, offset: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = 1
	var size: Vector2 = game.touch._ui.size
	var origin: Vector2 = game.touch._layout(size)[key][0]
	var screen := get_viewport().get_screen_transform()
	event.position = screen * (origin + offset * size.y / 720.0)
	event.relative = event.position - screen * origin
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
	await button(&"shoulder", true)
	await button(&"shoulder", false)
	check(game.player.shoulder_side == -shoulder, "touch shoulder swap")
	await frames(12)
	check(game.player.camera_rig.position.x < game.player.position.x - 0.5, "camera reaches the left shoulder")
	await shot("practice_tpp")
	var yaw: float = game.player.rotation.y
	await button(&"view_toggle", true)
	await drag_button(&"view_toggle", Vector2(130, 0))
	check(game.player.camera_rig.rotation.y < yaw - 0.3 and is_equal_approx(game.player.rotation.y, yaw),
			"camera drag looks around without turning")
	await button(&"view_toggle", false)
	check(game.player.third_person and not game.player.free_looking(), "camera drag does not toggle the view")
	await button(&"shoulder", true)
	await drag_button(&"shoulder", Vector2(65, 0))
	check(game.player.lean > 0.0, "shoulder drag leans")
	await button(&"shoulder", false)
	var swipes := {65: Player.Stance.CROUCH, 140: Player.Stance.PRONE, -40: Player.Stance.STAND}
	for travel in swipes:
		await button(&"shoulder", true)
		await drag_button(&"shoulder", Vector2(0, travel))
		await button(&"shoulder", false)
		check(game.player.stance == swipes[travel], "shoulder swipe sets stance %s" % swipes[travel])
	check(game.player.shoulder_side == -shoulder and is_zero_approx(game.player.lean), "drag does not swap shoulder")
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
