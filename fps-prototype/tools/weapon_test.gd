extends Node3D
## Fixed-clock input, reload and collision checks with the real player and camera.

const Gear := preload("res://scripts/field_gear.gd")

var failures := 0
var last_mag := 0
var last_reserve := 0
var player: Player
var weapons: WeaponController
var cover := Gear.IceWall.new()

func check(ok: bool, note: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", note)
	else:
		print("ok ", note)

func _ready() -> void:
	player = preload("res://scenes/player.tscn").instantiate()
	add_child(player)
	player.set_physics_process(false)
	player.set_process(false)
	weapons = player.weapons
	weapons.set_process(false)
	weapons.ammo_changed.connect(func(mag: int, reserve: int, _label: String) -> void:
		last_mag = mag
		last_reserve = reserve)

	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Gear.WALL_SIZE
	shape.shape = box
	cover.add_child(shape)
	cover.position = Vector3(0, Gear.WALL_SIZE.y * 0.5, -3)
	add_child(cover)
	await get_tree().physics_frame
	await get_tree().physics_frame

	for id in Catalog.WEAPON_IDS + [Catalog.SIDEARM_ID]:
		var w := Catalog.weapon(id)
		var preview := WeaponController.Art.preview(w.model)
		check(preview.get_aabb().has_volume() and WeaponController.Art.TIPS.has(w.model), "%s preview and model" % id)
		preview.free()
		check(SFX.VARIANTS.has(w.sfx) and w.sfx_pitch > 0.0, "%s supplied sound" % id)
		for unlimited in [false, true]:
			player.rules.unlimited_ammo = unlimited
			weapons.set_loadout(w if w.slot == 0 else null)
			await _test_loadout(w, unlimited)
	_test_empty()
	_test_hitboxes()
	print("Weapon checks: %d failures" % failures)
	get_tree().quit(int(failures > 0))

func _test_loadout(w: WeaponData, unlimited: bool) -> void:
	var label := "%s %s" % [w.id, "unlimited" if unlimited else "limited"]
	var stock := -1 if unlimited else w.reserve_start
	check(last_mag == w.mag_size and last_reserve == stock, label + " loadout")
	Input.action_press("aim")
	weapons._process(0.2)
	check(weapons.scope_amount() == (1.0 if w.scope else 0.0), label + " aimed view")
	cover.hp = 260.0
	Input.action_press("fire")
	weapons._process(0.01)
	check(is_equal_approx(260.0 - cover.hp, w.damage * w.pellets), label + " wall receives each pellet")
	check(last_mag == w.mag_size - 1 and last_reserve == stock, label + " consumes one per press")
	await get_tree().process_frame
	weapons._process(w.fire_interval * 0.5)
	check(weapons.mag() == w.mag_size - 1, label + " cooldown")
	if w.scope:
		check(weapons.scope_amount() == 0.0, label + " leaves scope during cycle")
	Input.action_release("aim")
	weapons._process(w.fire_interval * 0.51)
	Input.action_release("fire")
	var used := 2 if w.automatic else 1
	check(weapons.mag() == w.mag_size - used, label + " hold vs single fire")
	weapons.start_reload()
	weapons._process(w.reload_time * 0.5)
	check(weapons.is_reloading() and last_mag == w.mag_size - used, label + " timed reload")
	weapons._process(w.reload_time * 0.51)
	check(not weapons.is_reloading() and last_mag == w.mag_size and last_reserve == (-1 if unlimited else stock - used),
			label + " refills and reports reserve")
	weapons.add_ammo()
	check(last_reserve == (-1 if unlimited else mini(w.reserve_max, stock - used + w.mag_size)), label + " reserve pickup")
	await get_tree().process_frame

func _test_empty() -> void:
	var w := Catalog.weapon(&"rifle").duplicate() as WeaponData
	w.mag_size = 1
	w.reserve_start = 0
	for unlimited in [false, true]:
		player.rules.unlimited_ammo = unlimited
		weapons.set_loadout(w)
		Input.action_press("fire")
		weapons._process(0.01)
		Input.action_release("fire")
		weapons._process(0.3)
		check(weapons.mag() == 0 and weapons.is_reloading() == unlimited, "empty auto-reload, unlimited=%s" % unlimited)
		weapons._process(w.reload_time)
		check(last_mag == int(unlimited) and last_reserve == -int(unlimited), "empty refill, unlimited=%s" % unlimited)

func _test_hitboxes() -> void:
	var bot := preload("res://scenes/bot.tscn").instantiate() as Bot
	bot.team = Combatant.TEAM_RED
	add_child(bot)
	var smg := Catalog.weapon(&"smg")
	bot.hit_body.hit(smg.damage, Vector3.ZERO, player, smg)
	check(is_equal_approx(bot.hp(), bot.max_health - smg.damage), "body uses base damage")
	bot.hit_head.hit(smg.damage, Vector3.ZERO, player, smg)
	check(is_equal_approx(bot.hp(), bot.max_health - smg.damage * (1.0 + smg.headshot_multiplier)), "weapon replaces head multiplier")
	bot.health = bot.max_health
	bot.armor = Catalog.ARMOR_POINTS
	var sniper := Catalog.weapon(&"sniper")
	var result := bot.hit_head.hit(sniper.damage * sniper.min_damage_mult, Vector3.ZERO, player, sniper)
	check(result.get("killed", false) and result.get("head", false), "AWM defeats full armor at maximum falloff")
