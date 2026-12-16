## Checks the [input] map in project.godot (from the input-systems skill):
##   godot --headless --path . --script res://tools/audit_bindings.gd
## Fails on: an action with no keyboard/mouse binding, no gamepad binding, or two actions that
## share an exact event. Allow-lists below are deliberate, not oversights.
extends SceneTree

const KEYBOARD_OPTIONAL := [&"look_left", &"look_right", &"look_up", &"look_down"]   # mouse-look is not an action
const PAD_OPTIONAL := [&"weapon_1", &"weapon_2", &"debug_toggle", &"touch_toggle"]                     # pad uses next/prev instead

func _initialize() -> void:
	var problems := PackedStringArray()
	var actions := InputMap.get_actions().filter(func(a: StringName) -> bool: return not String(a).begins_with("ui_"))
	for i in actions.size():
		var action: StringName = actions[i]
		var events := InputMap.action_get_events(action)
		if action not in KEYBOARD_OPTIONAL and not events.any(func(e: InputEvent) -> bool: return e is InputEventKey or e is InputEventMouseButton):
			problems.append("%s: no keyboard or mouse binding" % action)
		if action not in PAD_OPTIONAL and not events.any(func(e: InputEvent) -> bool: return e is InputEventJoypadButton or e is InputEventJoypadMotion):
			problems.append("%s: no gamepad binding" % action)
		for e in events:
			if e.device != -1:
				problems.append("%s: %s is tied to device %d (use -1 = all devices)" % [action, e.as_text(), e.device])
		for other in actions.slice(i + 1):
			for e in events:
				for o in InputMap.action_get_events(other):
					if e.is_match(o, true):
						problems.append("%s and %s share %s" % [action, other, e.as_text()])
	for p in problems:
		printerr("BINDING: ", p)
	print("Checked %d actions, %d problems" % [actions.size(), problems.size()])
	quit(1 if problems.size() > 0 else 0)
