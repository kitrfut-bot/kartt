class_name Reticle
extends Control
## Crosshair that widens with weapon spread, hit markers, and directional damage arcs.

var target_gap := 6.0
var ads_amount := 0.0
var scope_amount := 0.0                      ## sniper scope overlay strength (0 = none)
var player_pos := Vector3.ZERO
var camera_yaw := 0.0

var _gap := 6.0
var _hit_time := 0.0
var _hit_kill := false
var _hit_head := false
var _indicators: Array[Dictionary] = []      ## {from: Vector3, life: float}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func show_hit(killed: bool, head: bool) -> void:
	_hit_time = 0.22 if killed else 0.12
	_hit_kill = killed
	_hit_head = head
	queue_redraw()

func _hit_color() -> Color:
	if _hit_kill:
		return Color(1.0, 0.2, 0.2)
	return Color(1.0, 0.85, 0.2) if _hit_head else Color.WHITE

func show_damage_from(from: Vector3) -> void:
	_indicators.append({"from": from, "life": 1.4})

func _process(delta: float) -> void:
	_gap = lerpf(_gap, target_gap, 1.0 - exp(-20.0 * delta))
	_hit_time = maxf(_hit_time - delta, 0.0)
	for ind in _indicators:
		ind.life -= delta
	_indicators = _indicators.filter(func(i: Dictionary) -> bool: return i.life > 0.0)
	queue_redraw()

func _draw() -> void:
	var c := size * 0.5
	if scope_amount > 0.6:
		_draw_scope(c)
	else:
		_draw_crosshair(c)

	if _hit_time > 0.0:
		var hc := _hit_color()
		hc.a = clampf(_hit_time / 0.12, 0.0, 1.0)
		var r1 := 8.0
		var r2 := 16.0 if _hit_kill else 13.0
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(c + d * r1, c + d * r2, hc, 2.5)

	for ind in _indicators:
		var to: Vector3 = ind.from - player_pos
		var world_yaw := atan2(-to.x, -to.z)
		var rel := world_yaw - camera_yaw          # 0 = ahead, positive = to the left
		var dir := Vector2(-sin(rel), -cos(rel))
		var perp := Vector2(-dir.y, dir.x)
		var alpha := clampf(ind.life / 0.6, 0.0, 1.0)
		var base := c + dir * 120.0
		var pts := PackedVector2Array([base + dir * 26.0, base + perp * 16.0, base - perp * 16.0])
		draw_colored_polygon(pts, Color(0.95, 0.1, 0.1, alpha * 0.85))

func _draw_crosshair(c: Vector2) -> void:
	var a := lerpf(0.9, 0.55, ads_amount)
	var col := Color(1, 1, 1, a)
	var shadow := Color(0, 0, 0, a * 0.5)
	var len := 9.0
	var g := _gap
	# (the dark offset copy keeps the crosshair readable on bright walls)
	for pass_i in 2:
		var o := Vector2(1, 1) if pass_i == 0 else Vector2.ZERO
		var cc := col if pass_i == 1 else shadow
		for dir: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_line(c + o + dir * g, c + o + dir * (g + len), cc, 2.0)
		draw_circle(c + o, 1.6, cc)

## Black mask with a round window and a fine crosshair. One very thick arc is the mask.
func _draw_scope(c: Vector2) -> void:
	var a := clampf((scope_amount - 0.6) / 0.4, 0.0, 1.0)
	var r := size.y * 0.42
	var thick := size.length()
	draw_arc(c, r + thick * 0.5, 0.0, TAU, 96, Color(0, 0, 0, a), thick)
	draw_arc(c, r, 0.0, TAU, 96, Color(0, 0, 0, a), 3.0)
	draw_line(c + Vector2(-r, 0), c + Vector2(r, 0), Color(0, 0, 0, 0.8 * a), 1.5)
	draw_line(c + Vector2(0, -r), c + Vector2(0, r), Color(0, 0, 0, 0.8 * a), 1.5)
	draw_circle(c, 2.0, Color(1, 0.2, 0.2, a))
