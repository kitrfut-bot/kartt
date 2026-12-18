extends RefCounted
## Local art space: a 32px emblem and a 400px animated flourish shared by the feed and medals.

const WHITE := Color("f4fcff")
const INK := Color("101025")

static func emblem(c: Control, gun: StringName, tint: Color, t: float, alpha := 1.0) -> void:
	tint.a = alpha
	var white := Color(WHITE, alpha)
	match gun:
		&"rifle":
			var bolt := PackedVector2Array([Vector2(1, -15), Vector2(12, -15), Vector2(2, -3),
				Vector2(11, -3), Vector2(-9, 16), Vector2(-3, 3), Vector2(-11, 3)])
			c.draw_colored_polygon(bolt, white.lerp(tint, 0.5 + 0.5 * sin(t * 44)))
		&"smg":
			for i in range(-2, 3):
				var height := 5 + (2 - absi(i)) * 3.5 + sin(28 * t + 1.5 * i) * 3.0
				c.draw_line(Vector2(6 * i, -height), Vector2(6 * i, height), white if i == 0 else tint, 3.8, true)
		&"sniper":
			c.draw_circle(Vector2.ZERO, 11, tint)
			c.draw_circle(Vector2(-3, -2), 9, Color(INK, alpha))
			c.draw_arc(Vector2.ZERO, 14, t * TAU, t * TAU + PI, 24, white, 1.8, true)
			c.draw_circle(Vector2.from_angle(t * TAU) * 14, 2.4, white)
		&"m590":
			_flame(c, Vector2(0, 13), Vector2(0, -15), 11, tint, t)
		&"m1887":
			for s in [-1, 1]:
				for i in 3:
					var tip := Vector2(s * (16 - i * 3), -12 + i * 7 + 2 * sin(16 * t))
					var root := Vector2(s * 1.5, i * 3.5)
					c.draw_colored_polygon([root, tip, tip + Vector2(0, 4), root + Vector2(0, 4)], tint)
			c.draw_colored_polygon([Vector2(-3, -5), Vector2(3, -5), Vector2(0, 15)], white)
		&"mag7":
			for i in range(-2, 3):
				var dir := Vector2.UP.rotated(i * (0.6 + 0.1 * sin(t * 10)))
				_leaf(c, Vector2(0, 9), Vector2(0, 9) + dir * (23 - absi(i) * 4), 5, tint)
		&"pistol":
			var d := PackedVector2Array([Vector2(0, -15), Vector2(12, -3), Vector2(0, 15),
				Vector2(-12, -3), Vector2(0, -15)])
			c.draw_polyline(d, white, 2, true)
			_leaf(c, Vector2(0, 11), Vector2(0, -11), 4 + 3 * cos(t * 18), tint)

static func _leaf(c: Control, a: Vector2, b: Vector2, radius: float, color: Color) -> void:
	var edge := a.direction_to(b).orthogonal() * radius
	var mid := a.lerp(b, 0.57)
	c.draw_polygon([a, mid + edge, b, mid - edge], [color.darkened(0.7), color, Color(WHITE, color.a), color.darkened(0.34)])
	c.draw_line(a, b, Color(WHITE, color.a * 0.6), 1.2, true)

static func _flame(c: Control, base: Vector2, tip: Vector2, width: float, tint: Color, t: float) -> void:
	var edge := base.direction_to(tip).orthogonal() * width
	var mid := base.lerp(tip, 0.48)
	var bend := edge * sin(t * 22) * 0.5
	var points := PackedVector2Array([base, mid - edge, mid - edge * 0.54 + (tip - mid) * 0.6,
			mid - edge * 0.39, tip + bend, mid + edge * 0.54, mid + edge * 1.05 + (tip - mid) * 0.36,
			mid + edge])
	c.draw_colored_polygon(points, tint)
	c.draw_colored_polygon([base, mid - edge * 0.42, mid.lerp(tip, 0.53) + 0.32 * bend, mid + edge * 0.36], Color("fff5a1", tint.a))

static func flourish(c: Control, gun: StringName, tint: Color, t: float, alpha := 1.0) -> void:
	tint.a = alpha
	var white := Color(WHITE, alpha)
	var burst := 1.0 - pow(1.0 - minf(t * 4.0, 1.0), 3)
	for side: int in [-1, 1]:
		match gun:
			&"rifle":
				for j in 3:
					var path := PackedVector2Array([Vector2.ZERO])
					for i in range(1, 11):
						var x := i * (19 - 2 * j) * (0.32 + 0.68 * burst)
						var y := (j - 1) * i * 3.4 + sin(i * 13.8 + j + floor(t * 24.0)) * 11.0
						path.append(Vector2(side * x, y))
					c.draw_polyline(path, Color(tint, 0.20 * alpha), 8, true)
					c.draw_polyline(path, tint, 3.7, true)
					c.draw_polyline(path, white, 1.4, true)
			&"smg":
				for i in 21:
					var height := 4.0 + (0.5 + 0.5 * sin(23 * t - i * 0.76)) * (43.0 - i * 1.8)
					var x := side * (26.0 + i * 7.7)
					var h := height * smoothstep(i * 0.009, 0.11 + i * 0.009, t)
					c.draw_line(Vector2(x, -h), Vector2(x, h), tint, 4.6, true)
					c.draw_line(Vector2(x - 2, -h - 5), Vector2(x + 2, -h - 5), white, 2, true)
				var angle := 0.0 if side > 0 else PI
				c.draw_arc(Vector2.ZERO, 30 + fposmod(t * 4, 1) * 115, angle - 0.24, angle + 0.24,
						16, Color(WHITE, (1.0 - fposmod(t * 4, 1)) * alpha), 2.4, true)
			&"sniper":
				var orbit := PackedVector2Array()
				for i in 69:
					var angle := (t * 1.3 * side + i / 68.0) * TAU
					var v := Vector2(cos(angle) * (155 + side * 22), sin(angle) * 25)
					orbit.append(v.rotated(side * (0.16 + 0.08 * cos(t * TAU))) * (0.48 + 0.52 * burst))
				c.draw_polyline(orbit, Color(tint, 0.36 * alpha), 5.0, true)
				c.draw_polyline(orbit, white, 1.4, true)
				c.draw_circle(orbit[0], 7, tint)
				c.draw_circle(orbit[0], 3.6, white)
				c.draw_arc(Vector2.ZERO, 46, t * TAU + PI * side * 0.5, t * TAU + PI * side * 0.5 + 2, 24, tint, 3, true)
			&"m590":
				for i in 10:
					var x := side * (23 + 14 * i)
					var heat := 0.7 + 0.3 * sin(19 * t + i * 2.9)
					var tip := Vector2(x * 1.24, 25 - (84 - 5 * i) * heat * burst)
					_flame(c, Vector2(x * 0.75, 39), tip, 12, tint, t + i)
					var age := fposmod(t * 3 + i * 0.43, 1.0)
					var spark := tip + Vector2(side * age * 20, -age * 31)
					c.draw_line(spark, spark + Vector2(side * 3, -6), Color("ffd874", (1.0 - age) * alpha), 3, true)
			&"m1887":
				for i in 8:
					var root := Vector2(side * 21, 12 + i * 2)
					var open := smoothstep(i * 0.014, 0.24 + i * 0.014, t)
					var beat := 10.0 * sin(t * 13 - 0.3 * i)
					var tip := Vector2(side * (190 - 12 * i), (-62 + i * 13 + beat) * open)
					tip.x *= 0.5 + 0.5 * open
					var elbow := Vector2(tip.x * 0.54, tip.y * 0.46 + 13)
					c.draw_polygon([root, elbow - Vector2(0, 9), tip, elbow + Vector2(0, 6)],
							[Color("b53324", alpha), tint, white, Color("ff8735", alpha)])
					c.draw_line(elbow - Vector2(0, 7), tip, white, 1.4, true)
			&"mag7":
				for i in 6:
					var open := smoothstep(0.015 * i, 0.25 + 0.015 * i, t)
					var angle := (0.49 + i * 0.255) * open + 0.08 * sin(t * 11 + i)
					var tip := Vector2(145 * side * sin(angle), -76 * cos(angle))
					_leaf(c, Vector2(0, 26), tip * (0.52 + 0.48 * open), 16.0 - i, tint)
				for i in 7:
					var age := fposmod(t * 1.8 + 0.14 * i, 1.0)
					var at := Vector2(side * (95 + 89 * age), -55 * sin(age * PI) + 11 * sin(i * 45.0))
					_leaf(c, at, at + Vector2.from_angle(age * TAU) * 12, 3, tint)
			&"pistol":
				for i in 9:
					var dir := Vector2(side, sin(i * 2.42) * 0.41)
					var distance := (95 + i * 37 % 100) * (0.50 + 0.5 * burst)
					var pos := dir * (distance + 5 * cos(t * 14 + i))
					_leaf(c, pos * 0.23, pos, 7.0 + 3.0 * sin(t * 20 + i), tint)
					c.draw_circle(pos, 1.3 + 1.1 * sin(20 * t + i), white)
