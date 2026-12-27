extends "res://models/thistle.gd"

# Same turret, attack cycle and damage as the ranked Thistle. The flat proving
# ground has just four solid covers and no terrain-height correction.
const Ground = preload("res://models/director_yard.gd")
var covers: Array[AABB] = []

func deploy(art: Art, level: int, players: int) -> void:
	super.deploy(art, level, players)
	yard = false
	edge_limit = 56.0
	for x: float in [-25, 25]:
		for z: float in [-25, 25]:
			covers.append(AABB(Vector3(x, 0, z) - Ground.COVER * .5, Ground.COVER))

func _clear_lane(direction: Vector3, d: float) -> bool:
	var end := position + direction*d
	for box in covers:
		if box.intersects_segment(position, end) != null:
			return false
	return true

func _update_lanes() -> void:
	super._update_lanes()
	for lane in lanes:
		var forward := lane.basis.z.normalized()
		var end := position + basis*forward*REACH
		var distance := REACH
		for box in covers:
			var hit: Variant = box.intersects_segment(position, end)
			if hit != null:
				distance = minf(distance, position.distance_to(hit))
		lane.position = forward * distance * .5 + Vector3.UP*.34
		lane.scale.z = maxf(distance, .01)

# Shortest visible detour around the first obstruction. Only the chase steers.
func _chase(dt: float, aim: Vector3, v: Vector3, pressure: float, d: float) -> Vector3:
	var target := position + aim
	var nearest := INF
	var block := AABB()
	for box in covers:
		var hull := box.grow(clearance)
		var hit: Variant = hull.intersects_segment(position, target)
		if hit != null and position.distance_squared_to(hit) < nearest:
			nearest = position.distance_squared_to(hit)
			block = hull
	if nearest == INF:
		return super._chase(dt, aim, v, pressure, d)
	var corners: Array[Vector3] = []
	for x: float in [block.position.x-1.6, block.end.x+1.6]:
		for z: float in [block.position.z-1.6, block.end.z+1.6]:
			corners.append(Vector3(x, 0, z))
	var best := INF
	var waypoint := target
	for a in corners:
		if block.intersects_segment(position, a) != null: continue
		for b in corners:
			if block.intersects_segment(a, b) != null: continue
			if not block.has_point(target) and block.intersects_segment(b, target) != null: continue
			var cost := position.distance_to(a) + a.distance_to(b) + b.distance_to(target)
			if cost < best:
				best = cost
				waypoint = a
	return super._chase(dt, waypoint-position, Vector3.ZERO, pressure, d)

func _stop_at_cover(before: Vector3) -> bool:
	for box in covers:
		if box.grow(clearance).intersects_segment(before, position) != null:
			position = before
			return true
	return false

func push_away(from: Vector3) -> void:
	var before := position
	super.push_away(from)
	_stop_at_cover(before)

func advance(dt: float, target: Vector3, velocity: Vector3, pressure: float,
		car: Node3D = null, bodies: Array = []) -> bool:
	var before := position
	var hit := super.advance(dt, target, velocity, pressure, car, bodies)
	if _stop_at_cover(before):
		if phase == Phase.STRIKE: recover()
		return false
	return hit
