extends Control

const UI := preload("res://scripts/ui/ui.gd")
const BOLD := UI.BOLD
const INK := UI.INK
const LIME := UI.LIME
const MUTED := UI.MUTED
const WHITE := Color("f7fafb")
const RED := Color("ff5c49")
const TEAM := [UI.ORANGE, UI.CYAN]
const GLASS := Color("0b1723dc")

# Baseline-independent text placement keeps condensed digits aligned with glyphs.
func text_at(p: Vector2, value: String, px: int, color := WHITE, centered := false, shadow := false, face := BOLD) -> void:
	if centered:
		p.x -= face.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5
	p.y += face.get_ascent(px) - face.get_height(px) * 0.5
	if shadow:
		draw_string_outline(face, p.round(), value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, GLASS)
	draw_string(face, p.round(), value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)

func box(x: float, y: float, w: float, h: float, color: Color) -> void:
	draw_rect(Rect2(x, y, w, h), color)

func slash(x: float, y: float, w: float, h: float, color: Color, bevel := 8.0) -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(x+bevel,y), Vector2(x+w+bevel,y),
		Vector2(x+w,y+h), Vector2(x,y+h)]), color)

func arc(p: Vector2, radius: float, start: float, end: float, color: Color, width: float) -> void:
	draw_arc(p, radius, start, end, 48, color, width, true)

func progress(p: Vector2, width: float, fraction: float, color: Color, thickness := 6.0) -> void:
	box(p.x, p.y, width, thickness, Color("415463"))
	if fraction > 0:
		box(p.x, p.y, width * clampf(fraction,0,1), thickness, color)

func _line(path: Array, ink: Color, weight := 3.4) -> void:
	var points := PackedVector2Array()
	for i in range(0, path.size(), 2):
		points.push_back(Vector2(path[i], path[i+1]))
	draw_polyline(points, ink, weight, true)

func glyph(key: String, p: Vector2, ink := WHITE, factor := 1.0) -> void:
	draw_set_transform(p, 0, Vector2.ONE * factor)
	var o := Vector2.ZERO
	match key:
		"ads":
			for i in 4:
				draw_set_transform(p,i*PI/2,Vector2.ONE*factor)
				_line([-16,-7,-16,-16,-7,-16],ink)
			arc(o,7,0,TAU,ink,3)
		"scope", "fire":
			arc(o, 14, 0, TAU, ink, 3)
			if key == "scope":
				_line([-20,0,20,0],ink,2)
				_line([0,20,0,-20],ink,2)
			else:
				for i in 4:
					var unit := Vector2.from_angle(i * PI / 2)
					draw_line(unit * 8, unit * 21, ink, 3.5, true)
				draw_circle(o, 4,ink,true,-1,true)
		"crouch", "sprint", "jump":
			var jump := key == "jump"
			var run := key == "sprint"
			draw_circle(Vector2(4,-13 if not jump else -10),4.5,ink,true,-1,true)
			if jump:
				_line([-14,-2,-5,5,0,-2,8,-2,15,-15],ink)
				_line([3,-3,-2,10,-12,9,-14,17],ink,5)
				_line([0,6,7,12,17,10],ink)
			elif run:
				_line([-12,-3,-5,-9,5,-5,10,0,15,-5],ink)
				_line([2,-6,-5,4,7,8,6,18],ink,5)
				_line([-3,2,-9,11,-18,9],ink)
				_line([-21,3,-13,3],ink,2)
			else:
				_line([1,-6,-6,2,4,3,15,2],ink)
				_line([0,-6,-10,6,5,6,10,16],ink,5)
				_line([-9,6,-3,14,-16,14],ink,4)
		"reload":
			arc(o,14,-2.16,2.5,ink,3.6)
			_line([-9,-20,-11,-10,-1,-9],ink)
			_line([-5,7,-5,-4,-2,-7,1,-4,1,7],ink,2.6)
		"switch":
			_line([-17,-6,14,-6,5,-15],ink)
			_line([17,6,-14,6,-5,15],ink)
		"wall":
			_line([-17,14,-17,-9,-8,-15,8,-15,17,-9,17,14,8,8,-8,8,-17,14],ink)
			_line([-8,-14,-8,7],ink,2)
			_line([8,-14,8,7],ink,2)
		"grenade":
			_line([-11,1,-4,-8,5,-8,12,1,10,11,4,15,-5,15,-11,11,-11,1],ink)
			_line([-3,-9,-3,-15,6,-15,15,-5],ink)
			_line([0,-5,0,13],ink,2.2)
			_line([-10,4,10,4],ink,2.2)
		"revive":
			box(-5,-17,10,34,ink)
			box(-17,-5,34,10,ink)
		"menu":
			for y in [-8,0,8]:
				box(-12,y-1.6,24,3.2,ink)
		"coins":
			arc(o,13,0,TAU,ink,3)
			_line([5,-5,-2,-5,-5,-2,-5,3,-2,6,5,6],ink)
		"close":
			_line([-10,-10,10,10],ink)
			_line([-10,10,10,-10],ink)
		"next":
			_line([-5,-9,4,0,-5,9],ink)
	draw_set_transform(Vector2.ZERO)

func silhouette(code: String, p: Vector2, ink: Color, scale_factor := 1.0) -> void:
	draw_set_transform(p,0,Vector2.ONE * scale_factor)
	var short := code in ["ump","mp40"]
	var long := code == "awm"
	var tip := 40 if short else 66
	box(-52,-6,86,11,ink)
	box(23,-5,tip-23,5,ink)
	box(tip-1,-6,7,7,ink)
	box(-62,-6,14,16,ink)
	slash(-28,1,10,15,ink,5)
	if short or code == "mag7":
		slash(-4,0,11,19,ink, -4 if code == "mp40" else 2)
		box(13,5,11,5,ink)
	elif not long:
		box(9,0,27 if code == "m1887" else 36,7,ink)
		box(32,1,29,3,ink)
	else:
		box(-26,-15,38,6,ink)
		box(-20,-10,22,6,ink)
		box(9,-17,8,10,ink)
		box(-4,2,15,10,ink)
	if not long:
		box(-27,-10,13,4,ink)
		box(26,-10,4,4,ink)
	for x in range(8,25,5):
		box(x,-4,2,4,INK)
	draw_set_transform(Vector2.ZERO)
