extends Control

const UI := preload("res://scripts/game_ui.gd")
const Art := preload("res://scripts/viewmodel_art.gd")
const Evo := preload("res://scripts/frost_evo.gd")
const Effects := preload("res://scripts/frost_effects.gd")
const BACKDROP := preload("res://art/frost/polar_night.webp")
const SILHOUETTES := preload("res://art/frost/silhouettes.png")
const ICE := Color("97edff")
const PAPER := Color("edfaff")
const MUTED := Color("a4bed6")
const CENTER := HORIZONTAL_ALIGNMENT_CENTER

var _page := Control.new()
var _stage := SubViewport.new()
var _orbit := Node3D.new()
var _camera := Camera3D.new()
var _model: MeshInstance3D
var _effects := Effects.new()
var _gun_name := UI.label("", 49, UI.DISPLAY, PAPER)
var _tier := UI.label("", 23, UI.BOLD, ICE, HORIZONTAL_ALIGNMENT_RIGHT)
var _status := UI.label("", 20, UI.BOLD, ICE, HORIZONTAL_ALIGNMENT_RIGHT)
var _ability := UI.label("", 30, UI.DISPLAY, PAPER)
var _detail := UI.label("", 21, UI.BODY, MUTED)
var _equip: Button
var _lobby: Button
var _guns: Array[Button] = []
var _levels: Array[Button] = []
var _id := &"rifle"
var _level := 7
var _time := 0.0
var _yaw := 0.0
var _drag := false
var _spin: Tween
var _accent := ICE

func _ready() -> void:
	name = "Weapons"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var background := TextureRect.new()
	background.texture = BACKDROP
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(background)
	background.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	UI.place(self, _page, -600, -328, 1200, 656, 0.5, 0.5)
	_page.draw.connect(_snow)
	UI.place(_page, UI.button("", queue_free, false, 29, "back"), 0, 0, 62, 60)
	UI.place(_page, UI.label("WEAPONS", 48, UI.DISPLAY, PAPER), 84, -3, 235, 66)
	UI.place(_page, UI.label("EVO COLLECTION", 23, UI.BOLD, ICE, HORIZONTAL_ALIGNMENT_RIGHT), 710, 0, 490, 60)
	UI.place(_page, UI.panel(Color("86c4e452")), 0, 77, 1200, 1)
	for id in Evo.SKINS:
		_add_gun(id)
	UI.place(_page, _gun_name, 298, 90, 610, 63)
	UI.place(_page, _tier, 966, 91, 231, 53)
	UI.place(_page, _status, 895, 132, 302, 36)
	_build_stage()
	_lobby = UI.button("", _toggle_lobby)
	_lobby.accessibility_name = "Show in Lobby"
	_lobby.toggle_mode = true
	_lobby.draw.connect(_draw_lobby_check)
	UI.place(_lobby, UI.label("SHOW IN LOBBY", 22), 61, 0, 166, 54)
	_lobby.name = "ShowInLobby"
	UI.place(_page, _lobby, 966, 341, 231, 54)
	UI.place(_page, UI.label("EVOLUTION", 23, UI.BOLD, PAPER), 298, 402, 170, 38)
	UI.place(_page, UI.label("Each level includes earlier effects", 20, UI.BODY, MUTED, HORIZONTAL_ALIGNMENT_RIGHT), 640, 402, 557, 38)
	for i in Evo.EFFECTS.size():
		var tier := UI.button("", _select_level.bind(i + 1))
		tier.name = "Level%d" % (i + 1)
		tier.draw.connect(_draw_level.bind(tier, i))
		_levels.append(tier)
		UI.place(_page, tier, 298 + i * 130, 451, 120, 91)
	UI.place(_page, UI.panel(Color("79b8d34f")), 298, 561, 900, 1)
	UI.place(_page, _ability, 298, 574, 452, 40)
	UI.place(_page, _detail, 298, 613, 455, 36)
	var preview := UI.button("PREVIEW", _preview, false, 23, "play")
	UI.place(_page, preview, 759, 576, 185, 72)
	_equip = UI.button("EQUIP", _equip_skin, true, 29, "check")
	UI.place(_page, _equip, 962, 576, 236, 72)
	if Settings.lobby_gun != &"":
		_id = Settings.lobby_gun
	_select_gun(_id)
	_guns[Evo.SKINS.keys().find(_id)].grab_focus()

func _add_gun(id: StringName) -> void:
	var i := _guns.size()
	var b := UI.button("", _select_gun.bind(id))
	b.name = id
	_guns.append(b)
	UI.place(_page, b, 0, 98 + i * 80, 264, 71)
	var thumb := TextureRect.new()
	var tile := AtlasTexture.new()
	tile.atlas = SILHOUETTES
	tile.region = Rect2(0, i * 104, 256, 104)
	thumb.texture = tile
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb.modulate = Evo.accent(id)
	UI.place(b, thumb, 14, 10, 108, 51)
	UI.place(b, UI.label(Catalog.weapon(id).display_name.to_upper(), 25, UI.BOLD, PAPER), 137, 0, 96, 71)
	var mark := UI.symbol("check", ICE)
	mark.name = "Equipped"
	UI.place(b, mark, 233, 23, 22, 24)

func _build_stage() -> void:
	_stage.own_world_3d = true
	_stage.transparent_bg = true
	_stage.size = Vector2i(1350, 462)
	_stage.msaa_3d = Viewport.MSAA_2X if Settings.quality > 0 else Viewport.MSAA_DISABLED
	add_child(_stage)
	_stage.add_child(_orbit)
	_stage.add_child(_camera)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.far = 8.0
	_camera.look_at_from_position(Vector3(-2, 0.24, -0.53), Vector3.ZERO)
	var image := TextureRect.new()
	image.texture = _stage.get_texture()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.mouse_default_cursor_shape = CURSOR_DRAG
	image.gui_input.connect(_rotate_preview)
	UI.place(_page, image, 298, 119, 900, 308)
	var overlay := Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.clip_contents = true
	UI.place(_page, overlay, 298, 82, 900, 364)
	overlay.add_child(_effects)

func _rotate_preview(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_drag = event.pressed
		if _drag and _spin:
			_spin.kill()
	elif event is InputEventMouseMotion and _drag:
		_yaw += event.relative.x * 0.009

func _select_gun(id: StringName) -> void:
	_id = id
	_accent = Evo.accent(id)
	_yaw = 0.0
	_gun_name.text = Catalog.weapon(id).display_name.to_upper()
	var saved := Settings.lobby_level if Settings.lobby_gun == id else Settings.evo_level(id)
	_select_level(saved if saved > 0 else Evo.EFFECTS.size(), false)

func _select_level(level: int, replay := true) -> void:
	_level = level
	_effects.clear()
	if _spin and _spin.is_running():
		_spin.kill()
		_yaw = 0.0
	if _model:
		_model.hide()
		_model.queue_free()
	_model = Art.preview(_id)
	Evo.apply(_model, _id, _level)
	_orbit.add_child(_model)
	var bounds := _model.get_aabb()
	_camera.size = maxf(0.435, 1.43 * bounds.size.y / bounds.size.z)
	_refresh()
	if replay:
		_preview()

func _refresh() -> void:
	var saved := Settings.evo_level(_id)
	for b in _guns:
		b.get_node("Equipped").visible = Settings.evo_level(b.name) > 0
		_style(b, b.name == _id)
	for i in _levels.size():
		_style(_levels[i], i + 1 == _level)
	_tier.text = "EVO   /   LV. %02d" % _level
	_tier.add_theme_color_override("font_color", _accent)
	_status.text = "EQUIPPED   •   LV. %d" % saved if saved else ""
	_ability.text = Evo.TITLES[_level - 1].to_upper()
	_detail.text = Evo.DETAILS[_level - 1]
	if _level >= 5:
		_detail.text = "%s   /   %s" % [Evo.signature(_id), _detail.text]
	var shown := Settings.lobby_gun == _id and Settings.lobby_level == _level
	_lobby.set_pressed_no_signal(shown)
	_style(_lobby, shown)
	_equip.text = "REMOVE" if saved == _level else "EQUIP"
	_equip.icon = null if saved == _level else UI.icon("check")
	_equip.alignment = HORIZONTAL_ALIGNMENT_CENTER if saved == _level else HORIZONTAL_ALIGNMENT_LEFT
	UI.decorate(_equip, saved != _level)

func _style(button: Button, active: bool) -> void:
	var tint := Color(0.025, 0.09, 0.17, 0.84)
	var box := UI.box(tint.lerp(_accent, 0.2) if active else tint, _accent if active else Color("354d67"), 3)
	if active:
		box.border_width_left = 4
	button.add_theme_stylebox_override("normal", box)
	button.add_theme_stylebox_override("hover", UI.box(tint.lerp(_accent, 0.17), _accent))
	button.add_theme_stylebox_override("focus", UI.box(Color.TRANSPARENT, Color("d4f7ff66")))
	button.queue_redraw()

func _draw_lobby_check() -> void:
	var box := Rect2(22, 15, 24, 24)
	_lobby.draw_rect(box, _accent, _lobby.button_pressed, -1 if _lobby.button_pressed else 2)
	if _lobby.button_pressed:
		_lobby.draw_texture_rect(UI.icon("check"), box.grow(-2), false, Color("101a28"))

func _toggle_lobby() -> void:
	var shown := Settings.lobby_gun == _id and Settings.lobby_level == _level
	Settings.show_in_lobby(&"" if shown else _id, _level)
	_refresh()

func _equip_skin() -> void:
	var remove := Settings.evo_level(_id) == _level
	Settings.equip_evo(_id, 0 if remove else _level)
	_refresh()
	_effects.clear()
	if not remove:
		_effects.play_signature(&"confirm", _id, "EQUIPPED")
		SFX.play(&"equip")

func _preview() -> void:
	_effects.clear()
	if _level == 1:
		if _spin:
			_spin.kill()
		_yaw = 0.0
		_spin = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		_spin.tween_property(self, "_yaw", TAU, 1.25)
		_effects.play(&"reload", _accent)
	else:
		if _level == 3:
			_effects.trail(_effects.size * Vector2(0.16, 0.72), _effects.size * 0.5, _accent)
		if _level == 7:
			_effects.play_signature(&"final", _id)
		if _level >= 5:
			_effects.play_signature(Evo.EFFECTS[_level - 1], _id)
		else:
			_effects.play(Evo.EFFECTS[_level - 1], _accent)

func _process(delta: float) -> void:
	_time += delta
	Evo.recharge(_model, _effects.progress(&"reload"))
	_orbit.position.y = sin(_time * 1.7) * 0.009
	_orbit.rotation = Vector3(0.072, _yaw + 0.12 * sin(_time * 0.8), 0.0)
	_page.queue_redraw()

func _snow() -> void:
	for i in 92:
		var t := fposmod(i * 0.373 + _time * (0.048 + 0.007 * (i % 8)), 1.0)
		var p := Vector2(fposmod(i * 83.125 + 120.0 * t, 1280.0) - 40, 595 * t - 35)
		_page.draw_circle(p, 0.65 + (i % 5) * 0.34, Color(PAPER, 0.62 * sin(PI * t)), true, -1, true)

func _draw_level(b: Button, i: int) -> void:
	var c := Vector2(60, 31)
	var ink := _accent if i < _level else MUTED
	var rays := 6 if i == 0 else 4
	for j in rays:
		var v := Vector2.UP.rotated(TAU * j / rays + (PI / 4 if i in [2, 3] else 0.0))
		var t := v.orthogonal()
		match i:
			0:
				b.draw_line(c, c + v * 18, ink, 2, true)
				for s in [-1, 1]:
					b.draw_line(c + v * 8, c + v * 13 + t * 5 * s, ink, 2, true)
			1:
				if j % 2 == 1:
					var start := c + t * 6
					b.draw_line(start - v * 14, start + v * 14, ink, 3, true)
					b.draw_line(start + v * 14, start + v * 6 - t * 8, ink, 3, true)
			2, 3:
				b.draw_line(c + v * 7, c + v * 18, ink, 3, true)
				if i == 2:
					b.draw_line(c + t * 12 + v * 3, c + t * 18 + v * 9, ink, 2, true)
				else:
					b.draw_circle(c, 4, ink)
			4:
				if j < 3:
					var y := (j - 1) * 9
					b.draw_line(c + Vector2(-15, y), c + Vector2(15 - j * 3, y), ink, 3, true)
			5:
				b.draw_arc(c, 15, j * PI / 2, (j + 0.8) * PI / 2, 10, ink, 2.5, true)
			6:
				var peak := c + Vector2((j - 1.5) * 10, 10)
				b.draw_line(peak, peak + Vector2((j - 1.5) * 3, -22 if j in [0, 3] else -14), ink, 3, true)
	if i == 5:
		b.draw_polyline([c + Vector2(-8, 0), c + Vector2(-2, 6), c + Vector2(9, -6)], ink, 3, true)
	elif i == 6:
		b.draw_line(c + Vector2(-15, 11), c + Vector2(15, 11), ink, 3, true)
		b.draw_line(c + Vector2(-14, 16), c + Vector2(14, 16), ink, 2, true)
		b.draw_circle(c + Vector2.UP * 12, 4, ink)
	b.draw_string(UI.BOLD, Vector2(0, 77), "LV. %d" % (i + 1), CENTER, 120, 21, PAPER)
