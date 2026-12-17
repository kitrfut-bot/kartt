extends RefCounted

const DEFAULTS := {
	"a": 1, "b": 1, "coins": 1500, "ammo": true, "throwables": true, "walls": 3,
	"grenades": 2, "head_only": false, "rounds": 5, "revive": 3.0, "map": 0,
}
const LIMITS := {
	"a": [1, 4], "b": [1, 4], "coins": [0, 999999], "walls": [0, 99],
	"grenades": [0, 99], "rounds": [1, 25], "map": [0, 1],
}
