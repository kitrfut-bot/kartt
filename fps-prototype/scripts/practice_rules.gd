class_name PracticeRules
extends Resource
## Editable lobby values; the active simulation receives a separate copy.

const ARENAS := ["Port 08", "Foundry 01"]
const ASSIST := ["Off", "Low", "High", "Very High"]

const ROOM_FIELDS := [
	"blue_size", "red_size", "rounds_to_win", "buy_time", "round_time", "starting_coins",
	"unlimited_ammo", "grenades", "knock_revive", "friendly_fire", "headshot_only",
	"bot_difficulty", "aim_assist", "camera_mode", "map_id",
]

@export_range(1, 4) var blue_size := 4
@export_range(1, 4) var red_size := 4
@export_range(1, 13) var rounds_to_win := 4
@export_range(5, 60) var buy_time := 15
@export_range(30, 300) var round_time := 120
@export_range(0, 99999) var starting_coins := 1000

@export var unlimited_ammo := false
@export_range(-1, 99) var grenades := 1

@export var knock_revive := true
@export var friendly_fire := false
@export var headshot_only := false
@export_range(0, 2) var bot_difficulty := 1

@export_range(0, 3) var aim_assist := 1
@export_range(0, 2) var camera_mode := 0
@export_range(0, 1) var map_id := 0

func locked_copy() -> PracticeRules:
	var copy := duplicate() as PracticeRules
	copy.blue_size = clampi(blue_size, 1, 4)
	copy.red_size = clampi(red_size, 1, 4)
	copy.rounds_to_win = clampi(rounds_to_win, 1, 13)
	copy.buy_time = clampi(buy_time, 5, 60)
	copy.round_time = clampi(round_time, 30, 300)
	copy.starting_coins = clampi(starting_coins, 0, 99999)
	copy.grenades = clampi(grenades, -1, 99)
	copy.bot_difficulty = clampi(bot_difficulty, 0, 2)
	copy.aim_assist = clampi(aim_assist, 0, 3)
	copy.camera_mode = clampi(camera_mode, 0, 2)
	copy.map_id = clampi(map_id, 0, 1)
	return copy

func team_size(team: int) -> int:
	return blue_size if team == 0 else red_size

func to_room_dict() -> Dictionary:
	var data := {}
	for key in ROOM_FIELDS:
		data[key] = get(key)
	return data

static func from_room_dict(data: Variant) -> PracticeRules:
	if not data is Dictionary or data.size() != ROOM_FIELDS.size():
		return null
	var rules := PracticeRules.new()
	for key in ROOM_FIELDS:
		var value: Variant = data.get(key)
		if rules.get(key) is bool:
			if not value is bool:
				return null
			rules.set(key, value)
		else:
			# JSON decodes integers as floats. Reject fractions before assigning.
			if not (value is int or value is float) or int(value) != value:
				return null
			rules.set(key, int(value))
	return rules if rules.locked_copy().to_room_dict() == rules.to_room_dict() else null
