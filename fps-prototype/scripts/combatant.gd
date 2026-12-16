class_name Combatant
extends CharacterBody3D
## Shared base for the player and bots, so either can target, hurt and be hurt by the other
## through one interface. Teams: 0 = blue (the player's side), 1 = red.

const TEAM_BLUE := 0
const TEAM_RED := 1

var team := TEAM_BLUE
var rules := PracticeRules.new()

## SceneTree groups include every viewport, even those with separate physics spaces.
func world_nodes(group: StringName) -> Array[Node3D]:
    var world := get_world_3d()
    var members: Array[Node3D] = []
    for node in get_tree().get_nodes_in_group(group):
        if node is Node3D and node.get_world_3d() == world:
            members.append(node)
    return members

func is_alive() -> bool:
    return false

func hp() -> float:
    return 0.0

## Returns {} if nothing happened, else {"killed": bool, "head": bool}.
func take_damage(_amount: float, _point: Vector3, _is_head := false, _attacker: Combatant = null) -> Dictionary:
    return {}
