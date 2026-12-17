class_name Catalog
extends RefCounted
## Round loadout. Weapon stats live in data/weapons/<id>.tres; this only lists ids
## and the armor offer, so adding a gun is: drop a .tres in, add its id to WEAPON_IDS.

const WEAPON_IDS: Array[StringName] = [&"rifle", &"smg", &"sniper", &"m590", &"m1887", &"mag7"]
const SIDEARM_ID := &"pistol"
const GEAR := {
    &"grenade": {"id": &"grenade", "name": "Grenade", "price": 150, "info": "+1 charge   /   Hold to cook, release to throw"},
}
const ARMOR_ID := &"armor"
const ARMOR_PRICE := 350
const ARMOR_POINTS := 100.0
const ARMOR_REDUCTION := 0.25

static func weapon(id: StringName) -> WeaponData:
    return load("res://data/weapons/%s.tres" % id) as WeaponData

static func price(id: StringName) -> int:
    if GEAR.has(id):
        return GEAR[id].price
    return ARMOR_PRICE if id == ARMOR_ID else weapon(id).price

## Show full body damage, not a single pellet.
static func describe(w: WeaponData) -> String:
    var dmg := "%d dmg" % roundi(Ballistics.shot_damage(w, 0.0))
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
            "info": "Vest   /   Reduces all damage by %d%%" % roundi(100 * ARMOR_REDUCTION)})
    return out
