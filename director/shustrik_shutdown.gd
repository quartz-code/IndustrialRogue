extends Node3D
## Retain only the damaged buggy. The combat bot and hazards retire on the final hit.
const Shustrik = preload("res://director/shustrik.gd")
const DURATION := 3.2
const CLICK := 1.48
var camera := Camera3D.new()
var rig: Shustrik.Rig
var elapsed := 0.

func begin(cat: Shustrik) -> void:
	global_transform = cat.global_transform
	rig = cat.rig
	cat.plating.clear()
	rig.hull.material_overlay = null
	rig.reparent(self)
	add_child(camera)
	camera.fov = 46.
	camera.make_current()
	tick(0.)

func tick(dt: float) -> bool:
	elapsed += dt
	# Stay inside the buggy's own footprint so a nearby concrete barrier
	# can never occlude the pilot, even if the last shot hit during a turn.
	var lift := smoothstep(.29,1.18,elapsed)
	var push := smoothstep(1.51,2.94,elapsed)
	rig.pilot.tap = smoothstep(.94,1.28,elapsed)-smoothstep(1.35,CLICK,elapsed)
	rig.pilot.look_up = .5*smoothstep(1.72,2.54,elapsed)
	rig.warning.visible = elapsed>=CLICK and fmod(elapsed-CLICK,.64)<.42
	rig.pose(dt,elapsed,0.,0.,false,0)
	camera.position = Vector3(.72-.94*lift,3.43-.71*lift+.37*push,3.05-.68*push)
	camera.look_at(to_global(Vector3(0,2.28+.18*push,.21-.35*push)))
	return elapsed>=DURATION
