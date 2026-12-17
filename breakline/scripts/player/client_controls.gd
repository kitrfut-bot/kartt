extends RefCounted

signal action(key: String)
signal look(delta: Vector2)

const KEYS := {
	KEY_W:"forward", KEY_S:"back", KEY_A:"left", KEY_D:"right", KEY_SHIFT:"sprint",
	KEY_C:"crouch", KEY_SPACE:"jump", KEY_R:"reload", KEY_Q:"wall", KEY_G:"grenade",
	KEY_V:"view", KEY_E:"revive", KEY_F:"scope", KEY_X:"switch", KEY_B:"buy",
	KEY_ESCAPE:"menu", KEY_1:"slot0", KEY_2:"slot1", KEY_3:"slot2",
	KEY_4:"slot3", KEY_5:"slot4", KEY_6:"slot5",
}
const ONE_SHOT := ["jump", "reload", "wall", "grenade"]
const STICK_RADIUS := 78.0
var fingers := {}
var stick := Vector2.ZERO
var origin := Vector2.ZERO
var toggles := {}
var _pressed := {}
var _queued := {}

func clear() -> void:
	fingers.clear()
	_pressed.clear()
	_queued.clear()
	toggles.clear()
	stick = Vector2.ZERO

func held(key: String) -> bool:
	return _pressed.has(key) or fingers.values().has(key) or toggles.has(key)

func aiming() -> bool:
	return held("ads") or held("scope")

func frame(yaw: float, pitch: float) -> Dictionary:
	var move := Vector2(int(held("right")) - int(held("left")), int(held("forward")) - int(held("back")))
	var magnitude := clampf((stick.length() - 0.12) / 0.88, 0, 1)
	move += Vector2(stick.x, -stick.y).normalized() * magnitude
	var data := {
		"move":move.limit_length(), "yaw":yaw, "pitch":pitch, "ads":aiming(),
		"fire":held("fire") or _queued.has("fire"), "revive":held("revive"),
		"sprint":held("sprint"), "crouch":held("crouch"),
	}
	for key in ONE_SHOT:
		data[key] = _queued.has(key)
	_queued.clear()
	return data

func _press(key: String, toggle: bool) -> void:
	if key in ONE_SHOT or key == "fire":
		_queued[key] = true
	elif key in ["crouch", "scope"] or (toggle and key in ["ads", "sprint"]):
		if toggles.has(key):
			toggles.erase(key)
		else:
			toggles[key] = true
			if key in ["ads", "scope"]:
				toggles.erase("ads" if key == "scope" else "scope")
			if key in ["sprint","crouch"]:
				toggles.erase("sprint" if key == "crouch" else "crouch")
	elif key not in ["left","right","forward","back","look","move","ads","sprint","revive",""]:
		action.emit(key)

func press(index: int, key: String, point: Vector2) -> void:
	if key == "move":
		if "move" in fingers.values():
			return
		origin = point
	# A toggle is not a held action, even if a finger is still on it.
	fingers[index] = "look" if key in ["ads","sprint","crouch","scope"] else key
	_press(key, true)

func drag(index: int, point: Vector2, delta: Vector2) -> void:
	match fingers.get(index, ""):
		"move":
			stick = ((point - origin) / STICK_RADIUS).limit_length()
		"look", "fire":
			look.emit(delta)

func release(index: int) -> void:
	if fingers.get(index) == "move":
		stick = Vector2.ZERO
	fingers.erase(index)

func keyboard(event: InputEventKey, blocked: bool) -> void:
	if event.echo:
		return
	var key: String = KEYS.get(event.physical_keycode if event.physical_keycode else event.keycode, "")
	if key.is_empty() or (blocked and key not in ["menu", "buy"]):
		return
	if event.pressed:
		if key in ["left", "right", "forward", "back", "revive", "sprint"]:
			_pressed[key] = true
		_press(key, false)
	else:
		_pressed.erase(key)

func mouse(button: MouseButton, pressed: bool) -> void:
	match button:
		MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT:
			var key := "fire" if button == MOUSE_BUTTON_LEFT else "ads"
			if pressed:
				_pressed[key] = true
				_press(key, false)
			else:
				_pressed.erase(key)
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			if pressed:
				action.emit("switch")
