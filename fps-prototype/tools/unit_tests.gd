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
	var names := {&"rifle": "AK-47", &"smg": "UMP", &"sniper": "AWM", &"pistol": "Pistol",
			&"m590": "M590", &"m1887": "M1887", &"mag7": "MAG-7"}
	var cycles := {&"m590": "pump", &"m1887": "lever", &"sniper": "bolt"}
	var expected_ttk := {&"rifle": 0.55, &"smg": 0.63, &"pistol": 0.72}
	for id: StringName in names:
		var path := "res://data/weapons/%s.tres" % id
		var w := load(path) as WeaponData
		check(w != null, "%s loads as WeaponData" % path)
		if w == null:
			continue
		check(w.display_name == names[id] and w.model == id, "%s has matching game art" % w.display_name)
		check(w.automatic == (id in [&"rifle", &"smg"]) and w.cycle == cycles.get(id, "none"), "%s fire mode" % id)
		check(w.scope == (id == &"sniper") and w.headshot_multiplier > 1.0, "%s scope and headshot tuning" % id)
		check(w.pellets == (7 if id == &"mag7" else 1), "%s independent hit count" % id)
		check((w.mag_size == 1) == (id == &"m590"), "%s one-round magazine only on M590" % id)
		check(w.mag_size > 0 and w.reserve_start >= 0 and w.reserve_start <= w.reserve_max, "%s ammo numbers are consistent" % w.display_name)
		check(w.falloff_end > w.falloff_start, "%s falloff range is valid" % w.display_name)
		var close_dmg := Ballistics.shot_damage(w, 0.0)
		var ttk := (ceili(200.0 / close_dmg) - 1) * w.fire_interval
		if expected_ttk.has(id):
			check(is_equal_approx(ttk, expected_ttk[id]), "%s retains body TTK of %.2fs at 200 HP" % [w.display_name, ttk])
		check(is_equal_approx(Ballistics.shot_damage(w, 0.0, true), close_dmg * w.headshot_multiplier), "%s head multiplier" % id)
		if id == &"mag7":
			check(close_dmg == 77.0 and w.mag_size == 8, "MAG-7 retains seven pellets and eight shots")

	var pump := Catalog.weapon(&"m590")
	check(pump.fire_interval <= 0.4 and pump.reload_time <= pump.fire_interval, "M590 reload fits the faster cycle")
	check(Ballistics.shot_damage(pump, 5.0) == 130.0 and is_equal_approx(Ballistics.shot_damage(pump, 24.0), 110.0)
			and is_equal_approx(Ballistics.shot_damage(pump, pump.weapon_range), 90.0), "M590 full body hit falls from 130 to 90")
	var lever := Catalog.weapon(&"m1887")
	check(lever.mag_size == 2 and lever.fire_interval < 0.62, "M1887 fires a faster pair")
	check(Ballistics.shot_damage(lever, 4.0) == 120.0 and Ballistics.shot_damage(lever, 20.0) == 105.0
			and Ballistics.shot_damage(lever, lever.weapon_range) < 100.0, "M1887 two-hit body damage through medium range, lower at range")
	for w in [pump, lever]:
		var previous := Ballistics.shot_damage(w, w.falloff_start)
		var smooth := true
		for distance in range(int(w.falloff_start) + 1, int(w.weapon_range) + 1):
			var damage := Ballistics.shot_damage(w, distance)
			smooth = smooth and damage < previous and previous - damage < 4.0
			previous = damage
		check(smooth, "%s smooth falloff" % w.display_name)

	print("Catalog")
	var items := Catalog.items()
	var rows := items.map(func(item: Dictionary) -> StringName: return item.id)
	check(rows == [&"rifle", &"smg", &"sniper", &"m590", &"m1887", &"mag7", &"pistol", &"grenade", &"armor"],
			"loadout offers six primaries, the included sidearm, grenade and armor")
	check(Catalog.price(&"pistol") == 0 and Catalog.weapon(&"pistol").slot == 1, "pistol is the free sidearm")
	for id in Catalog.WEAPON_IDS:
		var w := Catalog.weapon(id)
		check(w.id == id and w.price > 0 and w.slot == 0, "%s: id matches file, costs %d, is a primary" % [id, w.price])
	var sniper := Catalog.weapon(&"sniper")
	check(Ballistics.shot_damage(sniper, 1.0) == 200.0 and Ballistics.shot_damage(sniper, sniper.weapon_range) == 200.0,
			"AWM does 200 body damage at any range")
	var rich := Catalog.price(&"rifle") + Catalog.ARMOR_PRICE
	check(rich > 1000 and Catalog.price(&"rifle") <= 1000, "round 1 coins (1000) afford a rifle but not rifle + armor (%d)" % rich)

	print("")
	if failures > 0:
		printerr("%d unit check(s) failed" % failures)
	else:
		print("All unit checks passed")
	quit(1 if failures > 0 else 0)
