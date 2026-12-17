extends Node3D

const Daylight := preload("res://scripts/maps/daylight.gd")
const Geometry := preload("res://scripts/maps/geometry.gd")
const INK := Color("1b2b3a")
const PANEL := Color("617887")
const SILVER := Color("c6d5d9")
const PAINT := Color("ffaf29")
const LIME := Color("c4fc48")

func _ready() -> void:
	Daylight.install(self, true)
	_deck()
	_pad()
	_gulls()

func _pad() -> void:
	var pad := Geometry.new()
	pad.cylinder(Vector3.DOWN*0.124, 1.065, 0.065, INK, 80)
	pad.cylinder(Vector3.DOWN*0.079, 1.023, 0.034, PANEL, 80)
	pad.cylinder(Vector3.DOWN*0.046, 1.01, 0.029, INK, 80)
	pad.cylinder(Vector3.DOWN*0.018, 0.945, 0.016, Color("354a5c"), 80)
	pad.ring(Vector3.ZERO, 0.945, 0.932, SILVER, 0, TAU, 80)
	pad.ring(Vector3.ZERO, 0.918, 0.916, INK, 0, TAU, 80)
	pad.ring(Vector3.ZERO, 0.76, 0.754, PANEL, 0, TAU, 80)
	for j in 8:
		var t := float(j) / 8.0
		pad.ring(Vector3.DOWN*0.001, 0.48-t*0.48, 0.42-t*0.48, Color("354a5c").lerp(INK, t*0.72), 0, TAU, 36)
		pad.ring(Vector3.DOWN*0.11, 1.165-t*0.1, 1.1525-t*0.1, Color("6b808f").lerp(INK, t), 0, TAU, 80)
	var accents := Geometry.new()
	for i in 12:
		var a := i * TAU / 12.0
		pad.ring(Vector3.ZERO, 0.889, 0.843, PANEL, a+0.014, a+0.5, 8)
		for j in 6:
			var at := a+j*0.087
			pad.ring(Vector3.ZERO, 0.825, 0.792 if j == 0 else 0.81, SILVER, at, at+0.008, 2)
		if i % 3 == 1:
			accents.ring(Vector3.UP*0.002, 0.889, 0.843, LIME, a+0.014, a+0.5, 8)
			accents.ring(Vector3.DOWN*0.015, 1.005, 0.964, LIME, a-0.14, a+0.65, 12)
		else:
			pad.ring(Vector3.DOWN*0.015, 0.997, 0.955, SILVER, a+0.01, a+0.501, 8)
	pad.attach(self, "ReadyPad")
	accents.attach(self, "EdgeLights", false, false)

func _deck() -> void:
	var deck := Geometry.new()
	deck.box(Vector3(0, -0.31, -1), Vector3(16, 0.34, 7), INK)
	for i in range(-6, 7):
		for j in 5:
			var p := Vector3(i*1.42, -0.139, -3.79+j*1.42)
			var shade := Color("758997") if (i+j)%2 else Color("708695")
			deck.box(p, Vector3(1.411, 0.032, 1.411), shade)
			for s in [-1, 1]:
				for t in [-1, 1]:
					deck.cylinder(p+Vector3(s*0.636, 0.015, t*0.636), 0.023, 0.003, PANEL, 6)
	for side in [-1, 1]:
		deck.frame = Transform3D(Basis(Vector3.UP, side*0.215), Vector3(side*1.52, 0, 0))
		deck.box(Vector3(0, -0.122, 0), Vector3(0.094, 0.006, 9.6), SILVER)
		deck.box(Vector3(side*0.355, -0.122, 0), Vector3(0.55, 0.006, 9.6), PANEL)
		for i in range(-6, 4):
			deck.box(Vector3(side*0.162, -0.117, i*0.71), Vector3(0.09, 0.006, 0.38), SILVER)
	deck.frame = Transform3D.IDENTITY
	deck.box(Vector3(0, -0.112, -4.23), Vector3(16, 0.028, 0.36), INK)
	for i in range(-14, 15):
		deck.box(Vector3(i*0.48, -0.096, -4.23), Vector3(0.18, 0.006, 0.36), PAINT, Basis(Vector3.UP, 0.39))
	for side in [-1, 1]:
		for i in 4:
			var p := Vector3(side*(1.96+i*1.47), -0.12, -3.93)
			deck.box(p+Vector3.UP*0.07, Vector3(0.29, 0.14, 0.29), INK)
			deck.box(p+Vector3.UP*0.28, Vector3(0.134, 0.52, 0.134), PANEL)
			deck.box(p+Vector3.UP*0.45, Vector3(0.14, 0.09, 0.14), PAINT)
			deck.box(p+Vector3.UP*0.59, Vector3(0.17, 0.12, 0.17), INK)
			if i == 3:
				continue
			for j in 8:
				var u := j/8.0
				var v := (j+1)/8.0
				var a := p + Vector3(side*1.47*u, 0.59-0.15*sin(u*PI), 0)
				var b := p + Vector3(side*1.47*v, 0.59-0.15*sin(v*PI), 0)
				deck.beam(a, b, 0.033, INK)
	deck.attach(self, "FerryDeck")

func _gulls() -> void:
	var flock := Geometry.new()
	for p: Vector3 in [Vector3(-3.8, 4, -22), Vector3(-4.9, 4.55, -23), Vector3(-4.15, 4.8, -24), Vector3(4.1, 4.5, -26), Vector3(5, 4.25, -26)]:
		for s in [-1, 1]:
			var mid := p+Vector3(s*0.19, 0.11, 0)
			var tip := p+Vector3(s*0.41, 0.06, 0)
			var width := Vector3.DOWN*0.043
			if s == 1:
				flock.quad(p+width, mid+width, tip, mid, INK)
			else:
				flock.quad(mid, tip, mid+width, p+width, INK)
	var birds := flock.attach(self, "Terns", false, false)
	var drift := birds.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	drift.tween_property(birds, "position", Vector3(0.52, 0.45, 0), 11.0)
	drift.tween_property(birds, "position", Vector3.ZERO, 11.0)
