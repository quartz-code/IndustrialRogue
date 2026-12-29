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
	camera.position = Vector3(1.48-1.97*push,8.85-3.1*push,9.3-2.16*push)+Vector3.UP*rig.position.y
	camera.look_at(to_global(Vector3(0,5.32+rig.position.y,1.79)))
	return elapsed>=DURATION
