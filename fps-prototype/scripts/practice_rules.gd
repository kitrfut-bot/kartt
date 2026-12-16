class_name PracticeRules
extends Resource
## Editable lobby values; the active simulation receives a separate copy.

const ARENAS := ["Port 08", "Foundry"]
const ASSIST := ["Off", "Low", "High", "Very High"]

@export_range(1, 4) var blue_size := 4
@export_range(1, 4) var red_size := 4
@export_range(1, 13) var rounds_to_win := 4
@export_range(5, 60) var buy_time := 15
@export_range(30, 300) var round_time := 120
@export_range(0, 99999) var starting_coins := 1000

@export var unlimited_ammo := false
@export_range(-1, 99) var grenades := 1
@export_range(-1, 99) var walls := 2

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
	copy.walls = clampi(walls, -1, 99)
	copy.bot_difficulty = clampi(bot_difficulty, 0, 2)
	copy.aim_assist = clampi(aim_assist, 0, 3)
	copy.camera_mode = clampi(camera_mode, 0, 2)
	copy.map_id = clampi(map_id, 0, 1)
	return copy
