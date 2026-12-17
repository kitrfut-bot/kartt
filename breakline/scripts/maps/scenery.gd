extends "res://scripts/maps/geometry.gd"

const Geometry := preload("res://scripts/maps/geometry.gd")
const TEAMS := [Color("f56529"), Color("10aec6")]
const STEEL := Color("283d4b")
const BLUE := Color("546d7b")
const ALLOY := Color("a4b6bb")
const PAINT := Color("f4f1dc")
const GOLD := Color("ffb534")
const GLASS := Color("184363")
const TITLE := ["BREAKWATER", "SWITCHYARD"]

var _bounds: Vector2
var _line: Color
var _team: int
var _index: int
var _root: Node3D
var _font: Font
var _trim := Geometry.new()

func begin(parent: Node3D, extents: Vector2, index: int) -> void:
	_root = parent
	_bounds = extents
	_index = index
	_font = load("res://assets/fonts/BarlowCondensed-Bold.ttf")

func side(transform: Transform3D, team: int) -> void:
	frame = transform
	_trim.frame = frame
	_team = team
	_line = TEAMS[team]
	_lanes()

func block(kind: String, center: Vector3, size: Vector3) -> void:
	if is_zero_approx(center.y - size.y * 0.5):
		_floor_mark(center.x, center.z, size.x+0.16, size.z+0.16, BLUE, 0.01)
	match kind:
		"deck":
			_deck(center, size)
		"seawall":
			_boundary(center, size)
		"freight":
			_freight(center, size)
		"crate":
			_crate(center, size)
		"office", "coach":
			_glazing(kind, center, size)
		"joint":
			box(center, size, STEEL)
		"gantry":
			_support(center, size)
		"girder":
			_bridge(center, size)
		"barrier":
			_barrier(center, size)
		"wall", "station", "roof":
			_terminal(kind, center, size)

func finish(parent: Node3D, team: int) -> void:
	_harbor()
	if team == 1:
		attach(parent, "Structure")
		_trim.attach(parent, "PaintAndTrim", true, false)

func _floor_mark(x: float, z: float, w: float, d: float, color: Color, height := 0.006) -> void:
	var p := Vector3(x, height, z)
	var a := Vector3.RIGHT*w*0.5
	var b := Vector3.FORWARD*d*0.5
	_trim.quad(p-a-b, p+a-b, p+a+b, p-a+b, color)

func _sign(text: String, origin: Vector3, yaw: float, size: float, color := PAINT) -> void:
	var sign := Label3D.new()
	sign.text = text
	sign.font = _font
	sign.font_size = 80
	sign.pixel_size = size/80.0
	sign.outline_size = 0
	sign.modulate = color
	sign.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	sign.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sign.transform = frame * Transform3D(Basis(Vector3.UP, yaw), origin)
	_root.add_child(sign)

func _deck(center: Vector3, size: Vector3) -> void:
	var surface := Color("839098") if _index == 0 else Color("a8a9a3")
	box(center, size, surface)
	for i in range(-4, 5):
		_floor_mark(i*4.0, 0, 0.03, size.z, surface.darkened(0.22), 0.001)
		_floor_mark(0, i*4.0, size.x, 0.03, surface.darkened(0.22), 0.001)
		for j in range(-4, 5):
			_floor_mark(i*4.0, j*4.0, 0.055, 0.43, BLUE, 0.002)
			_floor_mark(i*4.0, j*4.0, 0.43, 0.055, BLUE, 0.002)
	for radius in [5.5, 5.8]:
		_trim.ring(Vector3.UP*0.004, radius, radius-0.08, PAINT)

func _lanes() -> void:
	var z := _bounds.y
	var x := _bounds.x
	for s in [-1, 1]:
		_floor_mark(s*(x-1.4), z*0.5, 0.22, z, STEEL)
		_floor_mark(s*(x-1.05), z*0.5, 0.08, z, GOLD)
		_floor_mark(s*6.55, z-5, 0.15, 10, PAINT)
		for i in 7:
			_floor_mark(s*(x-0.5), i*3.0+0.5, 0.86, 0.34, GOLD)
		for i in 3:
			var p := Vector3(s*5.5, 0.009, z-5.7-i*0.9)
			var edge := Vector3.BACK*0.29
			var left := p+Vector3(-0.6, 0, 0.4)
			var right := p+Vector3(0.6, 0, 0.4)
			_trim.quad(p, p+edge, right+edge, right, PAINT)
			_trim.quad(left, left+edge, p+edge, p, PAINT)
	_floor_mark(0, z-5.4, 7.6, 0.14, PAINT)
	_floor_mark(0, z-5.1, 7.6, 0.25, _line)
	for i in range(-3, 4):
		_floor_mark(i, z-2.0, 0.58, 0.15, PAINT)

func _boundary(c: Vector3, size: Vector3) -> void:
	var width := maxf(size.x, size.z)
	var face := size.z > size.x
	var inward := -PI*0.5 if face else PI
	var tint := Color("8ea5b2") if _index == 0 else Color("c5c0ac")
	box(c, size, tint)
	var prev := _trim.frame
	_trim.frame *= Transform3D(Basis(Vector3.UP, inward), c-Vector3.UP*c.y)
	_trim.box(Vector3(0, 0.4, 0.24), Vector3(width, 0.8, 0.12), BLUE)
	_trim.box(Vector3(0, 3.69, 0.24), Vector3(width, 1.04, 0.1), STEEL)
	_trim.box(Vector3(0, 4.33, 0.24), Vector3(width, 0.24, 0.13), _line)
	for i in range(-4, 5):
		_trim.box(Vector3(i*4, 2.24, 0.27), Vector3(0.18, 4.45, 0.18), ALLOY)
		_trim.box(Vector3(i*4+0.32, 2.0, 0.25), Vector3(0.018, 2.45, 0.05), BLUE)
		if not face and abs(i) <= 1:
			continue
		_trim.box(Vector3(i*4, 3.64, 0.32), Vector3(0.22, 0.83, 0.14), _line)
	_trim.frame = prev
	if not face:
		_trim.box(Vector3(0, 3.67, _bounds.y-0.13), Vector3(6.5, 1.07, 0.09), STEEL)
		_sign(TITLE[_index], Vector3(0, 3.67, _bounds.y-0.2), PI, 1.05)
	else:
		_sign("0%d" % (_team+1), Vector3(_bounds.x-0.09, 2, -2), -PI*0.5, 2.5, STEEL)

func _freight(c: Vector3, size: Vector3) -> void:
	var long_x := size.x > size.z
	var length := maxf(size.x, size.z)
	var width := minf(size.x, size.z)
	var tint := _line if long_x else Color("416393")
	box(c, size, tint)
	var prev := _trim.frame
	_trim.frame *= Transform3D(Basis(Vector3.UP, 0.0 if long_x else PI*0.5), c)
	for s in [-1, 1]:
		var z: float = s*width*0.5
		var x: float = s*length*0.5
		_trim.box(Vector3(0, s*1.16, 0), Vector3(length+0.08, 0.18, width+0.1), tint.darkened(0.32))
		_trim.box(Vector3(0, s*1.16, z), Vector3(length, 0.038, 0.125), ALLOY)
		for i in range(-9, 10):
			_trim.box(Vector3(i*0.365, 0, z), Vector3(0.18, 2.17, 0.08), tint.darkened(0.115))
		for t in [-1, 1]:
			_trim.box(Vector3(x, t*1.125, z), Vector3(0.16, 0.24, 0.18), STEEL)
			_trim.box(Vector3(x, 0, t*0.62), Vector3(0.06, 2.14, 1.18), tint.darkened(0.14))
			_trim.box(Vector3(x, 0, t*0.37), Vector3(0.125, 2.2, 0.085), ALLOY)
			_trim.box(Vector3(x, -0.3, t*0.37), Vector3(0.17, 0.13, 0.39), STEEL)
			_trim.box(Vector3(s*3.56, 0, t*width*0.5), Vector3(0.14, 2.3, 0.16), tint.darkened(0.24))
		_trim.box(Vector3(s*2.62, 0.52, z+s*0.05), Vector3(1.28, 0.8, 0.035), STEEL)
		_trim.box(Vector3(s*2.61, 0.03, z+s*0.05), Vector3(1.28, 0.13, 0.035), GOLD)
		if s < 0:
			for k in 4:
				_trim.box(Vector3(s*(2.32+k*0.17), 0.51, z+s*0.073), Vector3(0.072, 0.38, 0.018), ALLOY)
		for j in 3:
			_trim.box(Vector3(-s*(2.95-j*0.49), 0, z+s*0.056), Vector3(0.27, 1.55, 0.03), PAINT, Basis(Vector3.BACK, -0.32))
	_trim.frame = prev
	if long_x:
		_sign("B–%02d" % (_team+1), c+Vector3(2.62, 0.52, width*0.5+0.09), 0, 0.64)
	else:
		_sign("B–%02d" % (_team+1), c+Vector3(width*0.5+0.09, 0.52, -2.62), PI*0.5, 0.64)

func _crate(c: Vector3, size: Vector3) -> void:
	var tint := Color("687c82") if _index == 0 else Color("bec1b2")
	box(c, size, tint)
	for s in [-1, 1]:
		var z: float = s * size.z*0.5
		var x: float = s * (size.x*0.5-0.15)
		_trim.box(c+Vector3.UP*s*(size.y-0.16)*0.5, Vector3(size.x+0.05, 0.18, size.z+0.05), STEEL)
		_trim.box(c+Vector3.RIGHT*x, Vector3(0.2, size.y+0.035, size.z+0.065), BLUE)
		_trim.box(c+Vector3(0, 0.04, z), Vector3(size.x-0.72, size.y-0.6, 0.05), tint.darkened(0.14))
		_trim.box(c+Vector3(0, size.y*0.5-0.17, z), Vector3(0.48, 0.17, 0.08), GOLD)
		_trim.box(c+Vector3(s*size.x*0.5, 0.0, 0), Vector3(0.045, size.y-0.48, 0.26), STEEL)
		if size.y > 1:
			for j in 3:
				_trim.box(c+Vector3(-0.15+j*0.15, -0.08, z+s*0.035), Vector3(0.085, 0.23, 0.018), ALLOY, Basis(Vector3.BACK, -0.37))
		for t in [-1, 1]:
			_trim.box(c+Vector3(x, size.y*0.5-0.07, t*size.z*0.5), Vector3(0.23, 0.16, 0.095), ALLOY)

func _support(c: Vector3, size: Vector3) -> void:
	box(c, size, Color("ea5922"))
	for s in [-1, 1]:
		_trim.box(c+Vector3.RIGHT*s*0.73, Vector3(0.18, size.y+0.015, 1.63), Color("b5432b"))
		_trim.box(c+Vector3.BACK*s*0.786, Vector3(0.87, 2.2, 0.04), Color("d24726"))
		for i in 3:
			_trim.box(c+Vector3(0, i*0.34-0.35, s*0.82), Vector3(0.64, 0.15, 0.035), PAINT, Basis(Vector3.BACK, 0.32))
	for y in [0.4, 1.0, 4.9]:
		_trim.box(Vector3(c.x, y, c.z), Vector3(1.63, 0.34, 1.65), STEEL if y != 1.0 else GOLD)

func _bridge(c: Vector3, size: Vector3) -> void:
	box(c, size, Color("e66a2b") if _index == 0 else PAINT)
	_trim.box(c-Vector3.UP*size.y*0.43, Vector3(size.x, 0.16, size.z+0.1), STEEL)
	_trim.box(c, Vector3(size.x, 0.24, size.z+0.04), GOLD if _index == 0 else _line)
	for i in int(size.x/1.5):
		_trim.box(c+Vector3(i*1.5-size.x/2+0.75, 0, 0), Vector3(0.12, size.y+0.05, size.z+0.08), BLUE)

func _barrier(c: Vector3, size: Vector3) -> void:
	box(c, size, ALLOY)
	_trim.box(c+Vector3.UP*0.42, Vector3(size.x+0.04, 0.33, size.z+0.04), STEEL)
	for i in int(size.x/0.51):
		_trim.box(c+Vector3(i*0.51-size.x/2+0.25, 0.42, 0), Vector3(0.21, 0.26, size.z+0.06), GOLD, Basis(Vector3.BACK, -0.32))

func _terminal(kind: String, c: Vector3, size: Vector3) -> void:
	var roof := kind == "roof"
	var tint := _line if roof else Color("d3daca")
	if kind == "station" and size.x > 6:
		tint = Color("49606e")
		_sign(TITLE[1], c+Vector3(0, 0.15, size.z*0.5+0.055), 0, 1.0)
		for s in [-1, 1]:
			for t in [-1, 1]:
				var arm := Vector3(s*2.82, 0.15+t*0.21, size.z*0.5+0.024)
				_trim.box(c+arm, Vector3(0.63, 0.15, 0.035), _line, Basis(Vector3.BACK, -s*t*0.82))
	box(c, size, tint)
	for s in [-1, 1]:
		_trim.box(c+Vector3.UP*s*(size.y-0.1)*0.5, Vector3(size.x+0.06, 0.14, size.z+0.06), STEEL)
	if roof:
		for s in [-1, 1]:
			var lamp := c+Vector3(1.65*s, -size.y*0.5-0.03, 0)
			_trim.box(lamp, Vector3(0.16, 0.05, size.z-1.6), PAINT)
		return
	var long_z := size.z > size.x
	for s in [-1, 1]:
		var rim: Vector3 = Vector3.RIGHT*s*(size.x*0.5-0.065)
		var band := Vector3(0.18, size.y+0.05, size.z+0.1)
		if long_z:
			rim = Vector3.BACK*s*(size.z*0.5-0.065)
			band = Vector3(size.x+0.1, size.y+0.05, 0.18)
		_trim.box(c+rim, band, BLUE)
	_trim.box(c-Vector3.UP*(size.y*0.5-0.47), Vector3(size.x+0.08, 0.32, size.z+0.08), _line)
	if size.y >= 3:
		_trim.box(c+Vector3.UP*(size.y*0.5-0.35), Vector3(size.x+0.08, 0.32, size.z+0.08), _line)
		if size.z > 5:
			for i in [-1, 0, 1]:
				_trim.box(c+Vector3(0, 0, i*1.5), Vector3(size.x+0.034, size.y-1.1, 0.035), ALLOY)

func _glazing(kind: String, c: Vector3, size: Vector3) -> void:
	var rail := kind == "coach"
	box(c, size, GLASS)
	var fascia := PAINT if rail else ALLOY
	var skirt := 0.67 if rail else 0.19
	_trim.box(c+Vector3.UP*(size.y*0.5-0.09), Vector3(size.x+0.27, 0.2, size.z+0.34), fascia)
	_trim.box(c-Vector3.UP*(size.y-skirt)*0.5, Vector3(size.x+0.04, skirt+0.06, size.z+0.12), fascia)
	var count := 8 if rail else 4
	for i in range(count+1):
		_trim.box(c+Vector3((float(i)/count-0.5)*size.x, 0, 0), Vector3(0.11, size.y-0.11, size.z+0.09), BLUE)
	if rail:
		_trim.box(c-Vector3.UP*0.73, Vector3(size.x+0.065, 0.23, size.z+0.19), _line)
		for i in [-1, 1]:
			_trim.box(c+Vector3(i*3, -0.23, 0), Vector3(1.25, 1.96, size.z+0.24), STEEL)
			_trim.box(c+Vector3(i*3, 0.21, 0), Vector3(1.06, 1.04, size.z+0.28), Color("477897"))
	else:
		for i in range(-2, 3):
			_trim.box(c+Vector3(0, 0, i*1.2), Vector3(size.x+0.07, 1.2, 0.09), BLUE)

func silo(base: Vector3, radius: float, height: float) -> void:
	cylinder(base, radius, height, Color("d9dbc8"), 32)
	for y in [0.0, 3.9, 5.1]:
		_trim.cylinder(base+Vector3.UP*y, radius+0.04, 0.31, STEEL, 32)
	_trim.cylinder(base+Vector3.UP*2.85, radius+0.02, 1.04, _line, 32)
	_trim.cylinder(base+Vector3.UP*0.33, radius+0.02, 0.2, GOLD, 32)
	_sign("0%d" % (_team+1), base+Vector3(0, 1.74, radius+0.06), 0, 1.85, STEEL)

func _harbor() -> void:
	var base := Vector3(-_bounds.x-7, 0, -6)
	_trim.box(base+Vector3.UP*5, Vector3(7, 10, 9), ALLOY)
	_trim.box(base+Vector3.UP*8.6, Vector3(7.2, 1.6, 9.2), GLASS)
	_trim.box(base+Vector3.UP*9.74, Vector3(7.75, 0.28, 9.7), PAINT)
	_trim.box(base+Vector3.UP*7.4, Vector3(7.4, 0.57, 9.5), _line)
	_trim.box(base+Vector3.UP*10.4, Vector3(4, 1.4, 3.5), BLUE)
	_trim.cylinder(base+Vector3.UP*11, 0.08, 3.5, STEEL, 6)
	for i in range(-2, 3):
		_trim.box(base+Vector3(0, 8.6, i*1.6), Vector3(7.32, 1.7, 0.13), BLUE)
	if _index == 0:
		_crane(Vector3(8, 0, _bounds.y+8), 1.0)
		_crane(Vector3(-_bounds.x-11, 0, 9.5), 0.82)
	else:
		_observatory(Vector3(-7.5, 0, _bounds.y+6))
		_palm(Vector3(10, 0, _bounds.y+2), 8.7)
		_palm(Vector3(14, 0, _bounds.y+3), 7.2)
		_palm(Vector3(-_bounds.x-2, 0, 5), 9.6)
		_palm(Vector3(-_bounds.x-2.5, 0, 10.5), 7.3)

func _crane(p: Vector3, scale: float) -> void:
	var crane := Color("df5828")
	var frame_before := _trim.frame
	_trim.frame *= Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*scale), p)
	for s in [-1, 1]:
		_trim.beam(Vector3(s*5.9, 0, 0), Vector3(s*1.1, 16, 0), 0.68, crane)
		_trim.beam(Vector3(s*1.1, 16, 0), Vector3(s*10.2, 10.9, 0), 0.09, STEEL)
		_trim.beam(Vector3(s*1.1, 16, 0), Vector3(s*6.7, 10.9, 0), 0.08, STEEL)
		_trim.box(Vector3(-7.8+s*0.75, 8.6, 0), Vector3(0.06, 4, 0.06), STEEL)
	_trim.box(Vector3.UP*16, Vector3(3.6, 0.84, 1.8), crane)
	_trim.box(Vector3.UP*10.7, Vector3(22, 0.85, 1.9), crane)
	_trim.box(Vector3.UP*11.2, Vector3(22.2, 0.21, 2.1), GOLD)
	_trim.box(Vector3(-7.8, 6.8, 0), Vector3(2.5, 0.46, 1.26), BLUE)
	_trim.box(Vector3(7, 10.3, 0), Vector3(4.7, 2.35, 2.35), PAINT)
	_trim.box(Vector3(7, 10.5, 0), Vector3(4.82, 0.77, 2.42), GLASS)
	_trim.frame = frame_before

func _observatory(p: Vector3) -> void:
	_trim.cylinder(p, 2.0, 10.7, ALLOY)
	_trim.cylinder(p+Vector3.UP*8.9, 2.12, 0.73, _line)
	_trim.cylinder(p+Vector3.UP*10.7, 3.4, 0.55, BLUE)
	_trim.cylinder(p+Vector3.UP*11.25, 3.18, 1.66, GLASS)
	_trim.cylinder(p+Vector3.UP*12.9, 3.48, 0.49, PAINT)
	_trim.cylinder(p+Vector3.UP*13.35, 0.13, 3.3, STEEL, 8)
	for i in 12:
		var unit := Vector3.RIGHT.rotated(Vector3.UP, i*TAU/12)
		_trim.box(p+unit*3.22+Vector3.UP*12, Vector3(0.13, 1.9, 0.13), BLUE)

func _palm(p: Vector3, h: float) -> void:
	var crown := p+Vector3(0.8, h, -0.7)
	_trim.beam(p, crown, 0.33, Color("8b6a45"))
	for j in 10:
		var axis := Vector3.RIGHT.rotated(Vector3.UP, j*TAU/10+h)
		var side := axis.cross(Vector3.UP)*0.64
		var mid := crown+axis*1.8+Vector3.UP*(1.52-j%2*0.9)
		var tip := crown+axis*(3.2+j%3*0.52)+Vector3.DOWN*(j%2*1.8)
		for s in [-1, 1]:
			var color := Color("458443") if s == -1 else Color("88b53b")
			var edge: Vector3 = mid+side*s-Vector3.UP*0.49
			_trim.quad(crown, mid, tip, edge, color)
			_trim.quad(crown, edge, tip, mid, color)
