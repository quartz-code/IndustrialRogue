extends Node3D
## The actual combat rig outlives its AI. The camera and jets use chassis-local axes.
const Rig = preload("res://models/burmalda_rig.gd")
const Builder = preload("res://models/mesh_builder.gd")
const Art = preload("res://art.gd")
const Bot = preload("res://models/bots.gd")
const Effects = preload("res://director/machine_fx.gd")
const Modules = preload("res://director/modules.gd")
const DETONATION := 2.03
var fx: Effects
var mounts: Modules
var flash := OmniLight3D.new()
var smoke_in := 0.
var shake := 0.
var ash: ShaderMaterial
var shake_scale := 1.
const DURATION := 3.65
const IGNITION := .48
var pod := Node3D.new()
var camera := Camera3D.new()
var rig: Rig
var origin := Vector3.ZERO
var jets: Array[Node3D] = []
var fins: Array[Node3D] = []
var elapsed := 0.
var altitude := 0.
var pose_time := 0.
var stage := 1
signal launched

func begin(machine: Rig, art: Art, phase: int, clock: float, parts: Modules,
		effects: Effects, strength: float) -> void:
	fx = effects
	mounts = parts
	shake_scale = strength
	rig = machine
	stage = phase
	pose_time = clock
	global_transform = rig.global_transform
	altitude = global_position.y
	rig.reparent(self)
	add_child(pod)
	origin = to_local(rig.cabin.to_global(Rig.CAB_CENTER))
	pod.position = origin
	rig.cabin.reparent(pod)
	_thrusters(art)
	add_child(camera)
	add_child(flash)
	flash.light_color = Color("ff9c37")
	flash.light_energy = 0.
	flash.omni_range = 29.
	flash.position = Vector3(0,6.-altitude,-6.)
	camera.make_current()
	_frame()

func _thrusters(art: Art) -> void:
	var fin := Builder.new()
	fin.plate(Vector3(1.54,0,0),Vector3(3.43,.88,2.4),Rig.INK,.24)
	fin.plate(Vector3(1.5,.12,0),Vector3(3.29,.87,2.5),Rig.GOLD,.23)
	fin.plate(Vector3(3.19,.47,.12),Vector3(.34,2.,2.55),Rig.TYRE,.13,Vector3(.26,0,0))
	fin.plate(Vector3(3.2,.89,.24),Vector3(.39,.48,2.48),Rig.PINK,.09,Vector3(.26,0,0))
	for j in 3:
		fin.plate(Vector3(1.04+j*.58,.12,-1.24),Vector3(.27,.71,.13),Rig.INK,.04,Vector3(0,0,-.4))
	var wing := fin.bake()
	var base := Builder.new()
	for side: float in [-1.,1.]:
		var arm := Node3D.new()
		pod.add_child(arm)
		arm.position = Vector3(3.21*side,-.51,1.58)
		var shield := MeshInstance3D.new()
		shield.mesh = wing
		arm.add_child(shield)
		art.surface(shield,Color.WHITE,"crawler")
		fins.append(arm)
		var socket := Vector3(2.15*side,-2.36,.71)
		for j in 3:
			var start := socket+Vector3.DOWN*(j*.44)
			base.rod(start,start+Vector3.DOWN*.45,1.12-.13*j,[Rig.TYRE,Rig.GOLD,Rig.INK][j],12)
		var jet := Node3D.new()
		pod.add_child(jet)
		jet.position = socket + Vector3.DOWN*1.3
		jets.append(jet)
		for layer in 2:
			var plume := CylinderMesh.new()
			plume.radial_segments = 8
			plume.height = 3.6 if layer else 4.7
			plume.top_radius = .48 if layer else .77
			plume.bottom_radius = .035
			var flame := art.mesh(jet,Vector3.DOWN*plume.height*.5,plume,Color.WHITE)
			flame.material_override = Bot._glow(Color("fff7bd") if layer else Color("ff497adb"))
			flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var engine := MeshInstance3D.new()
	engine.mesh = base.bake()
	pod.add_child(engine)
	art.surface(engine,Color.WHITE,"crawler")

func tick(dt: float) -> bool:
	var previous := elapsed
	elapsed = minf(elapsed+dt,DURATION)
	shake *= exp(-dt*6.8)
	_frame()
	if previous < IGNITION and elapsed >= IGNITION:
		launched.emit()
		for jet in jets: fx._burst(jet.global_position,14,9.)
	for i in 2:
		var at := 1.29+i*.32
		if previous<at and elapsed>=at:
			var side := 1. if i else -1.
			fx.shed(mounts.parts[i],global_basis*Vector3(side,.36,.15))
			fx.rupture(rig.to_global(Vector3(side*5.,9.,-4.)),2.46,fx.FUCHSIA)
			shake = .18
	if previous<DETONATION and elapsed>=DETONATION:
		for i in 2:
			fx.shed(mounts.parts[i+2],global_basis*Vector3(1. if i else -1.,.51,.49))
			rig.drive.online[i] = false
			var wheel := rig.get_node("Wheel%d"%i) as MeshInstance3D
			fx.debris.throw_wheel(wheel,global_basis*Vector3(1. if i else -1.,.14,-.96))
		ash = fx.scorch(rig)
		fx.rupture(rig.to_global(Vector3(0,5.,-2.2)),7.4,fx.FUCHSIA)
		fx._shockwave(rig.global_position,19.,fx.ORANGE)
		fx.cue.emit("press",rig.global_position,-8.)
		shake = .64
	var age := elapsed-DETONATION
	if age>=0.:
		ash.set_shader_parameter("cooling",smoothstep(.1,1.66,age))
		flash.light_energy = 12.*exp(-age*5.)
		smoke_in -= dt
		if smoke_in<=0.:
			smoke_in = .095
			for side: float in [-1.,1.]:
				fx.embers(rig.to_global(Vector3(4.5*side,5.,-4.)),2.6)
	return elapsed >= DURATION

func _frame() -> void:
	var t := maxf(0.,elapsed-IGNITION)
	var tuck := smoothstep(.5,1.4,t)
	var away := maxf(0.,t-1.6)
	var rise := 10.*t*t/(1.+.65*t)+11.*away*away
	pod.position = origin + Vector3(2.*away*away,rise,-smoothstep(0.,.85,elapsed)*1.3)
	pod.rotation = Vector3(.055*sin(4.*t),-.17*tuck,-.08*sin(4.*t)*tuck+.26*away)
	for i in 2:
		fins[i].rotation = Vector3(0,0. if i else PI,lerpf(1.46,.21,tuck))
		jets[i].visible = t>0.
		jets[i].scale.y = .91+.16*sin(47.*t+i*3.)+.31*away
	# The disabled machine settles separately, including a mid-jump defeat.
	rig.position.y = -minf(altitude,10.*elapsed*elapsed)
	var collapse := smoothstep(1.35,2.52,elapsed)
	rig.wreck(stage,pose_time+elapsed,elapsed,collapse)
	# Get the pilot above the blast before revealing the empty vehicle.
	var reveal := smoothstep(.54,1.84,elapsed)
	var pan := smoothstep(1.65,DURATION,elapsed)
	var target := pod.position+Vector3(0,.1,-1.7)
	var wreck := Vector3(0,6.-altitude,-2.8)
	var focus := target.lerp(wreck+Vector3.UP*(7.1-5.8*pan),reveal)
	var wide := wreck+Vector3(-11.+21.*pan,7.+4.*pan,-38.+7.*pan)
	camera.position = (target+Vector3(1.4-.9*t,.1,-7.7)).lerp(wide,reveal)
	camera.position += shake*shake_scale*Vector3(sin(53.*t),cos(42.*t),0.)
	camera.fov = lerpf(48.,58.,reveal)
	camera.look_at(to_global(focus))
