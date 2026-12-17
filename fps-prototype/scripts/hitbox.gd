class_name HitBox
extends Area3D
## Damage zone on the "hitbox" physics layer. Hitscan rays look for these, never for the
## enemy's movement capsule, so head and body can have different multipliers.

@export var damage_multiplier := 1.0
@export var is_head := false

var actor: Node = null    ## the enemy that owns this zone; set by the enemy in _ready

## Returns {} when nothing was hurt, otherwise {"killed": bool, "head": bool}.
func hit(damage: float, point: Vector3, attacker: Combatant = null, weapon: WeaponData = null) -> Dictionary:
	if actor == null or not is_instance_valid(actor) or not actor.has_method("take_damage"):
		return {}
	var multiplier := weapon.headshot_multiplier if is_head and weapon != null else damage_multiplier
	return actor.take_damage(damage * multiplier, point, is_head, attacker)
