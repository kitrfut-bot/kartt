extends Control
## One animation per layer. Another shot restarts its burst, not the medal or the wake.

const UI := preload("res://scripts/game_ui.gd")
const Evo := preload("res://scripts/frost_evo.gd")
const Signature := preload("res://scripts/evo_signature.gd")
const GUNS := preload("res://art/frost/silhouettes.png")
const Layout := preload("res://scripts/touch_layout.gd")
const INK := Color("06182e")
const ICE := Color("efffff")
const COMPACT_HEIGHT := 520
const LIFE := {
	&"reload": 1.65, &"trail": 0.19, &"final": 2.28, &"spread": 0.28, &"hit": 0.34,
	&"switch": 0.76, &"confirm": 1.5, &"quatra": 2.65,
}

class Pulse:
	var gun := &""
	var time := 0.0
	var tint: Color
	var caption: String
	var duration: float

var _editor_rect := Rect2()
var _playing: Dictionary[StringName, Pulse] = {}
var _trail_start: Vector2
var _trail_end: Vector2
var _sample: PanelContainer
var _halo := GradientTexture2D.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	set_process(not _playing.is_empty())
	_halo.width = 128
	_halo.height = 128
	_halo.fill = GradientTexture2D.FILL_RADIAL
	_halo.fill_from = Vector2(0.5, 0.5)
	_halo.fill_to = Vector2(1, 0.5)
	_halo.gradient = Gradient.new()
	_halo.gradient.colors = PackedColorArray([ICE, Color(ICE, 0.0)])

func clear() -> void:
	_playing.clear()
	if is_instance_valid(_sample):
		_sample.queue_free()
		_sample = null
	set_process(false)
	queue_redraw()

func progress(effect: StringName) -> float:
	return _playing[effect].time if _playing.has(effect) else 0.0

func trail(start: Vector2, end: Vector2, tint: Color) -> void:
	if start.distance_squared_to(end) < 16.0:
		return
	_trail_start = start
	_trail_end = end
	play(&"trail", tint)

func stop(effect: StringName) -> void:
	if _playing.erase(effect):
		set_process(not _playing.is_empty())
		queue_redraw()

func play_signature(effect: StringName, gun: StringName, caption := "") -> void:
	if effect == &"feed":
		_show_sample(gun)
		return
	play(effect, Evo.effect_color(gun), caption, 0.0, gun)

func play(effect: StringName, accent: Color, caption := "", duration := 0.0, gun := &"") -> void:
	if not LIFE.has(effect):
		return
	var pulse := Pulse.new()
	pulse.tint = accent
	pulse.gun = gun
	pulse.duration = duration if duration > 0 else float(LIFE[effect])
	pulse.caption = caption if not caption.is_empty() else ("QUATRA" if effect == &"quatra" else "ELIMINATION")
	_playing[effect] = pulse
	set_process(true)
	queue_redraw()

func _process(delta: float) -> void:
	for key in _playing.keys():
		var length := _playing[key].duration
		if size.y < COMPACT_HEIGHT and key in [&"hit", &"spread"]:
			length *= 2.0
		_playing[key].time += delta / length
		if _playing[key].time >= 1.0:
			_playing.erase(key)
	set_process(not _playing.is_empty())
	queue_redraw()

func preview_quatra(rect: Rect2) -> void:
	_editor_rect = rect
	queue_redraw()

func _draw() -> void:
	if size.x <= 0 or size.y <= 0:
		return
	if _editor_rect.has_area():
		var preview := Pulse.new()
		preview.gun = &"rifle"
		preview.time = 0.36
		preview.tint = Evo.effect_color(preview.gun)
		preview.caption = "QUATRA"
		_award(preview, _editor_rect, &"quatra")
		return
	# Compact previews put the burst over artwork instead of a reticle.
	var compact := size.y < COMPACT_HEIGHT
	var unit := minf(size.x / 1024.0, size.y / 552.0)
	unit = minf(unit, maxf(0.75, size.y / 720.0))
	for key in _playing:
		var p := _playing[key]
		match key:
			&"spread", &"hit":
				var zoom := unit * (1.9 if compact else 1.0)
				draw_set_transform(size * 0.5, 0, Vector2.ONE * zoom)
				if compact:
					var shade := 0.92 * (1.0 - smoothstep(0.38, 1.0, p.time))
					_glow(Vector2.ZERO, Vector2.ONE * 120, Color(INK, shade))
				if key == &"spread":
					_spread(p.time, p.tint)
				else:
					_hit(p.time, p.tint)
			&"trail":
				draw_set_transform(Vector2.ZERO, 0)
				_ribbon(p.time, p.tint)
			&"reload":
				var center := size * 0.5 + Vector2.DOWN * (93 if compact else 101) * unit
				draw_set_transform(center, 0, Vector2.ONE * unit)
				_recharge(p.time, p.tint)
			&"final":
				_final_shot(p, compact)
				if not _playing.has(&"quatra"):
					_award(p, _badge_rect(compact), key)
			&"switch":
				var edge := size.y * (0.87 if compact else 1.0)
				draw_set_transform(Vector2(0, edge), 0, Vector2.ONE * unit)
				_wake(p.time, p.tint, size.x / unit)
			&"quatra":
				_award(p, _badge_rect(compact), key)
			&"confirm":
				var center := size * Vector2(0.5, 0.5 if compact else 0.73)
				var extent := Layout.QUATRA_SIZE * (1.06 if compact else unit * 0.84)
				_award(p, Rect2(center - extent * 0.5, extent), key)

func _badge_rect(compact: bool) -> Rect2:
	if compact:
		var extent := Layout.QUATRA_SIZE * 1.28
		return Rect2((size - extent) * 0.5, extent)
	return Layout.quatra_rect(size, Layout.current())

func _glow(at: Vector2, radius: Vector2, tint: Color) -> void:
	draw_texture_rect(_halo, Rect2(at - radius, 2 * radius), false, tint)

func _shard(base: Vector2, tip: Vector2, width: float, tint: Color, a: float) -> void:
	var side := (tip - base).orthogonal().normalized() * width
	var mid := base.lerp(tip, 0.57)
	draw_polygon([base, mid + side, tip, mid - side], [
		Color(INK, a), Color(tint, a), Color(ICE, a), Color(tint.darkened(0.56), a)])
	draw_colored_polygon([base, mid + side, tip], Color(ICE, 0.45 * a))

func _star(at: Vector2, radius: float, tint: Color, a: float) -> void:
	_glow(at, Vector2.ONE * radius * 2, Color(tint, a * 0.6))
	for axis: Vector2 in [Vector2.UP, Vector2.RIGHT]:
		var v := axis * radius
		var side := v.orthogonal() * 0.14
		draw_colored_polygon([at - v, at - side, at + v, at + side], Color(ICE, a))

func _flake(canvas: Control, at: Vector2, radius: float, color: Color) -> void:
	for i in 6:
		var v := Vector2.UP.rotated(i * PI / 3) * radius
		canvas.draw_line(at, at + v, color, radius * 0.12, true)
		for side: int in [-1, 1]:
			var tip := at + v * 0.8 + v.orthogonal() * side * 0.24
			canvas.draw_line(at + v * 0.52, tip, color, radius * 0.105, true)

func _ribbon(t: float, tint: Color) -> void:
	var fade := 1.0 - t
	var start := _trail_start.lerp(_trail_end, t * t)
	var axis := start.direction_to(_trail_end)
	var normal := axis.orthogonal()
	draw_line(start, _trail_end, Color(tint, fade * 0.38), 10.0 * fade, true)
	draw_line(start, _trail_end, Color(ICE, fade), 2.2, true)
	for side in [-1, 1]:
		var path := PackedVector2Array()
		for i in 17:
			var u := i / 16.0
			var offset := sin(3.0 * PI * u - TAU * t) * sin(PI * u) * 8.0
			path.append(start.lerp(_trail_end, u) + normal * side * offset)
		draw_polyline(path, Color(tint, fade), 1.8, true)
		_star(path[6 + 3 * side], 6.0 * fade, tint, fade)

func _recharge(t: float, tint: Color) -> void:
	var opacity := smoothstep(0.0, 0.06, t)
	var center := Vector2.ZERO
	_glow(center, Vector2(110, 55), Color(INK, 0.85 * opacity))
	draw_circle(center, 39, Color(INK, 0.8 * opacity))
	draw_arc(center, 36, 0, TAU, 64, Color(tint, 0.23 * opacity), 3, true)
	draw_arc(center, 36, -PI / 2, TAU * t - PI / 2, 64, Color(ICE, opacity), 3, true)
	for i in 12:
		var v := Vector2.UP.rotated(TAU * i / 12.0)
		var filled := t >= i / 12.0
		_shard(v * 25, v * 33, 3.0, tint, opacity * (1.0 if filled else 0.25))
	_flake(self, center, 16, Color(tint, opacity))
	_star(Vector2.UP.rotated(t * TAU) * 36, 8, tint, opacity)
	for side in [-1, 1]:
		for i in 5:
			var a := Vector2(side * (48 + i * 12), 0)
			var h := 17.0 - 2.3 * i
			var k := smoothstep(0.58 + 0.08 * i, 0.69 + 0.07 * i, t)
			_shard(a + Vector2(5 * side, h), a - Vector2(5 * side, h), 4.5, tint, opacity * (0.25 + 0.75 * k))

func _final_shot(p: Pulse, compact: bool) -> void:
	var pulse := smoothstep(0, 0.055, p.time) * (1.0 - smoothstep(0.21, 0.78, p.time))
	if pulse <= 0.0:
		return
	var scale_y := size.y / (550.0 if compact else 400.0)
	for side: int in [-1, 1]:
		var x := size.x * (0.5 + side * (0.55 - 0.05 * pulse))
		var y := size.y * (0.55 if compact else 0.5)
		draw_set_transform(Vector2(x, y), PI * 0.5 * side, Vector2(scale_y, 1.6 if compact else 2.2))
		_glow(Vector2.ZERO, Vector2(300, 88), Color(p.tint, pulse * 0.38))
		Signature.flourish(self, p.gun, p.tint, p.time, pulse * 0.72)

func _spread(t: float, tint: Color) -> void:
	var a := 1.0 - smoothstep(0.16, 1, t)
	var burst := 1.0 - pow(1.0 - t, 3)
	for i in 12:
		var dir := Vector2.from_angle((i + 0.5) * TAU / 12 + 0.23 * t)
		var r := 28 + burst * (36 + i * 17 % 33)
		var tip := dir * r
		var tail := dir.rotated(-0.09) * (r - 6 - t * 18)
		draw_line(tail, tip, Color(tint, 0.4 * a), 5, true)
		draw_line(tail, tip, Color(ICE, 0.85 * a), 1.6, true)
		_shard(tip - dir * 4, tip + dir * (4 + i % 3 * 3), 2.8, tint, a)
		if i % 3 == 0:
			var start := dir.angle() + t * 0.5
			draw_arc(Vector2.ZERO, 24 + burst * 24, start, start + 0.64, 9, Color(tint, a * 0.8), 2, true)
			_star(tip, 5, tint, a)

func _hit(t: float, tint: Color) -> void:
	var a := 1.0 - smoothstep(0.35, 1, t)
	for i in 4:
		var dir := Vector2.from_angle((i + 0.5) * PI / 2)
		var inner := dir * (19 + 12 * pow(1.0 - t, 5))
		var tip := inner + dir * (24 - t * 10)
		draw_line(inner, tip, Color(INK, a * 0.8), 7, true)
		_shard(tip, inner, 5, tint, a)
		for side: int in [-1, 1]:
			var v := dir.rotated(0.29 * side)
			_shard(v * (32 + 25 * t), v * (41 + 30 * t), 2, tint, a)
		_star(inner, 6, tint, a)

func _wake(t: float, tint: Color, width: float) -> void:
	var front := (1.0 - pow(1.0 - t, 2)) * 1.35
	for i in 42:
		var x := width * (i + 0.5) / 42
		var age := front - x / width
		if age <= 0 or age >= 0.48:
			continue
		var a := (1.0 - age / 0.48) * (1.0 - smoothstep(0.65, 1, t))
		if a < 0.01:
			continue
		var height := (42 + i * 31 % 71) * a
		var tip := Vector2(x, -height)
		var base := Vector2(maxf(0, x - 55), 0)
		_shard(base, tip, 8 * a, tint, a * 0.85)
		_glow(base, Vector2(64, 70), Color(tint, a * 0.4))
		if i % 3 == 0:
			_star(tip - Vector2(0, age * 120), 8 * a, tint, a)
	for i in 3:
		var x := front - i * 0.045
		var start := Vector2(maxf(0, x - 0.52) * width, -6)
		var end := Vector2(clampf(x, 0, 1) * width, -75 + i * 22)
		if x > 0:
			_shard(start, end, 4, tint, 1.0 - smoothstep(0.68, 1, t))

func _award(p: Pulse, rect: Rect2, effect: StringName) -> void:
	var t := p.time
	var crown := effect == &"quatra"
	var enter := smoothstep(0.0, 0.09, t)
	var leave := smoothstep(0.76, 1.0, t)
	var opacity := enter * (1.0 - leave)
	var bounce := enter - smoothstep(0.09, 0.18, t)
	var zoom := 0.65 + 0.35 * enter + 0.08 * bounce - 0.12 * leave
	var unit := rect.size.x / 400.0 * zoom
	var center := rect.get_center() + Vector2.DOWN * (32.0 * (1.0 - enter) - 24 * leave)
	var hub := center - Vector2.DOWN * (28 if crown else 20) * unit
	draw_set_transform(hub, 0.0, Vector2.ONE * unit)
	_glow(Vector2.ZERO, Vector2(216, 80), Color(INK, 0.95 * opacity))
	_glow(Vector2.ZERO, Vector2(161, 66), Color(p.tint, 0.50 * opacity))
	Signature.flourish(self, p.gun, p.tint, t, opacity)
	draw_circle(Vector2.ZERO, 27, Color(INK, opacity))
	draw_arc(Vector2.ZERO, 26, 0, TAU, 48, Color(p.tint, opacity), 2, true)
	draw_arc(Vector2.ZERO, 30, TAU * t, TAU * (t + 0.38), 24, Color(ICE, opacity), 1.8, true)
	if crown:
		var crest := PackedVector2Array([Vector2(-22, -37), Vector2(-7, -34), Vector2(0, -48),
				Vector2(7, -34), Vector2(22, -37), Vector2(14, -26), Vector2(0, -31), Vector2(-14, -26)])
		draw_colored_polygon(crest, Color(p.tint, opacity))
		_star(Vector2(0, -48), 7, p.tint, opacity)
	draw_set_transform(hub, 0.0, Vector2.ONE * unit * 1.27)
	Signature.emblem(self, p.gun, p.tint, t, opacity)
	draw_set_transform(center + Vector2.DOWN * (15 if crown else 22) * unit, 0.0,
			Vector2.ONE * unit * (0.55 if crown else 0.92))
	_banner("FINAL SHOT" if effect == &"final" else p.caption, 0.0, crown, p.tint, opacity, t, crown)
	if crown:
		var reveal := smoothstep(0.11, 0.21, t)
		draw_set_transform(center + Vector2.DOWN * (54 + 16 * (1 - reveal)) * unit, 0, Vector2.ONE * unit * 0.63)
		_banner("FINAL SHOT", 0, false, p.tint, opacity * reveal, t)

func _banner(caption: String, y: float, finale: bool, tint: Color, a: float, t: float, animate := false) -> void:
	var w := 158 if finale else 109
	var h := 39 if finale else 22
	var outline := PackedVector2Array([Vector2(-w - h, y), Vector2(-w, y - h),
		Vector2(w, y - h), Vector2(w + h, y), Vector2(w, y + h), Vector2(-w, y + h)])
	draw_colored_polygon(outline, Color(INK, 0.98 * a))
	outline.append(outline[0])
	draw_polyline(outline, Color(tint, a), 3, true)
	_glow(Vector2(0, y + h), Vector2(w, 12), Color(tint, 0.52 * a))
	for side: int in [-1, 1]:
		var tip := Vector2(side * (w + h), y)
		_shard(Vector2(side * (w - 7), y), tip, 9, tint, a)
		if finale:
			for i in 2:
				var x := side * (12 + i * 23)
				_shard(Vector2(x, y + h + 4), Vector2(x, y + h + 24 - i * 5), 6, tint, a)
	var pixels := 82 if finale else 36
	var width := UI.DISPLAY.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
	pixels = clampi(floori(pixels * (2 * w - 24) / maxf(width, 1)), 1, pixels)
	var baseline := y + pixels * 0.33
	var at := Vector2(-w, baseline)
	if animate:
		var x := -UI.DISPLAY.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x * 0.5
		for i in caption.length():
			var reveal := smoothstep(0.025 + i * 0.018, 0.11 + i * 0.018, t)
			var glint := maxf(0.0, 1.0 - absf(t * 16.0 - i - 4.0))
			var pos := Vector2(x, baseline - 30.0 * (1.0 - reveal) - 5.0 * glint)
			draw_string(UI.DISPLAY, pos, caption[i], HORIZONTAL_ALIGNMENT_LEFT, -1, pixels,
				Color(ICE.lerp(tint, glint), a * reveal))
			x += UI.DISPLAY.get_string_size(caption[i], HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
	else:
		draw_string(UI.DISPLAY, at + Vector2(0, 2), caption, HORIZONTAL_ALIGNMENT_CENTER,
			2 * w, pixels, Color(tint.darkened(0.56), a))
		draw_string(UI.DISPLAY, at, caption, HORIZONTAL_ALIGNMENT_CENTER, 2 * w, pixels, Color(ICE, a))
	_star(Vector2(lerpf(-w, w, smoothstep(0.10, 0.65, t)), y - h), 13, tint, a)

func style_feed(row: Control, gun: StringName) -> void:
	if not row.is_inside_tree():
		row.ready.connect(style_feed.bind(row, gun), CONNECT_ONE_SHOT)
		return
	var accent := Evo.effect_color(gun)
	var panel := UI.box(Color(INK.lerp(accent, 0.08), 0.95), Color(accent, 0.65), 2)
	for child in row.get_child(0).get_children():
		if child is Label:
			child.add_theme_color_override("font_outline_color", INK)
			child.add_theme_constant_override("outline_size", 4)
	panel.content_margin_left = 53
	panel.content_margin_right = 18
	panel.content_margin_top = 3
	panel.content_margin_bottom = 3
	row.add_theme_stylebox_override("panel", panel)
	var pulse := Pulse.new()
	pulse.tint = accent
	pulse.gun = gun
	row.draw.connect(_feed_art.bind(row, pulse))
	row.create_tween().tween_method(func(t: float) -> void:
		pulse.time = t
		row.queue_redraw()
	, 0.0, 1.0, 1.3)

func _feed_art(row: Control, p: Pulse) -> void:
	var w := row.size.x
	var h := row.size.y
	var tint := p.tint
	var sweep := smoothstep(0.0, 0.64, p.time)
	var fade := 1.0 - smoothstep(0.5, 1.0, p.time)
	row.draw_set_transform(Vector2(w * 0.5, h * 0.5), 0, Vector2(w / 406, h / 172))
	Signature.flourish(row, p.gun, tint, p.time, fade * 0.24 + 0.09)
	row.draw_set_transform(Vector2.ZERO, 0)
	row.draw_rect(Rect2(44, 4, w - 55, h - 8), Color(INK, 0.42))
	row.draw_line(Vector2(0, h), Vector2(w * sweep, h), tint, 2.2)
	row.draw_colored_polygon([Vector2.ZERO, Vector2(48, 0), Vector2(37, h), Vector2(0, h)], Color(INK, 0.97))
	row.draw_line(Vector2(48, 0), Vector2(37, h), tint, 2, true)
	row.draw_colored_polygon([Vector2(w - 12, h), Vector2(w, 0), Vector2(w, h)], tint)
	row.draw_set_transform(Vector2(21, h * 0.5), 0, Vector2.ONE * minf(h / 37.0, 1.25))
	Signature.emblem(row, p.gun, tint, p.time)

func _show_sample(gun: StringName) -> void:
	var accent := Evo.effect_color(gun)
	if is_instance_valid(_sample):
		_sample.queue_free()
	_sample = PanelContainer.new()
	_sample.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_sample)
	_sample.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	_sample.grow_horizontal = GROW_DIRECTION_BOTH
	_sample.anchor_top = 0.045
	_sample.anchor_bottom = 0.045
	var line := HBoxContainer.new()
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 12)
	_sample.add_child(line)
	line.add_child(UI.label("MIZAN", 27, UI.BOLD, accent))
	var icon := TextureRect.new()
	var tile := AtlasTexture.new()
	tile.atlas = GUNS
	tile.region = Rect2(0, Evo.SKINS.keys().find(gun) * 104, 256, 104)
	icon.texture = tile
	icon.custom_minimum_size = Vector2(96, 42)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	line.add_child(icon)
	line.add_child(UI.label("AMAN", 27))
	style_feed(_sample, gun)
	var tween := _sample.create_tween()
	tween.tween_interval(1.65)
	tween.tween_property(_sample, "modulate:a", 0, 0.35)
	tween.tween_callback(_sample.queue_free)
