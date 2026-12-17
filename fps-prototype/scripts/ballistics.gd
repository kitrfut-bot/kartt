class_name Ballistics
extends RefCounted
## Pure shooting maths, kept free of nodes so tools/unit_tests.gd can check it headless.

## Damage falloff between `falloff_start` and `falloff_end` metres.
static func damage_at(base: float, dist: float, falloff_start: float, falloff_end: float, min_mult: float, exponent := 1.0) -> float:
	if dist <= falloff_start:
		return base
	if dist >= falloff_end:
		return base * min_mult
	var t := (dist - falloff_start) / (falloff_end - falloff_start)
	return base * lerpf(1.0, min_mult, pow(t, exponent))

## Full shot before armor or HP capping. HitBox applies its own zone multiplier.
static func shot_damage(w: WeaponData, distance: float, head := false) -> float:
	var body := damage_at(w.damage * w.pellets, distance, w.falloff_start, w.falloff_end,
			w.min_damage_mult, w.falloff_exponent)
	return body * w.headshot_multiplier if head else body

## Random direction inside a cone of half-angle `half_angle_deg` around the basis' forward (-Z).
## sqrt() on the radius makes the spread uniform over the disc instead of clumping at the centre.
static func cone_direction(aim: Basis, half_angle_deg: float, rng: RandomNumberGenerator) -> Vector3:
	if half_angle_deg <= 0.0:
		return (-aim.z).normalized()
	var off := deg_to_rad(half_angle_deg) * sqrt(rng.randf())
	var roll := rng.randf() * TAU
	var local := Vector3(sin(off) * cos(roll), sin(off) * sin(roll), -cos(off))
	return (aim * local).normalized()

## Pixels from the crosshair centre for a spread angle, for a vertical FOV and viewport height.
static func spread_to_pixels(spread_deg: float, fov_deg: float, viewport_height: float) -> float:
	return tan(deg_to_rad(spread_deg)) / tan(deg_to_rad(fov_deg * 0.5)) * viewport_height * 0.5
