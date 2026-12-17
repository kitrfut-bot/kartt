extends Node3D

const Facets = preload("res://assets/models/facets.gd")
const INK := Color("102136")
const PANEL := Color("264664")
const SIGNAL := Color("ff6626")
const FROST := Color("d6fcff")
const ICE := Color("69d6ef")
const GLOW := Color("79ffff00")

@export var wall := false


func _ready() -> void:
	if wall:
		Facets.attach(self, "Glacier", _wall)
	else:
		Facets.attach(self, "Comet", _grenade)


func _grenade(m: Facets) -> void:
	m.loft(INK, [[-.106,.075,.075],[-.076,.143,.143],[-.033,.184,.184],
		[.033,.184,.184],[.076,.143,.143],[.106,.075,.075]], 10)
	m.loft(SIGNAL, [[-.019,.19,.19],[.019,.19,.19]],10)
	m.loft(Color("ffe47900"), [[-.007,.194,.194],[.007,.194,.194]],10)
	for i in 5:
		var basis := Basis(Vector3.UP, i*TAU/5)
		m.box(PANEL, basis*Vector3(0,0,-.072),Vector3(.063,.145,.044),basis.get_euler(),.011)
		m.box(SIGNAL,basis*Vector3(0,0,-.097),Vector3(.037,.089,.01),basis.get_euler())
	m.loft(Color("fff68400"), [[.102,.062,.062],[.111,.049,.049]],8)


func _wall(m: Facets) -> void:
	m.plate(PANEL, [-1.7,0,-1.7,1.85,-1.53,2.14,-.76,2.14,-.6,2.3,
		.6,2.3,.76,2.14,1.53,2.14,1.7,1.85,1.7,0], .23)
	for i in range(-3,4):
		var x := .466*i
		var h := 2.27 - absf(x)*.15
		m.plate(ICE, [-.223,.133,-.223,h-.135,-.119,h,.112,h,.223,h-.122,
			.223,.142,.114,.026,-.119,.026], .323,Vector3(x,0,0))
		m.plate(FROST, [-.222,.38,-.222,h-.13,-.119,h,.112,h,.218,h-.117],
			.334,Vector3(x,0,0))
		m.plate(GLOW, [-.218,.44,-.218,.49,.217,h-.109,.217,h-.174],
			.35,Vector3(x,0,0))
		m.box(INK, Vector3(x,.121,0), Vector3(.44,.221,.376), Vector3.ZERO,.054)
		m.box(GLOW, Vector3(x,.144,0), Vector3(.22,.027,.381))
	m.plate(INK, [-.587,1.227,-.334,1.509,.334,1.509,.587,1.227,0,.651],.369)
	m.plate(PANEL, [-.524,1.227,-.311,1.464,.311,1.464,.524,1.227,0,.714],.38)
	for i in 3:
		m.box(GLOW if i == 1 else FROST, Vector3((i-1)*.155,1.207,0),
			Vector3(.105,.305,.394), Vector3(0,0,-.436))
