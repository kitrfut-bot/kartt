extends RefCounted
## Applied to non-mouse look deltas only. Never acquire through a wall.

const CONE := [0.0, 3.5, 5.0, 6.0]
const SLOWDOWN := [0.0, 0.24, 0.4, 0.5]
const PULL := [0.0, 0.12, 0.24, 0.34]
const SNAP := 1.25

func adjust(player: Player, delta: Vector2) -> Vector2:
	var strength := player.rules.aim_assist
	if strength == 0 or delta.is_zero_approx() or not player.is_standing() or player.frozen:
		return delta
	var frame := player.camera_rig.global_transform
	var best := deg_to_rad(CONE[strength])
	var correction := Vector2.ZERO
	var found := false
	var snap := false
	for node in player.world_nodes(&"combatants"):
		var target := node as Combatant
		if not target or not target.is_standing() or target.team == player.team:
			continue
		for head in ([true, false] if strength == 3 else [false]):
			var point := target.aim_point(head)
			var local := frame.basis.inverse() * (point - frame.origin)
			if local.z >= -0.1:
				continue
			var offset := Vector2(atan2(local.x, -local.z), -atan2(local.y, Vector2(local.x, local.z).length()))
			var distance := offset.length()
			if distance >= best or (head and distance > deg_to_rad(SNAP)):
				continue
			var space := player.get_world_3d().direct_space_state
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(frame.origin, point, 1)).is_empty():
				continue
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(player.aim_point(true), point, 1)).is_empty():
				continue
			correction = offset
			best = distance
			snap = head
			found = true
	if not found:
		return delta
	if player.invert_y:
		correction.y *= -1.0
	if snap and delta.length() < deg_to_rad(SNAP):
		return correction
	return delta * (1.0 - SLOWDOWN[strength]) + correction.limit_length(delta.length()) * PULL[strength]
