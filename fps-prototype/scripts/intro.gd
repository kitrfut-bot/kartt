extends Control
## Only the startup scene shows credits. Returning from a match goes straight to the lobby.

const UI := preload("res://scripts/game_ui.gd")
const BACKDROP := preload("res://art/frost/polar_night.webp")
const GOLD := Color("ffb82e")
const PAPER := Color("f1f7fd")
const CENTER := HORIZONTAL_ALIGNMENT_CENTER
const SUPPORTERS := ["APPLE", "ANKAN", "AMAN", "RAIHAN", "TANBIR", "FAHIM", "IMTIAZ", "IMRAN", "ANNU", "BISHAL"]

var _developer := Control.new()
var _thanks := UI.panel(Color("091929f5"), Color("426078"), 6)
var _sequence: Tween
var _time := 0.0
var _leaving := false

func _ready() -> void:
	if Net.server_mode:
		set_process(false)
		return
	SFX.set_menu(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	UI.place(self, _developer, -380, -190, 760, 380, 0.5, 0.5)
	_developer.pivot_offset = _developer.size * 0.5
	_developer.draw.connect(_draw_mark)
	UI.place(_developer, UI.label("DEV BY", 35, UI.BOLD, GOLD, CENTER), 0, 155, 760, 55)
	UI.place(_developer, UI.label("MIZAN", 161, UI.DISPLAY, PAPER, CENTER), 0, 191, 760, 172)
	UI.place(_developer, UI.label("Tap to continue", 20, UI.BODY, Color("a7bdcf"), CENTER), 0, 464, 760, 42)
	_build_thanks()
	_developer.modulate.a = 0.0
	_developer.scale = Vector2.ONE * 0.9
	_sequence = create_tween()
	_sequence.tween_property(_developer, "modulate:a", 1.0, 0.35)
	_sequence.parallel().tween_property(_developer, "scale", Vector2.ONE, 1.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_sequence.tween_interval(1.25)
	_sequence.tween_property(_developer, "modulate:a", 0.0, 0.25)
	_sequence.tween_callback(_show_thanks)

func _build_thanks() -> void:
	UI.place(self, _thanks, -386, -237, 772, 474, 0.5, 0.5)
	_thanks.hide()
	_thanks.pivot_offset = _thanks.size * 0.5
	UI.place(_thanks, UI.panel(GOLD), 302, 0, 168, 4)
	UI.place(_thanks, UI.label("SPECIAL THANKS", 60, UI.DISPLAY, GOLD, CENTER), 0, 25, 772, 80)
	UI.place(_thanks, UI.label("To my supporters who keep playing my games", 26, UI.BODY, PAPER, CENTER), 0, 105, 772, 42)
	for y in [171, 355]:
		UI.place(_thanks, UI.panel(Color("395068")), 66, y, 640, 1)
	for i in SUPPORTERS.size():
		var label := UI.label(SUPPORTERS[i], 28, UI.BOLD, PAPER, CENTER)
		UI.place(_thanks, label, 46 + i % 5 * 136, 208 + (i / 5) * 60, 136, 50)
	var next := UI.button("CONTINUE", _finish, true, 26, "play")
	UI.place(_thanks, next, 254, 382, 264, 64)

func _show_thanks() -> void:
	_developer.hide()
	_thanks.show()
	_thanks.modulate.a = 0.0
	_thanks.scale = Vector2.ONE * 0.93
	_sequence = create_tween()
	_sequence.tween_property(_thanks, "modulate:a", 1.0, 0.22)
	_sequence.parallel().tween_property(_thanks, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_sequence.tween_interval(5.5)
	_sequence.tween_callback(_finish)

func _finish() -> void:
	if _leaving:
		return
	_leaving = true
	get_tree().change_scene_to_file("res://scenes/lobby.tscn")

func _advance() -> void:
	if _thanks.visible:
		_finish()
	else:
		_sequence.kill()
		_show_thanks()

func _input(event: InputEvent) -> void:
	var tap: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	if (tap and _developer.visible) or event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_advance()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree() and not Net.server_mode:
		_advance()

func _process(delta: float) -> void:
	_time += delta
	queue_redraw()

func _draw() -> void:
	var scale_factor := maxf(size.x / BACKDROP.get_width(), size.y / BACKDROP.get_height())
	var extent := BACKDROP.get_size() * scale_factor
	draw_texture_rect(BACKDROP, Rect2((size - extent) * 0.5, extent), false)
	draw_rect(Rect2(Vector2.ZERO, size), Color("03091395"))
	for i in 52:
		var t := fposmod(_time * (0.045 + i % 6 * 0.012) + i * 0.618, 1.0)
		var pos := Vector2(size.x * fposmod(i * 0.381, 1.0) + 48 * t, size.y * (1.0 - t))
		draw_line(pos, pos + Vector2(1, -3) * (1 + i % 3), Color(GOLD, 0.65 * sin(PI * t)), 1.6, true)

func _draw_mark() -> void:
	var left := PackedVector2Array([Vector2(291, 130), Vector2(321, 28), Vector2(352, 28),
		Vector2(380, 83), Vector2(380, 133), Vector2(344, 72), Vector2(325, 130)])
	_developer.draw_colored_polygon(left, GOLD)
	for i in left.size():
		left[i].x = 760 - left[i].x
	_developer.draw_colored_polygon(left, Color("ffdb83"))
	for side in [-1, 1]:
		_developer.draw_line(Vector2(380 + side * 70, 184), Vector2(380 + side * 186, 184), GOLD, 2)
