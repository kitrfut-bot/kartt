extends RefCounted
## Defaults are edge offsets in 720p units. Store edited centres as screen fractions and sizes as scale factors.

const PATH := "user://touch_layout.cfg"
const MIN_SCALE := 0.70
const MAX_SCALE := 1.50
const STICK_HOME := Vector2(180, 504)
# Announcements are editable but must never consume a gameplay tap.
const QUATRA := &"quatra"
const QUATRA_SIZE := Vector2(400, 164)
const QUATRA_DEFAULT := Vector3(0.5, 0.27, 1.0)
const DEFAULTS := {
	&"fire": Vector3(-150, -160, 72),
	&"jump": Vector3(-120, -330, 42),
	&"aim": Vector3(-300, -120, 46),
	&"reload": Vector3(-290, -260, 38),
	&"swap": Vector3(-420, -190, 36),
	&"grenade": Vector3(-425, -307, 36),
	&"revive": Vector3(-208, -420, 36),
	&"run": Vector3(180, 340, 42),
	&"medkit": Vector3(348, 548, 40),
	&"view_toggle": Vector3(173, 62, 32),
	&"free_look": Vector3(-92, -478, 36),
	&"lean_left": Vector3(-400, -411, 36),
	&"lean_right": Vector3(-311, -411, 36),
	&"prone": Vector3(-408, -80, 46),
	&"pause": Vector3(81, 62, 36),
}

static var _current := {}
static var _loaded := false

static func current() -> Dictionary:
	if not _loaded:
		if not OS.get_cmdline_user_args().has("--test-defaults"):
			_current = read_file(PATH)
		_loaded = true
	return _current

static func read_file(path: String) -> Dictionary:
	var cfg := ConfigFile.new()
	var result := {}
	if cfg.load(path) == OK:
		for key: StringName in DEFAULTS.keys() + [QUATRA]:
			var saved := key
			if key == &"free_look" and not cfg.has_section_key("buttons", key):
				saved = &"shoulder"
			var value = cfg.get_value("buttons", saved, false)
			if value is Vector3 and value.is_finite():
				result[key] = value.clamp(Vector3(0, 0, MIN_SCALE), Vector3(1, 1, MAX_SCALE))
	return result

static func write_file(path: String, edits: Dictionary) -> Error:
	var cfg := ConfigFile.new()
	for key in edits:
		cfg.set_value("buttons", key, edits[key])
	var temp := ProjectSettings.globalize_path(path + ".tmp")
	var err := cfg.save(temp)
	if err == OK:
		err = DirAccess.rename_absolute(temp, ProjectSettings.globalize_path(path))
	if err != OK and FileAccess.file_exists(temp):
		DirAccess.remove_absolute(temp)
	return err

static func apply(edits: Dictionary) -> Error:
	if not OS.get_cmdline_user_args().has("--test-defaults"):
		var err := write_file(PATH, edits)
		if err != OK:
			return err
	_current = edits.duplicate()
	_loaded = true
	return OK

static func clamp_centre(centre: Vector2, size: Vector2, radius: float) -> Vector2:
	var margin := Vector2.ONE * (radius + 6.0 * size.y / 720.0)
	return centre.clamp(margin, size - margin)

static func quatra_rect(size: Vector2, edits: Dictionary) -> Rect2:
	var edit: Vector3 = edits.get(QUATRA, QUATRA_DEFAULT)
	return quatra_bounds(size, size * Vector2(edit.x, edit.y), edit.z)

static func quatra_bounds(size: Vector2, centre: Vector2, factor: float) -> Rect2:
	var extent := QUATRA_SIZE * factor * minf(size.y / 720.0, size.x / 1280.0)
	var margin := extent * 0.5 + Vector2.ONE * 6.0
	return Rect2(centre.clamp(margin, size - margin) - extent * 0.5, extent)

static func buttons(size: Vector2, edits: Dictionary) -> Dictionary:
	var u := size.y / 720.0
	var result := {}
	for key: StringName in DEFAULTS:
		var base: Vector3 = DEFAULTS[key]
		var centre := Vector2(base.x, base.y) * u
		if base.x < 0:
			centre += size
		var radius := base.z * u
		if edits.has(key):
			var edit: Vector3 = edits[key]
			centre = Vector2(edit.x, edit.y) * size
			radius *= edit.z
		result[key] = [clamp_centre(centre, size, radius), radius]
	return result

static func button_at(pos: Vector2, layout: Dictionary) -> StringName:
	var best := &""
	var best_d := INF
	for key: StringName in layout:
		var d := pos.distance_to(layout[key][0])
		if d <= layout[key][1] * 1.15 and d < best_d:
			best = key
			best_d = d
	return best
