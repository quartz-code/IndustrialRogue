extends Node3D
## Keep the actual damaged airframe for a final radio check. The combat bot
## and all its attack markers can be freed immediately after the final hit.
const Kuzina = preload("res://director/kuzina.gd")
const DURATION := 4.
var camera := Camera3D.new()
var rig: Kuzina.Rig
var elapsed := 0.
var height := 0.
var bank := 0.
var spread := 0.

func begin(cat: Kuzina) -> void:
	global_transform = cat.global_transform
	height = cat.altitude
	bank = cat.bank
	rig = cat.rig
	spread = rig.spread
	# The final hit still calls impact() after evacuation. The detached hull
	# no longer receives the combat tick that normally clears its hit flash.
	cat.plating.clear()
	rig.hull.material_overlay = null
	rig.reparent(self)
	add_child(camera)
	camera.fov = 54.
	camera.make_current()
	tick(0.)

func tick(dt: float) -> bool:
	elapsed += dt
	var settle := smoothstep(0.,1.62,elapsed)
	var push := smoothstep(.5,2.7,elapsed)
	var lift := height*(1.-settle)
	var fold := spread*(1.-smoothstep(.72,2.,elapsed))
	rig.pilot.asleep = .63*smoothstep(1.43,1.82,elapsed)*(1.-smoothstep(2.26,2.53,elapsed))
	rig.pose(dt,elapsed+.79,1,lift,fold,bank*(1.-settle),0.,0.)
	rig.pilot.answer(elapsed-2.42)
	# The close camera stays above cover and follows the original heading.
	camera.position = Vector3(1.72-1.97*push,7.37-2.12*push,9.3-3.42*push)+Vector3.UP*rig.position.y
	camera.look_at(to_global(Vector3(0,5.09+rig.position.y,2.35)))
	return elapsed>=DURATION
