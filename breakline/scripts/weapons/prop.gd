extends Node3D

const Facets = preload("res://assets/models/facets.gd")
const Kit = preload("res://scripts/player/runner_kit.gd")
const INK := Color("10141f")
const FRAME := Color("253043")
const EDGE := Color("56647c")
const BONE := Color("ebe9dc")
const SIGNAL := Color("75ffff00")
const FLARE := Color("ffbb3600")
const SIDE := Vector3(0, PI / 2, 0)
const AXIS := Vector3(-PI / 2, 0, 0)

@export var spec: Resource
@export var paint: Color
@export var reach: float
@export var support: Vector3

var _shell: MeshInstance3D
var _cell: MeshInstance3D
var _flash: MeshInstance3D
var _arms: Array[Dictionary] = []
var _arm_team := -1
var _flash_left := 0.0
var _kick := 0.0
var _reload := 0.0


func _ready() -> void:
	process_priority = -5
	_shell = Facets.attach(self, spec.id, _build_shell)
	_cell = Facets.attach(_shell, spec.id + "_charge", _build_cell)
	_flash = Facets.attach(_shell, "Pulse", _build_flash)
	_flash.position = Vector3(0, .09, -reach)
	_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash.hide()
	set_process(false)
	if _arm_team >= 0:
		_prepare_viewmodel()
	elif get_parent() is Camera3D:
		set_first_person(0)


func set_first_person(team: int) -> void:
	if _arm_team == team:
		return
	_arm_team = team
	for arm in _arms:
		arm.glove.free()
		arm.cuff.free()
	_arms.clear()
	var kit := Kit.new(team)
	for s in [-1,1]:
		var glove := kit.make(self, "glove", s)
		var cuff := kit.make(self, "cuff", s)
		glove.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cuff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_arms.append({"glove":glove, "cuff":cuff})
	if _shell:
		_prepare_viewmodel()


func _prepare_viewmodel() -> void:
	_shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_update_arms()


func _update_arms() -> void:
	for i in _arms.size():
		var arm := _arms[i]
		var elbow := Vector3(.154,-.175,.332) if i == 1 else Vector3(-.245,-.264,.07)
		var hand := _shell.transform * (Vector3.ZERO if i == 1 else offhand())
		var reach_vector := hand - elbow
		var basis := Basis(Quaternion(Vector3.DOWN,reach_vector.normalized()))
		basis.y *= reach_vector.length() / .293
		arm.cuff.transform = Transform3D(basis,elbow)
		arm.glove.transform = Transform3D(_shell.basis,hand)


func offhand() -> Vector3:
	if _reload == 0:
		return support
	var take := smoothstep(.1,.65,sin(_reload * PI))
	return support.lerp(_cell.position + Vector3(-.038,-.069,-.134),take)


func fire() -> void:
	_reload = 0.0
	_kick = 1.0
	_flash.rotation.z = randf() * TAU
	_flash_left = .04
	_process(0.0)
	set_process(true)


func reload_weapon() -> void:
	_reload = 1.0
	_flash_left = 0.0
	_kick = 0.0
	set_process(true)


func _process(delta: float) -> void:
	_kick = maxf(0.0, _kick - delta / clampf(spec.interval * 0.8, .085, .27))
	_reload = maxf(0.0, _reload - delta / spec.reload_time)
	var pulse := sin(PI * _reload)
	var jump := sqrt(spec.recoil) * _kick * _kick
	_shell.position = Vector3(0, -pulse * .065, .25 * jump + .065 * pulse)
	_shell.rotation = Vector3(.61 * jump + .32 * pulse, .24 * pulse, -.58 * pulse)
	var swap := smoothstep(.35, 1, pulse)
	_cell.position.y = -.16 * swap
	match spec.id:
		"mag7":
			_cell.rotation.x = swap * .37
			_cell.position.x = -.08 * swap
		"m1887":
			_cell.position.x = -.12 * swap
			_shell.rotation.z -= .36 * pulse
		"m590":
			_cell.position.z = .094 * swap
		"awm":
			_shell.rotation.x -= .19 * pulse
	_flash.visible = _flash_left > 0.0
	_flash.scale = Vector3.ONE * (.42 + 20.0 * _flash_left)
	_flash_left = maxf(0.0, _flash_left - delta)
	if not _arms.is_empty():
		_update_arms()
	if _reload == 0 and _kick == 0 and not _flash.visible:
		set_process(false)


func hand_transform() -> Transform3D:
	return _shell.transform if _shell else Transform3D.IDENTITY


func _build_shell(m: Facets) -> void:
	var id: String = spec.id
	var short := id == "mp40" or id == "mag7"
	var tail := .145 if short else .235
	if id == "m1887":
		tail = .173
	var length := reach - (.175 if id == "awm" else .075)
	match id:
		"mp40":
			m.plate(FRAME, [-tail,.016, -tail,.061, -.066,.094, -.046,.048], .051, Vector3.ZERO, SIDE)
		"mag7":
			m.plate(FRAME, [-tail,-.032, -tail,.129, -.021,.126, .014,.02, -.072,-.021], .093, Vector3.ZERO, SIDE)
			m.plate(paint, [-tail,.005, -tail,.062, -.064,.062, -.078,.029], .097, Vector3.ZERO, SIDE)
		"m1887":
			m.plate(paint, [-tail,.041, -tail,.127, -.058,.134, .018,.013, -.049,-.021], .055, Vector3.ZERO, SIDE)
		_:
			m.plate(FRAME, [-tail,.022, -tail,.113, -.075,.123, .04,.07, -.028,.049, -.142,.058], .063, Vector3.ZERO, SIDE)
	m.box(INK, Vector3(0,.063,tail), Vector3(.069,.13,.029), Vector3(-.09,0,0),.01)
	if id != "mp40":
		m.box(paint, Vector3(0,.103,tail-.031), Vector3(.067,.028,.05), Vector3.ZERO,.009)
		m.box(INK, Vector3(0,.121,tail*.48), Vector3(.052,.015,tail*.63), Vector3.ZERO,.009)
		for i in 3:
			m.box(paint, Vector3(0,.13,tail*.36+i*.019), Vector3(.035,.005,.01))
	m.plate(INK, [-.06,-.088, -.027,.07, .025,.043, -.007,-.088], .043, Vector3.ZERO, SIDE)
	m.plate(INK, [-.079,.044, -.068,.127, .055,.151, .19,.146, length,.117,
		length,.057, .165,.022, .019,.023], .082, Vector3.ZERO, SIDE)
	m.plate(paint, [-.072,.071, -.074,.102, .022,.141, .183,.14, .147,.07, .064,.055], .093, Vector3.ZERO, SIDE)
	m.plate(BONE, [-.061,.07, -.028,.105, .058,.105, .042,.083, .016,.07], .096, Vector3.ZERO, SIDE)
	m.box(FRAME, Vector3(0,.105,-length), Vector3(.069,.069,.045), Vector3.ZERO,.009)
	_ring(m, EDGE, length, reach-.025, .044)
	_ring(m, INK, reach-.074, reach, .072)
	_ring(m, paint, reach-.05, reach-.035, .075)
	_ring(m, SIGNAL, reach-.016, reach-.011, .074)
	_ring(m, FRAME, reach, reach+.003, .039)
	_ring(m, INK, reach+.003, reach+.004, .025)
	_ring(m, FLARE, reach+.004, reach+.005, .012)
	if id in ["m1887", "m590"]:
		_ring(m, FRAME, .16, reach-.034, .052, .036)
		_ring(m, EDGE, reach-.092, reach-.051, .06, .036)
		if id == "m1887":
			m.plate(paint, [.15,.096, .215,.16, length,.143, length,.083], .099, Vector3.ZERO, SIDE)
			m.plate(EDGE, [.198,.006, .234,.074, length-.016,.081, length-.089,.002], .09, Vector3.ZERO, SIDE)
			m.plate(BONE, [.273,.083, .315,.126, length,.127, length,.102], .103, Vector3.ZERO, SIDE)
			m.box(INK, Vector3(0,.137,-.302), Vector3(.043,.053,.028), Vector3.ZERO,.007)
		else:
			m.plate(paint, [.209,.012, .21,.074, length-.03,.074, length-.065,.002], .083, Vector3.ZERO, SIDE)
			m.box(EDGE, Vector3(0,.099,-.365),Vector3(.09,.024,.25))
			for i in 5:
				m.box(INK, Vector3(0,.035,-.322-i*.031), Vector3(.087,.054,.012), Vector3(.25,0,0))
	elif id == "awm":
		m.plate(BONE, [.155,.065, .201,.131, length,.116, length-.108,.055], .092, Vector3.ZERO, SIDE)
		m.box(FRAME, Vector3(0,.156,-.067), Vector3(.061,.05,.131))
		_ring(m, INK, -.074, .252, .084, .207)
		_ring(m, paint, .16, .248, .104, .207)
		_ring(m, EDGE, -.085, -.02, .099, .207)
		_ring(m, INK, -.087, -.083, .082, .207)
		_ring(m, SIGNAL, -.089, -.086, .065, .207)
		_ring(m, FRAME, -.091, -.089, .053, .207)
		_ring(m, Color("29a5c400"), -.093, -.091, .045, .207)
		m.box(SIGNAL,Vector3(-.009,.214,.094),Vector3(.012,.013,.003),Vector3(0,0,-.43))
		m.box(EDGE,Vector3(0,.256,-.076),Vector3(.034,.033,.04),Vector3.ZERO,.011)
		for i in 3:
			m.box(FRAME,Vector3(0,.092,-.428-i*.031),Vector3(.095,.042,.016),Vector3(.43,0,0))
	elif id == "mag7":
		m.plate(paint, [.16,.032, .196,.173, .345,.173, length,.119, length,.003,
			.23,-.029], .121, Vector3.ZERO, SIDE)
		m.plate(FRAME, [.189,.139, .209,.152, .343,.152, .406,.096, .215,.096],
			.125, Vector3.ZERO, SIDE)
		m.box(INK,Vector3(0,.159,-.206),Vector3(.055,.085,.183),Vector3.ZERO,.008)
		m.box(SIGNAL,Vector3(0,.177,-.113),Vector3(.043,.009,.009))
		for i in 3:
			m.box(BONE,Vector3(0,.046,-.295-i*.031),Vector3(.124,.058,.014),Vector3(.43,0,0))
	else:
		m.plate(FRAME, [.152,.06, .198,.138, length,.127, length-.006,.042,
			.261,.029, .253,.064], .087, Vector3.ZERO, SIDE)
		m.plate(paint, [.23,.108, .244,.135, length,.128, length,.088, length-.056,.088],
			.091, Vector3.ZERO, SIDE)
		m.box(INK, Vector3(0,.155,-.051), Vector3(.063,.041,.088), Vector3.ZERO,.008)
		m.box(SIGNAL, Vector3(0,.16,-.006), Vector3(.038,.01,.004))
		m.box(INK, Vector3(0,.14,-length+.03), Vector3(.028,.041,.018))
		if id == "mp40":
			m.plate(BONE, [.186,.081, .217,.128, .294,.128, .258,.081], .094, Vector3.ZERO, SIDE)
			m.plate(paint, [.18,.025,.257,.076,length,.061,length,-.026,.281,-.026], .098, Vector3.ZERO, SIDE)
			m.box(FRAME, Vector3(0,.02,-.324), Vector3(.104,.031,.059), Vector3.ZERO,.009)
		else:
			for i in 2:
				m.box(BONE, Vector3(0,.071,-.313-i*.025),Vector3(.094,.056,.012),Vector3(.386,0,0))
	for i in 3:
		m.box(INK, Vector3(0,.103,-.091-i*.022), Vector3(.095,.047,.012), Vector3(.4,0,0))
	m.box(SIGNAL, Vector3(0,.088,-.003), Vector3(.098,.009,.047))
	if id not in ["mag7", "m1887"]:
		m.box(EDGE, Vector3(0,.141,-.235), Vector3(.051,.012,.126))
		for i in 5:
			m.box(INK, Vector3(0,.152,-.19-.023*i), Vector3(.055,.015,.014))
	m.box(INK, support + Vector3(0,.025,0), Vector3(.061,.056,.121), Vector3.ZERO,.008)


func _ring(m: Facets, c: Color, a: float, b: float, d: float, y := .09) -> void:
	m.loft(c, [[a,d,d], [b,d,d]], 8, Vector3(0,y,0), AXIS)


func _build_cell(m: Facets) -> void:
	if spec.id == "mag7":
		var origin := Vector3(0,-.025,-.119)
		var crosswise := Vector3(0,0,PI/2)
		m.loft(INK,[[-.079,.179,.179],[.079,.179,.179]],10,origin,crosswise)
		m.loft(EDGE,[[-.084,.141,.141],[.084,.141,.141]],10,origin,crosswise)
		m.loft(FRAME,[[-.089,.112,.112],[.089,.112,.112]],10,origin,crosswise)
		m.loft(paint,[[-.092,.057,.057],[.092,.057,.057]],8,origin,crosswise)
		return
	var h := .157
	if spec.id in ["m1887", "m590"]:
		h = .064
	elif spec.id in ["mag7", "awm"]:
		h = .111
	var width := .105 if spec.id in ["mag7", "awm"] else .067
	var p := Vector3(0,.04-h*.5,-.117-h*.12)
	m.box(FRAME, p, Vector3(.055,h,width), Vector3(.255,0,0),.01)
	m.box(INK, p + Vector3(0,-h*.5,-h*.127), Vector3(.064,.021,width+.012), Vector3(.255,0,0),.009)
	m.box(paint, p + Vector3(0,-h*.29,-h*.075), Vector3(.057,.013,width+.002), Vector3(.255,0,0),.006)


func _build_flash(m: Facets) -> void:
	m.loft(FLARE, [[0,.021,.021],[.04,.09,.09],[.18,.004,.004]], 6, Vector3.ZERO, AXIS)
	for i in 4:
		m.loft(Color("fff6a400"), [[0,.035,.035],[.12,.003,.003]], 4,
			Vector3(0,0,-.012), Vector3(-1.1,0,i*PI/2))
