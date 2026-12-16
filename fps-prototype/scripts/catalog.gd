class_name Catalog
extends RefCounted
## Round loadout. Weapon stats live in data/weapons/<id>.tres; this only lists ids
## and the armor offer, so adding a gun is: drop a .tres in, add its id to WEAPON_IDS.

const WEAPON_IDS: Array[StringName] = [&"rifle", &"smg", &"sniper", &"m590", &"m1887", &"mag7"]
const SIDEARM_ID := &"pistol"
const GEAR := {
    &"grenade": {"id": &"grenade", "name": "Grenade", "price": 150, "info": "+1 charge   /   Hold to preview, release to throw"},
    &"wall": {"id": &"wall", "name": "Gloo Wall", "price": 200, "info": "+1 charge   /   Instant breakable cover"},
}
const ARMOR_ID := &"armor"
const ARMOR_PRICE := 350
const ARMOR_POINTS := 50.0

static func weapon(id: StringName) -> WeaponData:
    return load("res://data/weapons/%s.tres" % id) as WeaponData

static func price(id: StringName) -> int:
    if GEAR.has(id):
        return GEAR[id].price
    return ARMOR_PRICE if id == ARMOR_ID else weapon(id).price

## One-line stat summary for the menu, e.g. "18 dmg  auto  30 rnd".
static func describe(w: WeaponData) -> String:
    var dmg := "%d dmg" % int(w.damage) if w.pellets == 1 else "%d x %d dmg" % [w.pellets, int(w.damage)]
    var mode := "auto" if w.automatic else "semi"
    return "%s   %s   %d rnd" % [dmg, w.cycle if w.cycle != "none" else mode, w.mag_size]

## The free sidearm is inspectable, but is not a purchasable primary.
static func items() -> Array[Dictionary]:
    var out: Array[Dictionary] = []
    for id in WEAPON_IDS + [SIDEARM_ID]:
        var w := weapon(id)
        out.append({"id": id, "name": w.display_name, "price": w.price, "info": describe(w)})
    out.append_array(GEAR.values())
    out.append({"id": ARMOR_ID, "name": "Armor", "price": ARMOR_PRICE,
            "info": "absorbs half of incoming damage until %d points are gone" % int(ARMOR_POINTS)})
    return out
