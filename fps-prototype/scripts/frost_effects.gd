extends Control
## One animation per layer. Another shot restarts its burst, not the medal or the wake.

const UI := preload("res://scripts/game_ui.gd")
const Layout := preload("res://scripts/touch_layout.gd")
const INK := Color("06182e")
const ICE := Color("efffff")
const COMPACT_HEIGHT := 520
const LIFE := {
	&"reload": 1.65, &"trail": 0.19, &"final": 2.28, &"spread": 0.28, &"hit": 0.34,
	&"switch": 0.76, &"confirm": 1.5, &"quatra": 2.65,
}

class Pulse:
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

func play(effect: StringName, accent: Color, caption := "", duration := 0.0) -> void:
	if effect == &"feed":
		_show_sample(accent)
		return
	if not LIFE.has(effect):
		return
	var pulse := Pulse.new()
	pulse.tint = accent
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
		preview.time = 0.36
		preview.tint = Color("62eaff")
		preview.caption = "QUATRA"
		_quatra(preview, _editor_rect)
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
				_final_shot(p.time, p.tint, unit, compact, _playing.has(&"quatra"))
			&"switch":
				var edge := size.y * (0.87 if compact else 1.0)
				draw_set_transform(Vector2(0, edge), 0, Vector2.ONE * unit)
				_wake(p.time, p.tint, size.x / unit)
			&"quatra":
				if compact:
					_quatra(p, Rect2((size - Layout.QUATRA_SIZE) * 0.5, Layout.QUATRA_SIZE))
				else:
					_quatra(p, Layout.announcement_rect(Layout.QUATRA, size, Layout.current()))
			&"confirm":
				var pop := smoothstep(0, 0.07, p.time) - smoothstep(0.07, 0.15, p.time)
				draw_set_transform(size * Vector2(0.5, 0.73), 0, Vector2.ONE * unit * (1.0 + pop * 0.065))
				_medal(p, false)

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

func _final_shot(t: float, tint: Color, unit: float, compact: bool, crown: bool) -> void:
	var a := smoothstep(0.0, 0.055, t) * (1.0 - smoothstep(0.7, 1.0, t))
	if crown:
		a *= 0.7 * (1.0 - smoothstep(0.14, 0.42, t))
	var spread := 1.0 - pow(1.0 - minf(t * 3.0, 1.0), 3)
	draw_set_transform(size * 0.5, 0)
	var radius := size * 0.5
	for side in [-1, 1]:
		_glow(Vector2(radius.x * side, 0), Vector2(radius.x * 0.58, radius.y * 1.6), Color(tint, 0.32 * a))
		for i in 16:
			var y := radius.y * ((i + 0.5) / 8.0 - 1.0)
			var start := Vector2(side * (radius.x + 6), y)
			var reach := (0.11 + 0.135 * sin(i * 2.0) * sin(i * 2.0)) * spread
			if crown:
				reach *= 0.45
			var tip := Vector2(side * radius.x * (1.0 - reach), y * (1.0 - reach * 1.3))
			_shard(start, tip, (7 + i % 4 * 4) * unit, tint, a * 0.7)
			if i % 3 == 0:
				_star(tip, 12 * unit, tint, a)
	if crown:
		return
	var anchor := size * Vector2(0.5, 0.39 if compact else 0.30)
	draw_set_transform(anchor, 0, Vector2.ONE * unit)
	for i in 12:
		var v := Vector2.UP.rotated(TAU * i / 12)
		_shard(v * 12, v * Vector2(290, 106) * (0.4 + spread * 0.6), 14, tint, a)
	_glow(Vector2.ZERO, Vector2(380, 138), Color(tint, a * 0.58))
	_banner("FINAL SHOT", 0.0, true, tint, a, t)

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

func _quatra(p: Pulse, rect: Rect2) -> void:
	var t := p.time
	var enter := smoothstep(0.0, 0.09, t)
	var leave := smoothstep(0.76, 1.0, t)
	var bounce := enter - smoothstep(0.09, 0.18, t)
	var zoom := 0.62 + 0.38 * enter + 0.06 * bounce - 0.18 * leave
	var lift := 16.0 + 44.0 * (1.0 - enter) - 32.0 * leave + 6.0 * sin(t * TAU * 2.0)
	var unit := rect.size.x / 890.0
	draw_set_transform(rect.get_center() + Vector2.DOWN * lift * unit, 0.0, Vector2.ONE * unit * zoom)
	var a := enter * (1.0 - leave)
	for side in [-1, 1]:
		for i in 3:
			var phase := fposmod(2.4 * t + i / 3.0, 1.0)
			var point := Vector2(side * (130 + phase * 224), -38 - 58 * sin(phase * PI))
			_star(point, 13, p.tint, sin(phase * PI) * a)
	_medal(p, true)
	var reveal := smoothstep(0.12, 0.24, t)
	if reveal > 0:
		_banner("FINAL SHOT", 73.0 + 22.0 * (1.0 - reveal), false, p.tint, a * reveal, t)

func _medal(p: Pulse, finale: bool) -> void:
	var t := p.time
	var tint := p.tint
	var a := smoothstep(0, 0.045, t) * (1.0 - smoothstep(0.76, 1, t))
	var unfurl := smoothstep(0.0, 0.16, t)
	var span := 1.0 if finale else 0.54
	var hub := Vector2(0, -14 if finale else -30)
	_glow(hub, Vector2(350, 136) * span, Color(tint, a * 0.6))
	for i in (40 if finale else 20):
		var v := Vector2.from_angle(i * 2.4)
		var end := hub + v * Vector2(405, 112) * span * (0.6 + 0.4 * unfurl)
		var flash := a * (0.55 + 0.45 * sin(i + t * 15))
		draw_line(hub, end, Color(tint, 0.27 * flash), 1.5, true)
		var pos := end + Vector2(0, -36 * span * t)
		if i % 5 == 0:
			_star(pos, 8 * span, tint, flash)
		else:
			_shard(pos - v * 8, pos + v * 5, 2.5, tint, flash)

	for side: int in [-1, 1]:
		for i in 5:
			var root := hub + Vector2(side * 68, 20) * span
			var fan := smoothstep(i * 0.018, 0.14 + i * 0.018, t) if finale else unfurl
			var reach := (350 - i * 35) * (0.35 + 0.65 * fan)
			var ripple := 14.0 * sin(14.0 * t - i * 0.68) if finale else 0.0
			var tip := hub + Vector2(side * reach, (-76 + i * 34 + ripple) * fan) * span
			_shard(root, tip, (18 - i) * span, tint, a)
			draw_line(root, tip, Color(ICE, a * 0.84), 1.4, true)
		if finale:
			for i in 2:
				var tip := Vector2(side * (57 + 42 * i), -112 + i * 20)
				_shard(Vector2(side * 30, -20), tip * (0.55 + 0.45 * unfurl), 19, tint, a)
	if finale:
		_shard(Vector2(0, -26), Vector2(0, -139 + 35 * (1 - unfurl)), 23, tint, a)
		_star(Vector2(0, -139 + 35 * (1 - unfurl)), 10, tint, a)
		hub = Vector2(0, -66)
	_emblem(hub, tint, a)
	_banner(p.caption, 0 if finale else 20, finale, tint, a, t, finale)

func _emblem(hub: Vector2, tint: Color, a: float) -> void:
	for i in 6:
		var start := Vector2.UP.rotated(i * PI / 3)
		var end := start.rotated(PI / 3)
		draw_polygon([hub, hub + start * 42, hub + end * 42],
			[Color(INK, a), Color(tint, a), Color(ICE, a)])
		draw_colored_polygon([hub, hub + start * 34, hub + end * 34], Color(INK, a))
	_glow(hub, Vector2.ONE * 34, Color(tint, 0.5 * a))
	_flake(self, hub, 25, Color(ICE, a))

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

func style_feed(row: Control, accent: Color) -> void:
	if not row.is_inside_tree():
		row.ready.connect(style_feed.bind(row, accent), CONNECT_ONE_SHOT)
		return
	var panel := UI.box(Color("06182eeb"), Color(accent, 0.82), 2)
	panel.content_margin_left = 46
	panel.content_margin_right = 18
	panel.content_margin_top = 3
	panel.content_margin_bottom = 3
	row.add_theme_stylebox_override("panel", panel)
	var pulse := Pulse.new()
	pulse.tint = accent
	row.draw.connect(_feed_art.bind(row, pulse))
	row.create_tween().tween_method(func(t: float) -> void:
		pulse.time = t
		row.queue_redraw()
	, 0.0, 1.0, 0.84)

func _feed_art(row: Control, p: Pulse) -> void:
	var w := row.size.x
	var h := row.size.y
	var tint := p.tint
	row.draw_colored_polygon([Vector2.ZERO, Vector2(45, 0), Vector2(32, h), Vector2(0, h)],
		Color(tint, 0.29))
	_flake(row, Vector2(19, h * 0.5), h * 0.38, tint)
	var x := lerpf(18, w - 18, p.time)
	if p.time < 1:
		row.draw_colored_polygon([Vector2(x, 0), Vector2(x + 18, 0), Vector2(x, h), Vector2(x - 18, h)],
			Color(tint, 0.4 * sin(p.time * PI)))
	row.draw_colored_polygon([Vector2(w - 12, h), Vector2(w, 0), Vector2(w, h)], tint)

func _show_sample(accent: Color) -> void:
	if is_instance_valid(_sample):
		_sample.queue_free()
	_sample = PanelContainer.new()
	_sample.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_sample)
	_sample.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	_sample.grow_horizontal = GROW_DIRECTION_BOTH
	_sample.anchor_top = 0.04
	_sample.anchor_bottom = 0.04
	var line := HBoxContainer.new()
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 12)
	_sample.add_child(line)
	line.add_child(UI.label("NOVA", 22, UI.BOLD, accent))
	line.add_child(UI.label("ELIMINATED", 17, UI.BOLD, UI.MUTED))
	line.add_child(UI.label("RIFT", 22))
	style_feed(_sample, accent)
	var tween := _sample.create_tween()
	tween.tween_interval(1.65)
	tween.tween_property(_sample, "modulate:a", 0, 0.35)
	tween.tween_callback(_sample.queue_free)
