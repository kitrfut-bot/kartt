extends RefCounted
## Level zero is the standard finish. Higher tiers include every previous effect.

const Finish := preload("res://scripts/frost_finish.gd")
const SKINS := {
	&"rifle": ["Glacier Fang", Color("62eaff")],
	&"smg": ["Aurora Pulse", Color("63ffd5")],
	&"sniper": ["Midnight Crown", Color("b6a0ff")],
	&"m590": ["Blizzard Howl", Color("81baff")],
	&"m1887": ["Solstice Ember", Color("ffc37b")],
	&"mag7": ["Polar Bloom", Color("ffa5de")],
	&"pistol": ["Diamond Dust", Color("bcf8ff")],
}
const SIGNATURES := {
	&"rifle": "Lightning", &"smg": "Soundwave", &"sniper": "Eclipse", &"m590": "Eruption",
	&"m1887": "Firebird", &"mag7": "Lotus", &"pistol": "Prism",
}
const EFFECTS := [&"finish", &"switch", &"spread", &"hit", &"feed", &"confirm", &"quatra"]
const TITLES := ["Ice finish", "Switch effect", "Bullet spread", "Hit effect", "Kill feed", "Kill confirm", "Quatra"]
const DETAILS := [
	"Ice finish, reload glow and crystal trails.",
	"Draw your gun in a sweep of frost.",
	"An ice burst follows each shot.",
	"Frost shards mark confirmed hits.",
	"Your eliminations light up the feed.",
	"A frozen emblem confirms each kill.",
	"A frozen crown for your final shot.",
]

static func accent(id: StringName) -> Color:
	return SKINS[id][1]

static func effect_color(id: StringName) -> Color:
	return Color("ff6640") if id == &"m590" else accent(id)

static func unlocked(level: int, effect: StringName) -> bool:
	var index := EFFECTS.find(effect)
	return index >= 0 and level > index

static func apply(model: MeshInstance3D, id: StringName, level: int, foreground := false) -> void:
	if id in SKINS and level > 0:
		Finish.apply(model, id, level, accent(id), foreground)

static func recharge(model: MeshInstance3D, progress: float) -> void:
	var material := model.material_override as ShaderMaterial
	if material and material.shader == Finish.FROST:
		material.set_shader_parameter("recharge", clampf(progress, 0.0, 1.0))

static func clean_levels(raw: Variant) -> Dictionary:
	var levels := {}
	if raw is Dictionary:
		for id in SKINS:
			var n: Variant = raw.get(id)
			if (n is int or n is float) and n >= 1 and n <= EFFECTS.size() and int(n) == n:
				levels[id] = int(n)
	return levels
