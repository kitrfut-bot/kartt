class_name Combatant
extends CharacterBody3D
## Shared base for the player and bots, so either can target, hurt and be hurt by the other
## through one interface. Teams: 0 = blue (the player's side), 1 = red.

const TEAM_BLUE := 0
const TEAM_RED := 1

var team := TEAM_BLUE

func is_alive() -> bool:
    return false

func hp() -> float:
    return 0.0

## Returns {} if nothing happened, else {"killed": bool, "head": bool}.
func take_damage(_amount: float, _point: Vector3, _is_head := false, _attacker: Combatant = null) -> Dictionary:
    return {}
