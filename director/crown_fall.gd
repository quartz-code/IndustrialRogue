extends Node3D
## The actual diadem clears the throne and lands between the wreck and camera.
const Regent = preload("res://director/regent.gd")
const Effects = preload("res://director/machine_fx.gd")
const Ground = preload("res://models/director_yard.gd")
const RELEASE := .57
const BURST := 1.24
const LAND := 1.83
const DURATION := 3.17
var camera := Camera3D.new()
var crown := Node3D.new()
var flash := OmniLight3D.new()
var fx: Effects
var rig: Regent.Rig
var modules: Regent.Modules
var elapsed := 0.
var origin := Vector3.ZERO
var landing := Vector3.ZERO
var throne_start: Transform3D
var smoke_in := 0.
var tremor := 0.
var shake_scale := 1.
var high := false
var ash: ShaderMaterial

func begin(guard: Regent, effects: Effects, strength: float) -> void:
	fx = effects
	modules = guard.modules
	rig = guard.rig
	shake_scale = strength
	global_transform = guard.global_transform
	rig.reparent(self)
	throne_start = rig.throne.transform
	for core in rig.cores: core.hide()
	var jewel := rig.diadem
	add_child(crown)
	origin = to_local(jewel.to_global(jewel.get_aabb().get_center()))
	crown.position = origin
	jewel.reparent(crown)
	# If defeated with its nose against cover, film from above the roof.
	landing = Vector3(-3.3,1.02,6.6)
	var end := to_global(landing)
	high = not Ground.clear_path(global_position,to_global(Vector3(-5.,0.,13.)))
	if not Ground.clear_path(global_position,end) or maxf(absf(end.x),absf(end.z))>58.:
		landing = Vector3(-2.2,1.02,3.8)
		high = true
	add_child(flash)
	flash.light_color = Color("ff9c46")
	flash.position = Vector3(0,3.5,2.4)
	flash.omni_range = 13.
	add_child(camera)
	camera.make_current()
	_frame()

func tick(dt: float) -> bool:
	var before := elapsed
	elapsed = minf(DURATION,elapsed+dt)
	tremor *= exp(-dt*7.)
	if before<RELEASE and elapsed>=RELEASE:
		fx.rupture(to_global(origin),1.25,fx.YELLOW)
		fx.cue.emit("shear",crown.global_position,-8.)
		tremor = .14
	for i in 2:
		var at := .73+i*.21
		if before<at and elapsed>=at:
			var side := 1. if i else -1.
			fx.shed(modules.parts[i],global_basis*Vector3(-side,.35,.3))
			fx.shed(modules.parts[i+2],global_basis*Vector3(side,.15,.61))
	if before<BURST and elapsed>=BURST:
		tremor = .27
		ash = fx.scorch(rig)
		fx.rupture(to_global(Vector3(0,1.9,1.7)),3.6,fx.ORANGE)
		fx._shockwave(global_position,8.5,fx.YELLOW)
		fx.cue.emit("press",global_position,-9.)
	if before<LAND and elapsed>=LAND:
		var p := to_global(landing)
		fx._burst(p,21,6.)
		fx.cue.emit("scrap",p,-6.)
		tremor = .12
	if elapsed>BURST:
		ash.set_shader_parameter("cooling",smoothstep(BURST,DURATION,elapsed))
		smoke_in -= dt
		if smoke_in<=0.:
			smoke_in = .11
			fx.embers(to_global(Vector3(1.,2.,1.5)),1.44)
	_frame()
	return elapsed>=DURATION

func _frame() -> void:
	var t := clampf((elapsed-RELEASE)/(LAND-RELEASE),0.,1.)
	var rest := maxf(0.,elapsed-LAND)
	var bounce := maxf(0.,.32-rest)*absf(sin(rest*PI/.16))
	crown.position = origin.lerp(landing,t)+Vector3.UP*(17.*t*(1.-t)+1.4*bounce)
	crown.rotation = Vector3(PI*1.72*t+bounce,TAU*t,.31*sin(PI*t))
	var slump := smoothstep(RELEASE,BURST+.37,elapsed)
	rig.throne.position = throne_start.origin+Vector3(.34,-1.47,-.74)*slump
	rig.throne.rotation = throne_start.basis.get_euler()+Vector3(-.69,.13,-.56)*slump
	if elapsed>.12:
		rig.mask.material_overlay = null
		rig.chassis.get_node("Carrier").material_overlay = null
	flash.light_energy = 0. if elapsed<BURST else 12.*exp(-6.*(elapsed-BURST))
	var wide := smoothstep(.18,.99,elapsed)
	var low := smoothstep(1.34,2.77,elapsed)
	var eye := Vector3(3.35,3.53,7.5).lerp(Vector3(-2.4,4.7,16.9),wide)
	eye = eye.lerp(landing+Vector3(-1.63,1.13,5.55),low)
	if high: eye.y = maxf(eye.y,7.7)
	camera.position = eye+tremor*shake_scale*Vector3(sin(elapsed*53.),cos(elapsed*47.),0.)
	var focus := Vector3(0,4.14,.28).lerp(Vector3(-.7,4.56,2.45),wide)
	focus = focus.lerp(landing+Vector3(.51,.21,-.19),low)
	camera.fov = lerpf(44.,54.,wide)
	camera.look_at(to_global(focus))
