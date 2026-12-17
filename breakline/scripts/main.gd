extends Node

const UI := preload("res://scripts/ui/ui.gd")

var _screen: Node
var _playing := false
var _toast: Label
var _timer: Timer

func _ready() -> void:
	if Net.dedicated:
		Net.start()
		return
	Net.room_changed.connect(_route)
	Net.notice.connect(_notify)
	_route()
	var layer := CanvasLayer.new()
	layer.layer = 90
	add_child(layer)
	_toast = UI.label(layer, "", 20, UI.INK)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.position.y = 100
	var style := UI.style(UI.LIME, 3)
	style.content_margin_left = 25
	style.content_margin_right = 25
	style.content_margin_top = 13
	style.content_margin_bottom = 13
	_toast.add_theme_stylebox_override("normal", style)
	_toast.hide()
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.timeout.connect(_toast.hide)
	add_child(_timer)
	Net.start()

func _notify(message: String) -> void:
	if _toast:
		_toast.text = message
		_toast.show()
		_timer.start(3.2)

func _route() -> void:
	var playing: bool = Net.room.get("playing", false)
	if _screen and _playing == playing:
		return
	if _screen:
		remove_child(_screen)
		_screen.queue_free()
	_playing = playing
	var path := "res://scenes/gameplay/game.tscn" if playing else "res://scenes/lobby/lobby.tscn"
	_screen = load(path).instantiate()
	add_child(_screen)
	var audio := get_node_or_null("/root/Sound")
	if audio:
		audio.lobby(not playing)
