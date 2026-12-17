class_name Combatant
extends CharacterBody3D
## Shared practice combat rules for player and bots.

signal hurt(attacker: Combatant, amount: float, head: bool, down: bool, source: StringName)
signal revived(helper: Combatant)

const TEAM_BLUE := 0
const TEAM_RED := 1
const HIT_LAYERS := [32, 8]  # Blue, Red
const BLEED_SECONDS := 30.0
const REVIVE_SECONDS := 5.0
const REVIVE_RANGE := 2.5
const CRAWL_SPEED := 1.2
const MAX_HEALTH := 200.0
const DOWN_HEALTH := 60.0
const REVIVE_HEALTH := 60.0

@export var max_health := MAX_HEALTH
var health := MAX_HEALTH
var armor := 0.0
var team := TEAM_BLUE
var rules := PracticeRules.new()
var in_match := false
var frozen := false
var knocked := false
var bleed_left := 0.0
var revive_progress := 0.0
var revive_target: Combatant
var last_head := false
var _downer: Combatant
var _down_head := false

## SceneTree groups include every viewport, even those with separate physics spaces.
func world_nodes(group: StringName) -> Array[Node3D]:
    var world := get_world_3d()
    var members: Array[Node3D] = []
    for node in get_tree().get_nodes_in_group(group):
        if node is Node3D and node.get_world_3d() == world and not node.is_queued_for_deletion():
            members.append(node)
    return members

func play_step(volume: float) -> void:
    var cue := &"step"
    for i in get_slide_collision_count():
        var hit := get_slide_collision(i)
        if hit.get_normal().y > 0.6 and hit.get_collider().get_meta(&"surface", &"concrete") == &"metal":
            cue = &"step_metal"
            break
    SFX.play_3d(cue, global_position, volume, randf_range(0.9, 1.1))

func is_alive() -> bool:
    return false

func is_standing() -> bool:
    return is_alive() and not knocked

func hp() -> float:
    return health

func aim_point(head: bool) -> Vector3:
    if knocked:
        return global_position + Vector3.UP * (0.62 if head else 0.4)
    return global_position + Vector3.UP * (1.62 if head else 1.15)

func _nearest_ally(downed: bool, radius := INF, require_los := false) -> Combatant:
    var closest: Combatant
    var best := radius * radius
    for node in world_nodes(&"combatants"):
        var ally := node as Combatant
        if not ally or ally == self or ally.team != team or not ally.is_alive() or ally.knocked != downed:
            continue
        var distance := global_position.distance_squared_to(ally.global_position)
        if distance <= best and (not require_los or _can_revive(ally)):
            closest = ally
            best = distance
    return closest

func _can_revive(ally: Combatant) -> bool:
    if not is_standing() or frozen or not rules.knock_revive or not is_instance_valid(ally):
        return false
    if ally.team != team or not ally.knocked or ally.frozen or not ally.is_inside_tree() or ally.is_queued_for_deletion():
        return false
    if ally.get_world_3d() != get_world_3d() or global_position.distance_to(ally.global_position) > REVIVE_RANGE:
        return false
    var ray := PhysicsRayQueryParameters3D.create(aim_point(false), ally.aim_point(false), 1)
    return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func nearest_downed_ally() -> Combatant:
    return _nearest_ally(true, REVIVE_RANGE, true)

func _cancel_revive() -> void:
    revive_target = null
    revive_progress = 0.0

func _interrupt_revives() -> void:
    _cancel_revive()
    if knocked:
        for helper in world_nodes(&"combatants"):
            if helper is Combatant and helper.revive_target == self:
                helper._cancel_revive()

func _tick_revive(ally: Combatant, delta: float) -> bool:
    if not _can_revive(ally):
        _cancel_revive()
        return false
    if ally != revive_target:
        revive_target = ally
        revive_progress = 0.0
    revive_progress += delta / REVIVE_SECONDS
    if revive_progress >= 1.0 or is_equal_approx(revive_progress, 1.0):
        ally._clear_knock()
        ally.health = minf(REVIVE_HEALTH, ally.max_health)
        ally._on_revived()
        ally.revived.emit(self)
    return true

func _clear_knock() -> void:
    _interrupt_revives()
    knocked = false
    bleed_left = 0.0
    _downer = null
    last_head = false

func _tick_bleed(delta: float) -> void:
    if frozen or not knocked:
        return
    bleed_left -= delta
    if bleed_left <= 0.00001:
        var killer := _downer if is_instance_valid(_downer) else null
        _clear_knock()
        health = 0.0
        last_head = _down_head
        _die(last_head, killer)

func take_damage(amount: float, point: Vector3, is_head := false, attacker: Combatant = null, source: StringName = &"bullet") -> Dictionary:
    if not is_alive() or (in_match and frozen) or not is_finite(amount) or amount <= 0.0:
        return {}
    if attacker != null:
        if not is_instance_valid(attacker) or not attacker.is_inside_tree() or attacker.get_world_3d() != get_world_3d():
            return {}
        if attacker.team == team and not rules.friendly_fire:
            return {}
    if rules.headshot_only and source == &"bullet" and not is_head:
        return {"blocked": true}
    _interrupt_revives()
    var absorbed := minf(armor, amount * Catalog.ARMOR_REDUCTION)
    armor -= absorbed
    var dealt := minf(amount - absorbed, health)
    health -= dealt
    var down := health <= 0.0 and not knocked and rules.knock_revive and _nearest_ally(false) != null
    if down:
        knocked = true
        health = DOWN_HEALTH
        armor = 0.0
        bleed_left = BLEED_SECONDS
        _downer = attacker
        _down_head = is_head
        velocity.x = 0.0
        velocity.z = 0.0
    var killed := health <= 0.0
    if killed:
        _clear_knock()
    last_head = is_head
    _on_damage_received(dealt, point, attacker, down)
    hurt.emit(attacker, dealt, is_head, down, source)
    if killed:
        _die(is_head, attacker)
    return {"killed": killed, "head": is_head, "down": down, "damage": dealt}

func _on_damage_received(_amount: float, _point: Vector3, _attacker: Combatant, _down: bool) -> void:
    pass

func _on_revived() -> void:
    pass

func _die(_headshot: bool, _killer: Combatant) -> void:
    pass
