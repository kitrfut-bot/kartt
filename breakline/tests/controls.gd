extends SceneTree

const Controls := preload("res://scripts/player/client_controls.gd")
var _look := Vector2.ZERO
var _actions: Array = []
var _failed := false

func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		_failed = true

func _initialize() -> void:
	var controls := Controls.new()
	controls.look.connect(func(delta): _look += delta)
	controls.action.connect(func(key): _actions.append(key))
	controls.press(2, "move", Vector2(120, 650))
	controls.drag(2, Vector2(120, 550), Vector2(0, -100))
	controls.press(7, "ads", Vector2.ZERO)
	controls.release(7)
	controls.press(5, "look", Vector2.ZERO)
	controls.press(8, "fire", Vector2.ZERO)
	controls.drag(5, Vector2.ZERO, Vector2(12, -3))
	controls.drag(8, Vector2.ZERO, Vector2(2, -5))
	controls.press(4, "jump", Vector2.ZERO)
	controls.release(4)
	var frame := controls.frame(0.5, -0.2)
	_check(frame.move == Vector2.DOWN and frame.fire and frame.ads, "Lost a simultaneous touch")
	_check(_look == Vector2(14, -8), "Looking while firing")
	_check(frame.jump and not controls.frame(0, 0).jump, "Jump must latch once")
	controls.release(5)
	controls.release(8)
	frame = controls.frame(0, 0)
	_check(not frame.fire and frame.ads and frame.move == Vector2.DOWN, "Unrelated release cleared input")
	controls.press(1, "scope", Vector2.ZERO)
	_check(controls.held("scope") and not controls.held("ads"), "Scope replaces ADS")
	controls.press(6, "switch", Vector2.ZERO)
	_check(_actions == ["switch"], "Switch must fire once")
	controls.clear()
	frame = controls.frame(0, 0)
	_check(frame.move == Vector2.ZERO and not frame.ads and not frame.fire, "Stuck input after focus loss")
	print("Multitouch controls: ", "FAIL" if _failed else "PASS")
	quit(1 if _failed else 0)
