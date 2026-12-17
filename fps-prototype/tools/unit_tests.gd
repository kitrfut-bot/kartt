## Pure-logic checks (no scene needed):
##   godot --headless --path . --script res://tools/unit_tests.gd
extends SceneTree

var failures := 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok   ", msg)
	else:
		printerr("  FAIL ", msg)
		failures += 1

func _initialize() -> void:
	print("Ballistics")
	check(is_equal_approx(Ballistics.damage_at(20.0, 5.0, 25.0, 70.0, 0.5), 20.0), "no falloff inside falloff_start")
	check(is_equal_approx(Ballistics.damage_at(20.0, 47.5, 25.0, 70.0, 0.5), 15.0), "halfway through falloff = 75% damage")
	check(is_equal_approx(Ballistics.damage_at(20.0, 500.0, 25.0, 70.0, 0.5), 10.0), "beyond falloff_end clamps to min multiplier")

	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var aim := Basis.from_euler(Vector3(deg_to_rad(20.0), deg_to_rad(40.0), 0.0), EULER_ORDER_YXZ)
	var fwd := -aim.z
	var max_ang := 0.0
	var sum := Vector3.ZERO
	for i in 4000:
		var d := Ballistics.cone_direction(aim, 3.0, rng)
		max_ang = maxf(max_ang, rad_to_deg(fwd.angle_to(d)))
		sum += d
	check(max_ang <= 3.0001, "4000 spread samples stay inside a 3 degree cone (max %.3f)" % max_ang)
	check(max_ang > 2.7, "spread actually uses the cone edge (max %.3f)" % max_ang)
	check(rad_to_deg(fwd.angle_to(sum.normalized())) < 0.15, "spread is centred on the aim direction")
	check(Ballistics.cone_direction(aim, 0.0, rng).is_equal_approx(fwd), "zero spread fires exactly forward")
	check(is_equal_approx(Ballistics.spread_to_pixels(40.0, 80.0, 720.0), 360.0), "spread equal to half the FOV maps to half the screen height")

	print("Weapon data")
	var names := {&"rifle": "AK-47", &"smg": "MP40", &"sniper": "AWM", &"pistol": "Pistol",
			&"m590": "M590", &"m1887": "M1887", &"mag7": "MAG-7"}
	var cycles := {&"m590": "pump", &"m1887": "lever", &"sniper": "bolt"}
	for id: StringName in names:
		var path := "res://data/weapons/%s.tres" % id
		var w := load(path) as WeaponData
		check(w != null, "%s loads as WeaponData" % path)
		if w == null:
			continue
		check(w.display_name == names[id] and w.model == id, "%s has matching game art" % w.display_name)
		check(w.automatic == (id in [&"rifle", &"smg"]) and w.cycle == cycles.get(id, "none"), "%s fire mode" % id)
		check(w.scope == (id == &"sniper") and w.headshot_multiplier > 1.0, "%s scope and headshot tuning" % id)
		check((w.pellets > 1) == (id in [&"m590", &"m1887", &"mag7"]), "%s pellet mode" % id)
		var body_shots := ceili(100.0 / w.damage)
		var close_dmg := w.damage * w.pellets
		print("       %s: %.0f dmg x %d pellets, %.2fs between shots, %d-round mag" % [w.display_name, w.damage, w.pellets, w.fire_interval, w.mag_size])
		check(w.mag_size > 0 and w.reserve_start >= 0 and w.reserve_start <= w.reserve_max, "%s ammo numbers are consistent" % w.display_name)
		check(w.falloff_end > w.falloff_start, "%s falloff range is valid" % w.display_name)
		if w.pellets == 1:
			var ttk := (body_shots - 1) * w.fire_interval
			check(ttk > 0.3 and ttk < 1.3, "%s body TTK against 100 hp is %.2fs (target 0.3 to 1.3)" % [w.display_name, ttk])
		else:
			check(close_dmg >= 60.0 and close_dmg <= 130.0, "%s point-blank volley does %.0f (a 100 hp grunt dies in 1 to 2 shots)" % [w.display_name, close_dmg])

	print("Catalog")
	var items := Catalog.items()
	var rows := items.map(func(item: Dictionary) -> StringName: return item.id)
	check(rows == [&"rifle", &"smg", &"sniper", &"m590", &"m1887", &"mag7", &"pistol", &"grenade", &"wall", &"armor"],
			"loadout offers six primaries, the included sidearm, throwables and armor")
	check(Catalog.price(&"pistol") == 0 and Catalog.weapon(&"pistol").slot == 1, "pistol is the free sidearm")
	for id in Catalog.WEAPON_IDS:
		var w := Catalog.weapon(id)
		check(w.id == id and w.price > 0 and w.slot == 0, "%s: id matches file, costs %d, is a primary" % [id, w.price])
	var sniper := Catalog.weapon(&"sniper")
	check(sniper.damage * sniper.min_damage_mult * sniper.headshot_multiplier >= 100.0 + Catalog.ARMOR_POINTS,
			"AWM headshot defeats full health and armor even at maximum falloff")
	var rich := Catalog.price(&"rifle") + Catalog.ARMOR_PRICE
	check(rich > 1000 and Catalog.price(&"rifle") <= 1000, "round 1 coins (1000) afford a rifle but not rifle + armor (%d)" % rich)

	print("")
	if failures > 0:
		printerr("%d unit check(s) failed" % failures)
	else:
		print("All unit checks passed")
	quit(1 if failures > 0 else 0)
