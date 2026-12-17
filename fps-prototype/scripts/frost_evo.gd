extends RefCounted
## Level zero is the standard finish. Higher tiers include every previous effect.

const SKINS := {
	&"rifle": ["Glacier Fang", Color("62eaff")],
	&"smg": ["Aurora Pulse", Color("63ffd5")],
	&"sniper": ["Midnight Crown", Color("b6a0ff")],
	&"m590": ["Blizzard Howl", Color("81baff")],
	&"m1887": ["Solstice Ember", Color("ffc37b")],
	&"mag7": ["Polar Bloom", Color("ffa5de")],
	&"pistol": ["Diamond Dust", Color("bcf8ff")],
}
const EFFECTS := [&"finish", &"switch", &"spread", &"hit", &"feed", &"confirm", &"quatra"]
const TITLES := ["Ice finish", "Switch effect", "Bullet spread", "Hit effect", "Kill feed", "Kill confirm", "Quatra"]
const DETAILS := [
	"A crystalline finish with moving light.",
	"Draw your gun in a sweep of frost.",
	"An ice burst follows each shot.",
	"Frost shards mark confirmed hits.",
	"Your eliminations light up the feed.",
	"A frozen emblem confirms each kill.",
	"Eliminate the last enemy for a winter finale.",
]

static func accent(id: StringName) -> Color:
	return SKINS[id][1]

static func unlocked(level: int, effect: StringName) -> bool:
	return level > EFFECTS.find(effect) and effect in EFFECTS

static func clean_levels(raw: Variant) -> Dictionary:
	var levels := {}
	if raw is Dictionary:
		for id in SKINS:
			var n: Variant = raw.get(id)
			if (n is int or n is float) and n >= 1 and n <= EFFECTS.size() and int(n) == n:
				levels[id] = int(n)
	return levels
