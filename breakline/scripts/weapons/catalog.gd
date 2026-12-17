extends RefCounted

const WEAPONS := {
	"ump": preload("res://resources/weapons/ump.tres"),
	"mp40": preload("res://resources/weapons/mp40.tres"),
	"m590": preload("res://resources/weapons/m590.tres"),
	"m1887": preload("res://resources/weapons/m1887.tres"),
	"mag7": preload("res://resources/weapons/mag7.tres"),
	"awm": preload("res://resources/weapons/awm.tres"),
}

const MODELS := {
	"ump": preload("res://scenes/weapons/ump.tscn"),
	"mp40": preload("res://scenes/weapons/mp40.tscn"),
	"m590": preload("res://scenes/weapons/m590.tscn"),
	"m1887": preload("res://scenes/weapons/m1887.tscn"),
	"mag7": preload("res://scenes/weapons/mag7.tscn"),
	"awm": preload("res://scenes/weapons/awm.tscn"),
}


static func ids() -> Array:
	return WEAPONS.keys()


static func get_weapon(id: String) -> Resource:
	return WEAPONS.get(id)


static func model(id: String) -> Node3D:
	var scene: PackedScene = MODELS.get(id)
	return scene.instantiate() if scene else null
