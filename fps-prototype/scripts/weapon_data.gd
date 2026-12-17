class_name WeaponData
extends Resource
## One weapon's tuning. Duplicate a .tres in data/weapons/ to make a new gun, no code needed.

@export var id := &"rifle"               ## catalog id and file name (data/weapons/<id>.tres)
@export var display_name := "Rifle"
@export var price := 900                 ## coins in the buy menu; 0 = free starting weapon
@export var slot := 0                    ## 0 = primary, 1 = sidearm
@export var scope := false               ## draw a sniper scope when fully aimed
@export var model := &"rifle"            ## which in-game model to show
@export var sfx := &"rifle"              ## sound name in sfx.gd

@export_group("Fire")
@export var automatic := true
@export_enum("none", "pump", "lever", "bolt") var cycle := "none"
@export var sfx_pitch := 1.0
@export var fire_interval := 0.11        ## seconds between shots
@export var pellets := 1                 ## independent rays; grouped shots use one hit
@export var damage := 36.0               ## per pellet, before falloff and hitbox multiplier
@export var headshot_multiplier := 2.5
@export var weapon_range := 120.0
@export var falloff_start := 25.0
@export var falloff_end := 70.0
@export var min_damage_mult := 0.5
@export var falloff_exponent := 1.0      ## 1 = linear, >1 retains more damage at medium range
@export var noise_radius := 32.0         ## enemies within this many metres hear the shot

@export_group("Ammo")
@export var mag_size := 30
@export var reserve_start := 90
@export var reserve_max := 150
@export var reload_time := 1.7

@export_group("Spread (degrees, half-angle)")
@export var base_spread := 0.25
@export var move_spread := 1.4           ## added at full sprint speed
@export var air_spread := 2.2
@export var shot_bloom := 0.32           ## added per shot
@export var max_bloom := 2.6
@export var bloom_recovery := 5.0        ## degrees per second
@export var ads_spread_mult := 0.35

@export_group("Recoil and feel")
@export var recoil_pitch := 0.55         ## degrees of view climb per shot
@export var recoil_yaw := 0.22           ## random +- degrees per shot
@export var trauma_per_shot := 0.07
@export var kick_strength := 1.0         ## viewmodel push-back multiplier

@export_group("Aim down sights")
@export var ads_fov := 52.0
@export var ads_sens_mult := 0.55
