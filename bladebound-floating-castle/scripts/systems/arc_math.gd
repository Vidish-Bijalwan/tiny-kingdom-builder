class_name BBArc
extends RefCounted
## Sword-skill arc maths extracted from main.gd (structure round, Dec 2026).
## Pure static functions: no scene access, no state. The trajectory preview
## and the real projectile share these, so the preview stays an honest
## simulation (same origin, speed and gravity as the launched projectile).
##
## Interface:
##   BBArc.GRAVITY                      -- arc gravity (m/s^2)
##   BBArc.launch_speed(power)          -- charge 0..1 -> launch speed
##   BBArc.position_at(origin, vel, t)  -- point on the arc at time t
##   BBArc.flight_time(origin, vel, ground_fn)
##       stepped sim until the arc crosses ground + 0.3 m; ground_fn is
##       Callable(x, z, from_y) -> float (main passes Terrain.ground_height,
##       keeping this module terrain-free and unit-testable)
##   BBArc.fill_points(origin, vel, total, out, count = 41) -> Vector3
##       fills caller-owned `out` (resized once, then reused -- the aiming
##       preview calls this every frame, so no per-frame Array allocation);
##       returns the landing point (last point)
##   BBArc.base_aoe_radius(power_name)  -- unmodified AoE radius; main
##       multiplies by the skill-tree mod for the selected power

const GRAVITY := 22.0
const POINT_COUNT := 41


static func launch_speed(power: float) -> float:
	return lerpf(13.0, 38.0, power)


static func position_at(origin: Vector3, vel: Vector3, time: float) -> Vector3:
	return origin + vel * time + Vector3(0, -0.5 * GRAVITY, 0) * time * time


static func flight_time(origin: Vector3, vel: Vector3,
		ground_fn: Callable) -> float:
	var t := 0.05
	while t < 4.0:
		var pos := position_at(origin, vel, t)
		if vel.y - GRAVITY * t < 0.0 \
				and pos.y <= ground_fn.call(pos.x, pos.z, pos.y) + 0.3:
			return t
		t += 0.05
	return t


static func fill_points(origin: Vector3, vel: Vector3, total: float,
		out: Array, count: int = POINT_COUNT) -> Vector3:
	if out.size() != count:
		out.resize(count)
	for i in count:
		out[i] = position_at(origin, vel, total * float(i) / float(count - 1))
	return out[count - 1]


static func aoe_mod_key(power_name: String) -> String:
	# Skill-tree mod key; unknown powers fall back to fire (pre-extraction
	# behaviour of main._aoe_radius).
	match power_name:
		"frost", "lightning", "dash": return power_name + "_aoe_mult"
		_: return "fire_aoe_mult"


static func base_aoe_radius(power_name: String) -> float:
	match power_name:
		"frost": return 7.5
		"lightning": return 5.0
		"dash": return 2.4
		_: return 4.6
