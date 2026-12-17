extends "res://scripts/ui/hud_art.gd"

const Controls := preload("res://scripts/player/client_controls.gd")
const Catalog := preload("res://scripts/weapons/catalog.gd")
const TYPE := {"ump":"SMG", "mp40":"SMG", "mag7":"SHOTGUN", "m590":"SHOTGUN", "m1887":"SHOTGUN", "awm":"SNIPER"}

var controls: Controls
var camera: Camera3D
var settings: Dictionary
var local_id: String
var names := {}
var state := {}
var player := {}
var tags := {}
var can_revive := false
var spectator := ""
var can_cycle := false
var fpp := false
var menu := ""
var selected := ""
var regions := {}
var _safe: Rect2
var _feed := []
var _numbers := []
var _hit := 0.0
var _head := false
var _hurt := 0.0
var _source := Vector3.ZERO
var _message := ""
var _remaining := 0.0
var _kick := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	_safe = Rect2(Vector2.ZERO, size)
	if OS.has_feature("mobile"):
		var display := DisplayServer.get_display_safe_area()
		var ratio := size / Vector2(DisplayServer.screen_get_size())
		_safe = Rect2(Vector2(display.position) * ratio, Vector2(display.size) * ratio)

func _process(delta: float) -> void:
	_hit = maxf(_hit-delta, 0)
	_hurt = maxf(_hurt-delta, 0)
	_remaining = maxf(_remaining-delta, 0)
	_kick = move_toward(_kick, 0, delta * 80)
	for list in [_feed, _numbers]:
		for i in range(list.size()-1, -1, -1):
			list[i].life -= delta
			if list[i].life <= 0:
				list.remove_at(i)
	queue_redraw()

func update_state(snapshot: Dictionary, own: Dictionary, reset: bool) -> void:
	if not reset and state.phase == "buy" and snapshot.phase == "live":
		message("ROUND %d   /   GO" % snapshot.round)
	state = snapshot
	player = own
	if reset:
		_feed.clear()
		_numbers.clear()
		_remaining = 0
		_hit = 0
		_hurt = 0
		selected = own.weapon
		menu = "buy" if state.phase == "buy" else ""
	elif menu == "buy" and state.phase != "buy":
		menu = ""

func at(point: Vector2) -> String:
	for key in regions:
		if regions[key].has_point(point):
			return key
	if menu != "" or state.is_empty() or not state.phase in ["live", "buy"]:
		return ""
	if point.x < size.x * 0.36 and point.y > size.y * 0.38:
		return "move"
	return "look"

func _name_of(id: String) -> String:
	return names.get(id, "Runner").left(14)

func message(label: String) -> void:
	_message = label
	_remaining = 1.45

func effect(event: Dictionary) -> void:
	if state.is_empty():
		return
	var own: bool = event.id == local_id
	match event.type:
		"shot":
			if own:
				_kick = minf(_kick + 7.0, 20.0)
		"hit":
			if event.target == local_id:
				_hurt = 0.52
				_source = state.players.get(event.id, {}).get("pos", event.pos)
			elif own:
				_head = event.head
				_hit = 0.22
				_numbers.push_back({"life":0.68,"pos":event.pos,"head":event.head,"damage":event.damage,
					"offset":Vector2((-1 if _numbers.size() % 2 else 1)*32,-38)})
		"kill", "knock", "revive":
			var label: String = {"kill":"ELIMINATED","knock":"KNOCKED","revive":"REVIVED"}[event.type]
			var feed_text := "%s   %s   %s" % [_name_of(event.id), label, _name_of(event.target)]
			_feed.push_front({"life":3.7, "text":feed_text, "team":state.players.get(event.id,{}).get("team",0)})
			if _feed.size() > 3:
				_feed.pop_back()
			if own and event.target != local_id:
				if event.get("head",false):
					label = "HEADSHOT  /  " + label
				message(label + "   " + _name_of(event.target))
			elif event.type == "revive" and event.target == local_id:
				message("BACK IN ACTION")

func _draw() -> void:
	regions.clear()
	var c := size * 0.5
	if state.is_empty():
		box(0,0,size.x,size.y,INK)
		text_at(c,"JOINING ARENA",37,LIME,true)
		return
	if menu != "":
		box(0,0,size.x,size.y,Color("07121cbc"))
		if menu == "buy":
			_shop(c)
		else:
			_pause(c)
		_score()
		return
	if state.phase in ["result", "final"]:
		_result(c)
	else:
		_world_marks(c)
		_gameplay(c)
		_roster()
	_kill_feed()
	if _remaining > 0:
		text_at(Vector2(c.x,size.y*0.23),_message,31,LIME,true,true)
	_score()

func _score() -> void:
	var x := size.x * 0.5
	var y := _safe.position.y + 17
	var time := ceili(state.time)
	var clock := "%02d:%02d" % [floori(time/60.0),time%60]
	var phase: String = "BUY" if state.phase == "buy" else "ROUND"
	slash(x-147,y,282,66,GLASS,12)
	for team in 2:
		var offset := x + (-145 if not team else 73)
		var color: Color = TEAM[team]
		slash(offset,y,60,66,color,12)
		text_at(Vector2(offset+36,y+31),str(state.score[team]),43,INK,true)
		if team == player.team:
			slash(offset,y+70,60,4,WHITE,1)
	text_at(Vector2(x,y+14),"%s  %02d  /  %02d" % [phase,state.round,settings.rounds],17,MUTED,true)
	text_at(Vector2(x,y+43),clock,36,RED if time <= 10 and state.phase=="live" else WHITE,true)
	if settings.head_only:
		text_at(Vector2(x,y+85),"HEADSHOTS ONLY",19,LIME,true,true)

func _roster() -> void:
	var p := _safe.position + Vector2(30,26)
	for id in state.players:
		var ally: Dictionary = state.players[id]
		if ally.team != player.team:
			continue
		var accent: Color = TEAM[ally.team] if ally.status == "up" else RED
		slash(p.x-5,p.y-5,213,39,GLASS,5)
		box(p.x-5,p.y-5,4,39,accent)
		var label := _name_of(id)
		if BOLD.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x > 140:
			label = label.left(10) + "…"
		text_at(p+Vector2(10,10),label,19,LIME if id==local_id else WHITE)
		var flag: String = str(ally.kills) + " K" if ally.status == "up" else ally.status.to_upper()
		text_at(p+Vector2(179,10),flag,16,accent,true)
		progress(p+Vector2(10,25),182,ally.hp / 100.0,accent,3)
		p.y += 44

func _kill_feed() -> void:
	var p := Vector2(_safe.end.x-34, _safe.position.y+90)
	for item in _feed:
		var w := BOLD.get_string_size(item.text,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+24
		box(p.x-w,p.y,w,31,GLASS)
		box(p.x,p.y,4,31,TEAM[item.team])
		text_at(p+Vector2(10-w,15),item.text,18)
		p.y += 35

func _world_marks(c: Vector2) -> void:
	if controls.held("scope") and player.status == "up":
		var radius := size.y * 0.41
		arc(c, radius+(size.x*0.5), 0, TAU, Color("09111c80"), size.x)
		arc(c, radius, 0, TAU, INK, 5)
		for i in 4:
			var dir := Vector2.from_angle(i*PI/2)
			draw_line(c+dir*9,c+dir*radius,INK,2)
			for tick in range(1,6):
				var h := dir.orthogonal()*5
				var m := c + dir * tick * 27
				draw_line(m-h,m+h,INK,2)
	for id in tags:
		var pt: Vector3 = tags[id]
		if camera.is_position_behind(pt):
			continue
		var p := camera.unproject_position(pt)
		if not state.players.has(id) or not _safe.grow_individual(-82,-18,-82,-26).has_point(p):
			continue
		var down: bool = state.players[id].status=="down"
		text_at(p,_name_of(id),18,RED if down else WHITE,true,true)
		var col: Color = RED if down else TEAM[player.team]
		draw_colored_polygon([p+Vector2(-7,15),p+Vector2(7,15),p+Vector2(0,23)],col)
	for number in _numbers:
		if camera.is_position_behind(number.pos):
			continue
		var p: Vector2 = camera.unproject_position(number.pos) + number.offset + Vector2.UP*(0.68-number.life)*100.0
		if number.head:
			text_at(p-Vector2(0,27),"HEADSHOT",16,LIME,true,true)
		text_at(p,str(number.damage),38 if number.head else 31,LIME if number.head else WHITE,true,true)
	if player.status=="up":
		var gap := (5.0 if controls.aiming() else 10.0) + _kick
		for i in 4:
			var dir := Vector2.from_angle(i*PI/2)
			if not controls.held("scope"):
				draw_line(c+dir*(gap-1),c+dir*(gap+10),GLASS,5,true)
				draw_line(c+dir*gap,c+dir*(gap+9),WHITE,2.5,true)
			if _hit > 0:
				dir = dir.rotated(PI*0.25)
				draw_line(c+dir*13,c+dir*26,GLASS,6,true)
				draw_line(c+dir*13,c+dir*26,LIME if _head else WHITE,4,true)
		draw_circle(c,3.6,INK,true,-1,true)
		draw_circle(c,2.3,LIME,true,-1,true)
	if _hurt > 0:
		var relative := camera.to_local(_source)
		var angle := Vector2(relative.x,relative.z).angle()
		var tint := Color(RED,minf(_hurt*3.2,1))
		arc(c,118,angle-0.42,angle+0.42,tint,9)
		arc(c,125,angle-0.23,angle+0.23,tint,3)

func _touch(key: String, p: Vector2, radius := 39.0, label := "", count := -2) -> void:
	var active := controls.held(key)
	var ink := INK if active else WHITE
	var primary := key == "fire"
	regions[key] = Rect2(p - Vector2.ONE * (radius+6), Vector2.ONE * (radius+6)*2)
	draw_circle(p,radius,LIME if active else Color("0917239d"),true,-1,true)
	arc(p,radius,0,TAU,LIME if primary or active else Color("ecfaffb3"),3 if primary else 1.6)
	if primary:
		arc(p,radius-7,0,TAU,Color("e6ffeca0"),1.8)
	if key == "view":
		text_at(p,"FPP" if not fpp else "TPP",23,ink,true)
	else:
		glyph(key,p,ink,1.62 if primary else 1.08)
	if label != "":
		text_at(p+Vector2(0,radius+12),label,16,WHITE,true,true)
	if count != -2:
		var tag := p+Vector2(radius*0.74,radius*0.68)
		draw_circle(tag,15,GLASS,true,-1,true)
		text_at(tag,str(count) if count >= 0 else "∞",20,WHITE,true)

func _gameplay(c: Vector2) -> void:
	var l := _safe.position.x
	var r := _safe.end.x
	var t := _safe.position.y
	var b := _safe.end.y
	_touch("menu",Vector2(r-62,t+53),31)
	if state.phase=="buy":
		_button("buy",Vector2(c.x-114,t+129),228,"BUY EQUIPMENT",LIME)
	if player.status=="out":
		var label := "WATCHING   /   " + _name_of(spectator) if spectator != "" else "ELIMINATED"
		text_at(Vector2(c.x,b-94),label,31,WHITE,true,true)
		if can_cycle:
			_button("next",Vector2(c.x-88,b-68),176,"NEXT PLAYER",LIME)
		return
	var stick := controls.origin if "move" in controls.fingers.values() else Vector2(l+177,b-179)
	draw_circle(stick,97,Color("08121d66"),true,-1,true)
	arc(stick,97,0,TAU,Color("e6f6ff8a"),2)
	for i in 4:
		arc(stick,89,i*PI/2-0.12,i*PI/2+0.12,WHITE,4)
	draw_circle(stick+controls.stick * Controls.STICK_RADIUS,40,Color("eef9ffbc"),true,-1,true)
	var hp := Vector2(c.x-166,b-67)
	slash(hp.x,hp.y,326,48,GLASS)
	var color := LIME if player.hp>30 and player.status=="up" else RED
	glyph("revive",hp+Vector2(28,24),color,0.52)
	text_at(hp+Vector2(48,23),str(player.hp),27,WHITE)
	progress(hp+Vector2(98,20),207,player.hp/100.0,color,9)
	if player.revive > 0 or player.status == "down" or player.reload > 0:
		var label := "KNOCKED  /  CRAWL TO SAFETY"
		var fraction := 0.0
		if player.revive>0:
			label = "BEING REVIVED" if player.status=="down" else "REVIVING"
			fraction = player.revive
		elif player.reload>0:
			label = "RELOADING"
			fraction = 1.0 - player.reload / Catalog.get_weapon(player.weapon).reload_time
		text_at(Vector2(c.x,c.y+105),label,24,WHITE,true,true)
		if fraction>0:
			progress(Vector2(c.x-95,c.y+124),190,fraction,LIME)
	if player.status == "down":
		return
	_touch("view",Vector2(r-65,t+236),36)
	_touch("scope",Vector2(r-65,b-430),37,"SCOPE")
	_touch("ads",Vector2(r-187,b-369),43,"AIM")
	_touch("jump",Vector2(r-65,b-300),41)
	_touch("fire",Vector2(r-197,b-215),68)
	_touch("crouch",Vector2(r-65,b-159),41)
	_touch("reload",Vector2(r-105,b-54),37)
	_touch("sprint",Vector2(l+177,b-358),39)
	_touch("wall",Vector2(l+338,b-76),42,"",player.walls)
	_touch("grenade",Vector2(l+444,b-76),42,"",player.grenades)
	if can_revive or player.revive>0:
		_touch("revive",Vector2(c.x+168,c.y+152),51,"HOLD TO REVIVE")
	_ammo(Vector2(r-421,b-97))

func _ammo(p: Vector2) -> void:
	var spec := Catalog.get_weapon(player.weapon)
	var swap: bool = player.inventory.size()>1
	if swap:
		regions["switch"] = Rect2(p,Vector2(245,76))
	slash(p.x,p.y,241,76,GLASS)
	silhouette(player.weapon,p+Vector2(52,22),WHITE,0.59)
	text_at(p+Vector2(19,52),spec.title,21,MUTED)
	text_at(p+Vector2(130,31),str(player.ammo),40,RED if not player.ammo else WHITE,true)
	text_at(p+Vector2(177,37),"/ " + (str(player.reserve) if player.reserve>=0 else "∞"),18,MUTED,true)
	if swap:
		glyph("switch",p+Vector2(220,33),LIME,0.82)
	progress(p+Vector2(108,58),115,float(player.ammo)/spec.magazine,LIME,4)

func _button(key: String, p: Vector2, w: float, label: String, color: Color) -> void:
	if key != "":
		regions[key] = Rect2(p, Vector2(w,56))
	slash(p.x,p.y,w,56,color)
	var ink := INK if color==LIME or color==RED else WHITE
	text_at(p+Vector2(w*0.5+4,28),label,24,ink,true)

func _shop(c: Vector2) -> void:
	var p := c-Vector2(453,256)
	box(p.x,p.y,906,548,Color("101b25fc"))
	box(p.x,p.y,6,82,LIME)
	text_at(p+Vector2(32,39),"ROUND SUPPLY",42)
	glyph("coins",p+Vector2(694,41),LIME,0.84)
	text_at(p+Vector2(718,40),str(player.coins),30,LIME)
	_touch("close",p+Vector2(857,41),27)
	var i := 0
	for code in Catalog.ids():
		var spec := Catalog.get_weapon(code)
		var pos := p+Vector2(32+(i%3)*285,88+floori(i/3.0)*160)
		var key: String = "choose:" + code
		var rect := Rect2(pos,Vector2(272,147))
		regions[key] = rect
		var equipped: bool = player.weapon==code
		var owned: bool = code in player.inventory
		var chosen: bool = code == selected
		draw_rect(rect,Color("2d424b") if chosen else UI.CARD)
		if chosen:
			draw_rect(rect,LIME,false,3)
		text_at(pos+Vector2(15,22),spec.title,25)
		text_at(pos+Vector2(211,21),TYPE[code],16,MUTED,true)
		silhouette(code,pos+Vector2(137,67),LIME if chosen else WHITE,1.35)
		box(pos.x+14,pos.y+103,244,1,Color("476071"))
		text_at(pos+Vector2(16,124),"%d RD" % spec.magazine,18,MUTED)
		if owned:
			text_at(pos+Vector2(207,124),"EQUIPPED" if equipped else "OWNED",18,LIME if equipped else WHITE,true)
		else:
			glyph("coins",pos+Vector2(198,125),LIME,0.59)
			text_at(pos+Vector2(215,124),str(spec.cost),18)
		i+=1
	var chosen := Catalog.get_weapon(selected)
	var price: int = chosen.cost
	var label := "BUY & EQUIP   /   %d" % price
	var confirm := "confirm"
	var tint := LIME
	if selected == player.weapon:
		label = "RETURN TO ARENA"
		confirm = "buy"
	elif selected in player.inventory:
		label = "EQUIP"
	elif price > player.coins:
		label = "NOT ENOUGH COINS"
		confirm = ""
		tint = UI.CARD
	text_at(p+Vector2(32,450),chosen.title.to_upper(),29)
	text_at(p+Vector2(32,491),"%d × %d DMG     /     %d M RANGE     /     %.1f S RELOAD" %
		[chosen.damage,chosen.pellets,chosen.distance,chosen.reload_time],20,MUTED)
	_button(confirm,p+Vector2(580,449),252,label,tint)

func _pause(c: Vector2) -> void:
	var p := c-Vector2(309,192)
	box(p.x,p.y,618,385,INK)
	box(p.x,p.y,6,77,LIME)
	text_at(p+Vector2(35,40),"MATCH MENU",39)
	text_at(p+Vector2(35,97),"Online play continues while this menu is open.",20,MUTED,false,false,UI.BODY)
	if menu == "leave":
		text_at(p+Vector2(35,184),"Leave this match and room?",27)
		_button("cancel",p+Vector2(35,282),246,"CANCEL",UI.CARD)
		_button("leave",p+Vector2(324,282),246,"LEAVE MATCH",RED)
		return
	var hints := ["WASD   Move     /     Shift   Sprint     /     Space   Jump     /     C   Crouch",
		"Mouse   Fire & aim     /     F   Scope     /     R   Reload     /     V   View",
		"X   Switch     /     Q   Wall     /     G   Grenade     /     E   Revive     /     B   Buy"]
	if OS.has_feature("mobile") or DisplayServer.is_touchscreen_available():
		hints = ["Drag left to move. Drag right to look or drag fire to track.",
			"Tap AIM, SCOPE, sprint or crouch to toggle.", "Tap the ammo panel to cycle your loadout."]
	for i in hints.size():
		text_at(p+Vector2(35,152+34*i),hints[i],19)
	_button("menu",p+Vector2(35,282),246,"RESUME",LIME)
	_button("exit",p+Vector2(324,282),246,"LEAVE MATCH",UI.CARD)

func _result(c: Vector2) -> void:
	box(0,0,size.x,size.y,Color("0b162553"))
	slash(c.x-326,c.y-99,646,197,GLASS,14)
	var won: bool = state.winner == player.team
	var draw: bool = state.winner == -1
	var color := WHITE if draw else (LIME if won else RED)
	text_at(c+Vector2(0,-62),"MATCH COMPLETE" if state.phase=="final" else "ROUND COMPLETE",24,WHITE,true)
	text_at(c+Vector2(0,-2),"DRAW" if draw else ("VICTORY" if won else "DEFEAT"),78,color,true)
	var next := "RETURNING TO ROOM" if state.phase=="final" else "NEXT ROUND"
	text_at(c+Vector2(0,63),"%d ELIMINATIONS     /     %s IN %d" % [player.kills,next,ceili(state.time)],21,MUTED,true)
