extends Control
## TouchControls routes taps through the same rectangles used for drawing.

const Evo := preload("res://scripts/frost_evo.gd")
const SILHOUETTES := preload("res://art/frost/silhouettes.png")
const ACTIONS := [&"weapon_1", &"weapon_2", &"fists"]
const SIZE := Vector2(328, 83)
const OFFSET := Vector2(-356, 90)
const SLOTS := [Rect2(0, 0, 119, 83), Rect2(125, 0, 119, 83), Rect2(250, 0, 78, 83)]
const INACTIVE := Color("101822c9")
const SELECTED := Color("3c3023eb")

var weapons: WeaponController
var active := 0
var ammo := ""

static func _slot(i: int, count: int) -> Rect2:
	return SLOTS[1] if count == 1 and i == 0 else SLOTS[i]

static func action_at(pos: Vector2, screen: Vector2, loadout: WeaponController) -> StringName:
	var local := pos - Vector2(screen.x, 0) - OFFSET
	var count := loadout.weapons.size()
	for i in SLOTS.size():
		if (i == WeaponController.FISTS or i < count) and _slot(i, count).has_point(local):
			return ACTIONS[i]
	return &""

func _draw() -> void:
	if not weapons:
		return
	for i in SLOTS.size():
		var fists := i == WeaponController.FISTS
		if not fists and i >= weapons.weapons.size():
			continue
		var rect := _slot(i, weapons.weapons.size())
		var selected := i == active
		var ink := GameUI.GOLD if selected else GameUI.PAPER
		draw_rect(rect, SELECTED if selected else INACTIVE)
		draw_rect(rect.grow(-1), ink if selected else Color("cbdbe54d"), false, 2 if selected else 1)
		var pos := rect.position
		draw_string(GameUI.BOLD, pos + Vector2(8, 20), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)
		var label := "FISTS"
		if fists:
			_draw_fist(pos + Vector2(22, 14), ink)
		else:
			var gun := weapons.weapons[i]
			var row := Evo.SKINS.keys().find(gun.id)
			var tint := Evo.accent(gun.id) if Settings.evo_level(gun.id) else ink
			draw_texture_rect_region(SILHOUETTES, Rect2(pos + Vector2(10, 9), Vector2(102, 42)),
					Rect2(0, row * 104, 256, 104), tint)
			label = gun.display_name.to_upper()
			if selected:
				label += "   " + ammo
		draw_string(GameUI.BOLD, pos + Vector2(0, 72), label, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 17 if selected and not fists else 20, ink)

func _draw_fist(pos: Vector2, ink: Color) -> void:
	for i in 4:
		draw_rect(Rect2(pos + Vector2(i * 9, abs(1 - i) * 2), Vector2(7, 14)), ink)
	draw_colored_polygon(PackedVector2Array([pos + Vector2(0, 18), pos + Vector2(35, 20),
			pos + Vector2(34, 27), pos + Vector2(26, 36), pos + Vector2(7, 36), pos + Vector2(0, 25)]), ink)
	draw_line(pos + Vector2(2, 17), pos + Vector2(18, 22), INACTIVE, 3, true)
