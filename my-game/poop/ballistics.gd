class_name Ballistics
extends RefCounted
## How a Poop flies: fast gravity plus a share of the Wind. All static.

const POOP_GRAVITY := 25.0
## Share of the Wind that accelerates a Poop (metres per second squared per metre per second of Wind).
const WIND_PUSH := 0.6
## The most a throw can change the Poop's horizontal velocity from the Gull's, in metres per second.
const MAX_THROW := 15.0
const MAX_FALL_TIME := 10.0
const MIN_HEIGHT := 0.1
const HIT_STEP := 0.05


## Seconds a Poop takes to fall `height` metres from rest.
static func fall_time(height: float) -> float:
	return sqrt(2.0 * maxf(height, MIN_HEIGHT) / POOP_GRAVITY)


static func position_at(start: Vector3, velocity: Vector3, wind: Vector3, time: float) -> Vector3:
	return start + velocity * time + 0.5 * (wind * WIND_PUSH + Vector3.DOWN * POOP_GRAVITY) * time * time


## Where a Poop reaches `ground_y`, ignoring anything in the way.
static func landing_point(start: Vector3, velocity: Vector3, wind: Vector3, ground_y := 0.0) -> Vector3:
	var height := maxf(start.y - ground_y, MIN_HEIGHT)
	var time := (velocity.y + sqrt(velocity.y * velocity.y + 2.0 * POOP_GRAVITY * height)) / POOP_GRAVITY
	var point := position_at(start, velocity, wind, time)
	point.y = ground_y
	return point


## The level velocity that lands on `target` in still air, at most `MAX_THROW` away from the Gull's horizontal velocity.
static func launch_velocity(start: Vector3, target: Vector3, gull_velocity: Vector3) -> Vector3:
	var gull_level := Vector3(gull_velocity.x, 0.0, gull_velocity.z)
	var travel := Vector3(target.x - start.x, 0.0, target.z - start.z)
	var needed := travel / fall_time(start.y - target.y)
	return gull_level + (needed - gull_level).limit_length(MAX_THROW)


## The first thing the flight between the two times touches (an `intersect_ray` result), areas included.
static func segment_hit(space: PhysicsDirectSpaceState3D, start: Vector3, velocity: Vector3, wind: Vector3, from_time: float, to_time: float, mask: int) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(position_at(start, velocity, wind, from_time), position_at(start, velocity, wind, to_time), mask)
	query.collide_with_areas = true
	return space.intersect_ray(query)


## Empty when nothing is hit within `max_time` seconds.
static func first_hit(space: PhysicsDirectSpaceState3D, start: Vector3, velocity: Vector3, wind: Vector3, mask: int, max_time := MAX_FALL_TIME) -> Dictionary:
	var time := 0.0
	while time < max_time:
		var hit := segment_hit(space, start, velocity, wind, time, time + HIT_STEP, mask)
		if not hit.is_empty():
			return hit
		time += HIT_STEP
	return {}
