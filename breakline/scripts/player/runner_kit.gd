extends RefCounted

const Facets = preload("res://assets/models/facets.gd")
const INK := Color("0d131f")
const RUBBER := Color("1b2233")
const SLATE := Color("303c55")
const STORM := Color("516281")
const SILVER := Color("a8b7bf")
const WHITE := Color("faf5df")
const LIME := Color("cbff4700")
const CYAN := Color("44f9ff00")
const SIDE := Vector3(0, PI / 2, 0)

var primary := Color("ff5714")
var shade := Color("b83317")
var flash := Color("ff9f20")
var _team: int


func _init(team: int) -> void:
	_team = team
	if team == 1:
		primary = Color("00c3e7")
		shade = Color("10669f")
		flash = Color("48fff6")


func make(parent: Node3D, part: String, side := 0) -> MeshInstance3D:
	var key := "%s_%d_%d" % [part, _team, side]
	return Facets.attach(parent, key, Callable(self, part).bind(side))


func hood(m: Facets, _side: int) -> void:
	m.loft(shade, [
		[-.151,.203,.219,.026],[-.125,.315,.306,.03],
		[-.045,.351,.357,.041,0,primary],[.082,.336,.345,.039],
		[.146,.274,.296,.033],[.182,.167,.202,.037],[.19,.076,.085,.03,0,flash]], 12)
	m.loft(INK, [
		[-.142,.102,.097,-.069],[-.093,.216,.188,-.059],
		[.042,.289,.252,-.047],[.102,.257,.217,-.047,0,RUBBER],
		[.145,.176,.191,-.019]], 10)
	# Horizon visor: a folded, continuous light bar recessed between dark glass facets.
	var bar := [[-.136,-.104,.025],[-.114,-.146,.017],[-.052,-.179,.001],
		[0,-.187,-.004],[.052,-.179,.001],[.114,-.146,.017],[.136,-.104,.025]]
	var bands := [[-.046,-.023,INK],[-.023,-.014,Color("007c99")],
		[-.014,.012,CYAN],[.012,.016,Color("efffff00")],[.016,.04,INK],
		[.04,.067,Color("253957")],[.067,.075,STORM]]
	for i in range(1, bar.size()):
		for b in bands:
			m.quad(b[2], _visor(bar[i-1],b[0]), _visor(bar[i-1],b[1]),
				_visor(bar[i],b[1]), _visor(bar[i],b[0]))
	m.plate(RUBBER, [-.081,-.06, -.052,-.111, 0,-.137, .052,-.111,
		.081,-.06, 0,-.085], .025, Vector3(0,0,-.144))
	m.plate(STORM, [-.044,-.069, 0,-.084, .044,-.069, 0,-.1], .006, Vector3(0,0,-.159))
	m.loft(shade, [[.068,.281,.197,-.059],[.099,.319,.299,-.047],
		[.129,.269,.285,-.041,0,primary],[.162,.21,.22,-.02]], 10)
	m.plate(flash, [-.05,.116, -.029,.136, .05,.136, .029,.116], .01, Vector3(0,0,-.183))
	m.plate(WHITE, [-.021,.118, -.007,.133, .016,.133, .002,.118], .005, Vector3(0,0,-.19))
	for s in [-1,1]:
		var x: float = s * .147
		m.box(shade, Vector3(x,-.041,-.053), Vector3(.046,.136,.149), Vector3(.3,0,0), .02)
		_disc(m, RUBBER, Vector3(x,-.005,-.047), .13, .067)
		_disc(m, SLATE, Vector3(s*.18,-.005,-.047), .091, .015)
		_disc(m, flash, Vector3(s*.19,-.005,-.047), .061, .009)
		m.box(INK, Vector3(s*.195,-.005,-.047), Vector3(.005,.049,.014), Vector3(.48,0,0))
		m.box(primary, Vector3(s*.105,-.064,-.115), Vector3(.038,.09,.041), Vector3(-.18,-s*.41,s*.55),.01)
		m.box(WHITE, Vector3(s*.11,-.048,-.134), Vector3(.028,.017,.01), Vector3(-.18,-s*.41,s*.55))
	m.loft(shade, [[-.103,.06,.021],[.104,.041,.025]], 6, Vector3(0,0,.207))


func _visor(point: Array, y: float) -> Vector3:
	return Vector3(point[0], point[2]+y, point[1]+y*y*3.0)


func _disc(m: Facets, c: Color, pos: Vector3, diameter: float, width: float) -> void:
	m.loft(c, [[-width/2,diameter,diameter], [width/2,diameter,diameter]], 10,
		pos, Vector3(0,0,PI/2))


func jacket(m: Facets, _side: int) -> void:
	m.loft(INK, [[.032,.305,.243],[.16,.332,.25],[.385,.423,.287],
		[.53,.392,.201],[.624,.193,.196]],12)
	m.loft(shade, [[.117,.352,.24],[.147,.394,.289],[.186,.376,.289],
		[.237,.396,.274,.01,0,primary],[.358,.433,.301,-.005],
		[.456,.514,.288],[.514,.466,.246],[.567,.285,.2,0,0,flash]], 12)
	m.loft(RUBBER, [[.466,.277,.194],[.511,.373,.278,.009],
		[.559,.408,.32,.033],[.584,.392,.31,.055,0,shade]], 12)
	m.loft(primary, [[.492,.389,.286,.067],[.542,.455,.339,.066],
		[.568,.421,.331,.068,0,flash]], 10)
	# Open lapels, high collar, ribbed hem and tucked drawcords.
	m.plate(INK, [-.061,.143, -.086,.414, -.139,.52, .139,.52, .086,.414,
		.061,.143], .056, Vector3(0,0,-.127))
	m.box(SLATE, Vector3(0,.315,-.156), Vector3(.025,.336,.008))
	m.box(SILVER, Vector3(0,.345,-.165), Vector3(.01,.068,.008))
	for s in [-1,1]:
		m.box(shade, Vector3(s*.093,.309,-.13), Vector3(.048,.318,.042), Vector3(0,0,-s*.124),.012)
		m.box(flash, Vector3(s*.08,.309,-.155), Vector3(.012,.318,.012), Vector3(0,0,-s*.124))
		m.box(primary, Vector3(s*.126,.481,-.127), Vector3(.071,.157,.078), Vector3(.12,s*.38,-s*.51),.014)
		m.box(WHITE, Vector3(s*.103,.411,-.177), Vector3(.009,.123,.011), Vector3(-.1,0,-s*.21))
		m.box(INK, Vector3(s*.09,.355,-.173), Vector3(.016,.038,.018),Vector3(0,0,-s*.21))
		m.box(RUBBER, Vector3(s*.183,.46,-.099), Vector3(.06,.18,.065),Vector3(.46,0,s*.26),.014)
		m.box(SLATE, Vector3(s*.161,.364,-.145),Vector3(.063,.104,.038),Vector3(.02,0,-s*.22),.009)
		m.box(WHITE,Vector3(s*.154,.393,-.168),Vector3(.042,.012,.006),Vector3(0,0,-s*.22))
	m.loft(INK, [[.106,.359,.25],[.14,.397,.287]], 12)
	m.box(INK, Vector3(0,.304,-.177), Vector3(.072,.482,.029), Vector3(0,0,-.85),.012)
	m.box(STORM,Vector3(.033,.333,-.196),Vector3(.09,.076,.012),Vector3(0,0,-.85))
	m.box(INK,Vector3(.033,.333,-.204),Vector3(.065,.051,.007),Vector3(0,0,-.85))
	m.box(LIME,Vector3(.033,.333,-.208),Vector3(.047,.013,.005),Vector3(0,0,-.85))
	# Compact courier pack, with a racing slash visible in third person.
	m.box(INK,Vector3(0,.339,.154),Vector3(.33,.345,.14),Vector3(.03,0,0),.042)
	m.box(SLATE,Vector3(0,.363,.21),Vector3(.298,.255,.101),Vector3.ZERO,.04)
	m.box(RUBBER,Vector3(0,.199,.222),Vector3(.272,.073,.079),Vector3.ZERO,.02)
	for i in 3:
		m.box(primary if i != 1 else WHITE, Vector3((i-1)*.052,.374,.265),
			Vector3(.035,.137,.012),Vector3(0,0,-.44))
	m.box(CYAN, Vector3(0,.199,.265),Vector3(.103,.011,.009))


func belt(m: Facets, _side: int) -> void:
	m.loft(RUBBER, [[-.108,.255,.196],[-.026,.365,.246],[.093,.35,.248]],12)
	m.loft(INK, [[.022,.383,.26],[.098,.366,.269]],12)
	m.box(STORM,Vector3(0,.059,-.133),Vector3(.109,.074,.035),Vector3.ZERO,.01)
	m.box(INK,Vector3(0,.059,-.153),Vector3(.08,.048,.009))
	m.box(primary,Vector3(0,.059,-.16),Vector3(.047,.02,.006))
	for s in [-1,1]:
		m.box(RUBBER,Vector3(s*.136,.055,-.115),Vector3(.115,.12,.066),Vector3(0,-s*.41,0),.011)
		m.box(SLATE,Vector3(s*.141,.086,-.132),Vector3(.119,.064,.069),Vector3(0,-s*.41,0),.013)
		m.box(SILVER,Vector3(s*.155,.052,-.161),Vector3(.032,.02,.006),Vector3(0,-s*.41,0))
	m.box(flash,Vector3(-.188,-.073,-.112),Vector3(.053,.229,.016),Vector3(0,0,-.235))
	m.box(INK,Vector3(-.21,-.156,-.121),Vector3(.056,.025,.011),Vector3(0,0,-.235))


func sleeve(m: Facets, s: int) -> void:
	m.loft(shade, [
		[-.321,.115,.116],[-.287,.16,.151],[-.264,.179,.176],
		[-.238,.159,.166],[-.214,.165,.178,0,0,primary],
		[-.202,.202,.186,-.003],[-.155,.2,.202],
		[-.064,.227,.217,.002],[-.008,.216,.203],
		[.047,.166,.167,0,0,flash],[.078,.073,.083]], 10)
	m.loft(INK, [[-.165,.207,.214],[-.095,.221,.228]], 10)
	m.loft(WHITE, [[-.115,.226,.232],[-.089,.226,.232]], 10)
	m.box(RUBBER,Vector3(.008*s,-.139,-.113),Vector3(.09,.079,.025),Vector3.ZERO,.01)
	for i in 2:
		m.box(WHITE if i == 1 else flash, Vector3((i-.5)*.029,-.139,-.128),
			Vector3(.018,.043,.01),Vector3(0,0,-.43))
	if s > 0:
		m.box(STORM,Vector3(.11,-.107,0),Vector3(.028,.124,.108),Vector3(.26,0,.15),.012)
		m.box(INK,Vector3(.126,-.107,0),Vector3(.012,.108,.086),Vector3(.26,0,.15))
		m.box(primary,Vector3(.134,-.107,0),Vector3(.009,.075,.021),Vector3(-.26,0,.15))


func cuff(m: Facets, s: int) -> void:
	m.loft(RUBBER, [
		[-.302,.08,.081],[-.25,.104,.095],[-.221,.113,.111],
		[-.13,.155,.146,0,0,SLATE],[-.09,.155,.151],
		[-.073,.143,.141],[-.02,.163,.169,0,0,shade],[.044,.118,.137]], 9)
	m.loft(INK, [[-.249,.127,.12],[-.21,.129,.124]], 10)
	m.loft(primary, [[-.206,.132,.129],[-.181,.136,.136]], 10)
	m.box(INK,Vector3(s*.058,-.139,.013),Vector3(.051,.162,.098),Vector3(0,0,-s*.098),.013)
	m.box(WHITE if s == 1 else primary,Vector3(s*.081,-.136,.013),
		Vector3(.027,.123,.081),Vector3(0,0,-s*.098),.012)
	for i in 2:
		m.box(INK,Vector3(s*.096,-.166+i*.026,.02),Vector3(.015,.017,.05),Vector3(.25,0,0))
	m.box(STORM,Vector3(0,-.219,-.06),Vector3(.074,.063,.033),Vector3.ZERO,.007)
	m.box(CYAN,Vector3(0,-.219,-.08),Vector3(.051,.035,.007))


func glove(m: Facets, s: int) -> void:
	m.box(RUBBER,Vector3(s*.023,-.014,.017),Vector3(.087,.105,.119),Vector3(.18,0,.15),.021)
	m.box(SLATE,Vector3(s*.058,-.021,.01),Vector3(.027,.079,.09),Vector3(.18,0,.15),.011)
	m.box(primary,Vector3(s*.072,-.009,.016),Vector3(.012,.026,.057),Vector3(.18,0,.15))
	for i in 4:
		m.box(INK, Vector3(-s*.012,.036-i*.026,-.031+i*.003), Vector3(.089,.024,.059),
			Vector3(0,s*.2,0),.014)
		m.box(STORM,Vector3(-s*.048,.036-i*.026,-.038+i*.003),Vector3(.027,.019,.039),
			Vector3(0,s*.2,0),.006)
	m.box(SLATE,Vector3(-s*.036,.022,.031),Vector3(.049,.044,.074),Vector3(.45,0,.2),.013)


func thigh(m: Facets, s: int) -> void:
	m.loft(SLATE, [
		[-.447,.119,.131],[-.373,.156,.169],[-.323,.168,.187],
		[-.278,.164,.183],[-.178,.195,.224],[-.059,.209,.231],
		[.008,.19,.202],[.044,.123,.121]], 10)
	m.loft(INK, [[-.295,.188,.214],[-.257,.187,.215]],10)
	m.box(STORM,Vector3(.009,-.292,-.098),Vector3(.069,.046,.028),Vector3(-.15,0,.1),.005)
	m.box(INK,Vector3(.009,-.292,-.113),Vector3(.046,.029,.006))
	m.box(RUBBER,Vector3(s*.089,-.19,0),Vector3(.071,.179,.156),Vector3(.06,0,-s*.12),.023)
	m.box(INK,Vector3(s*.102,-.143,0),Vector3(.075,.071,.162),Vector3(.06,0,-s*.12),.021)
	m.box(primary,Vector3(s*.139,-.142,-.004),Vector3(.012,.02,.116),Vector3(.06,0,0))
	if s == 1:
		m.loft(STORM, [[-.187,.202,.227],[-.087,.213,.244]], 10)
		for i in 2:
			m.box(WHITE if i == 0 else primary,Vector3((i-.5)*.043,-.139,-.12),
				Vector3(.032,.071,.01),Vector3(0,0,-.31))
	m.loft(RUBBER, [[-.443,.162,.163],[-.368,.177,.196]], 10)
	m.box(INK,Vector3(0,-.401,-.082),Vector3(.151,.148,.075),Vector3(.015,0,0),.032)
	m.plate(STORM, [-.058,.049, .052,.057, .07,.009, .034,-.06,
		-.035,-.06, -.07,-.023],.025,Vector3(0,-.4,-.12))
	m.box(RUBBER,Vector3(0,-.403,-.134),Vector3(.078,.011,.01),Vector3(0,0,.12))


func shin(m: Facets, s: int) -> void:
	m.loft(RUBBER, [
		[-.427,.099,.11],[-.345,.102,.117],[-.266,.128,.141,.012],
		[-.167,.166,.181,.022,0,SLATE],[-.117,.161,.181,.024],
		[-.081,.165,.152,.02],[-.037,.138,.151],[.031,.131,.141]], 10)
	m.loft(INK, [[-.313,.143,.149],[-.263,.157,.161]], 10)
	m.loft(primary, [[-.352,.123,.139],[-.311,.133,.133]], 10)
	m.box(RUBBER,Vector3(s*.024,-.184,-.065),Vector3(.091,.182,.035),
		Vector3(.02,-s*.31,-s*.078),.014)
	m.box(flash,Vector3(s*.051,-.19,-.079),Vector3(.015,.127,.012),
		Vector3(.02,-s*.31,-s*.078))


func shoe(m: Facets, s: int) -> void:
	m.loft(INK, [[-.11,.149,.302,-.044],[-.092,.185,.333,-.053]], 12)
	m.loft(WHITE, [[-.094,.186,.338,-.052],[-.056,.188,.338,-.052],
		[-.029,.163,.315,-.057,0,SILVER],[-.013,.152,.25,-.044,0,RUBBER],
		[.044,.144,.19,-.011],[.067,.116,.151,-.011]],12)
	m.loft(primary, [[-.052,.162,.189,.006],[-.01,.18,.19,.011],
		[.037,.162,.17,.013]], 10)
	m.box(WHITE,Vector3(0,-.014,-.147),Vector3(.137,.051,.163),Vector3(-.27,0,0),.04)
	m.box(INK,Vector3(0,.025,-.111),Vector3(.102,.044,.159),Vector3(-.45,0,0),.021)
	for i in 3:
		m.box(WHITE,Vector3(0,.029+i*.015,-.158+i*.033),Vector3(.113,.012,.012))
	m.box(flash,Vector3(0,-.058,-.195),Vector3(.127,.02,.068),Vector3.ZERO,.022)
	m.box(INK,Vector3(0,.036,.085),Vector3(.05,.093,.033))
	m.box(LIME,Vector3(0,.061,.103),Vector3(.029,.037,.006))
	m.box(INK,Vector3(s*.081,-.017,-.032),Vector3(.017,.055,.136),
		Vector3(-.22,0,0),.006)
	m.box(WHITE,Vector3(s*.092,-.017,-.032),Vector3(.012,.038,.024),
		Vector3(.29,0,0))
