extends "res://director/pattern.gd"
## Beam, armour and artillery belong to one attack. Spent munitions and
## burning asphalt persist independently, only while their owner is alive.
const Rig = preload("res://models/regent.gd")
enum Move { BASIC, CORRIDOR, MARCH, FORT }
const MINE_RADIUS := 3.65
const SHELL_RADIUS := 5.2
const FIRE_WIDTH := 2.45
class Hazard:
	var base: Node3D
	var mark: MeshInstance3D
	var a: Vector3
	var b: Vector3
	var mine := false
	var origin: Vector3
	var age := 0.
	var timer := 0.

var move := Move.BASIC
var shots := 0
var runs := 0
var shield := 0.
var plates: Array[Node3D] = []
var exposed: Array[Node3D] = []
const PLATE := AABB(Vector3(-1.28,-1.26,-.23),Vector3(2.56,2.52,.68))
const CORE := AABB(Vector3(-.57,-.61,-.12),Vector3(1.14,1.22,.29))
var intact: Array[bool] = [true,true]
var beams: Array[MeshInstance3D] = []
var markers: Array[MeshInstance3D] = []
var shells: Array[MeshInstance3D] = []
var goals: Array[Vector3] = []
var hazards: Array[Hazard] = []
var fire := ShaderMaterial.new()
var curtain: ArrayMesh
var clock := 0.
var crossed := false
var previous := Vector3.ZERO
var aim_range := 0.
var launch_points: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO,Vector3.ZERO]

func mount(rig: Rig) -> void:
	fire.shader = preload("res://assets/shaders/regent_fire.gdshader")
	var mesh := preload("res://models/mesh_builder.gd").new()
	for x: float in [-1.6,0.,1.6]:
		mesh.quad(Vector3(x,0,-1.2),Vector3(x,0,1.2),Vector3(x,2.,1.2),Vector3(x,2.,-1.2),HOT)
	for z: float in [-.67,.67]:
		mesh.quad(Vector3(-2.44,0,z),Vector3(2.44,0,z),Vector3(2.44,2.,z),Vector3(-2.44,2.,z),HOT)
	curtain = mesh.bake()
	for i in 2:
		var plate := art.group(rig)
		plates.append(plate)
		var engine := art.group(rig,Vector3(1.47 if i else -1.47,1.29,4.55))
		exposed.append(engine)
		engine.hide()
		art.box(engine,Vector3.ZERO,Vector3(1.17,1.24,.19),Art.INK)
		for j in 5:
			var vent := art.box(engine,Vector3(0,(j-2)*.218,.125),Vector3(.91,.102,.105),Art.RED)
			vent.material_override = Bot._glow(HOT if j==2 else FIRE)
		art.box(plate,Vector3.ZERO,Vector3(2.56,2.52,.46),Art.INK)
		art.box(plate,Vector3(0,0,.24),Vector3(2.31,2.16,.2),Color("88341c"))
		for j in 3:
			var bar := art.box(plate,Vector3(0,j*.63-.63,.39),Vector3(1.69,.13,.09),Art.GOLD)
			bar.rotation.z = .29 if i==0 else -.29
		for side: int in [-1,1]:
			art.box(plate,Vector3(side*1.14,0,.35),Vector3(.1,2.3,.16),Art.GOLD)
		beams.append(line(HOT))
		beams.append(line(Color("ff551956")))
	for i in 3:
		var shell := projectile(false)
		shell.hide()
		shells.append(shell)
		var mark := disc(Vector3.ZERO,SHELL_RADIUS,false)
		mark.hide()
		markers.append(mark)

	_plates(0.)

func _plates(extension: float) -> void:
	shield = extension
	for i in 2:
		var plate := plates[i]
		var side := 1. if i else -1.
		plate.visible = intact[i]
		plate.position = Vector3(side*lerpf(1.47,1.29,shield),lerpf(1.29,1.86,shield),4.61+.28*shield)
		plate.rotation.y = -side*.18*(1.-shield)
		plate.scale = Vector3(lerpf(.53,1.,shield),lerpf(.56,1.,shield),1.)

func breach(i: int) -> void:
	intact[i] = false
	exposed[i].show()

func open_core(point: Vector3) -> bool:
	for i in 2:
		if not intact[i] and CORE.grow(.004).has_point(exposed[i].to_local(point)): return true
	return false

func plan(shooting: bool) -> void:
	if shooting:
		move = [Move.BASIC,Move.CORRIDOR,Move.FORT][shots%3]
	else:
		move = Move.MARCH if runs%2==1 else Move.BASIC

func lock(body: Node3D, shooting: bool, distance: float) -> void:
	aim_range = distance
	crossed = false
	if shooting: shots += 1
	else: runs += 1
	previous = body.position
	goals.clear()
	if move==Move.FORT:
		if intact.has(true): cue.emit("shield",body.position,-10.)
		for i in 3:
			var point := body.to_global(Vector3((i-1)*11.5,0.,distance))
			goals.append(point)
			markers[i].position = point+Vector3.UP*.21
			markers[i].visible = maxf(absf(point.x),absf(point.z))<60. and Ground.clear_path(point,point)

func reset_attack() -> void:
	for part in beams+markers+shells: part.hide()
	_plates(0.)
	move = Move.BASIC

func _corridor(body: Node3D, rig: Rig, driver: Vector3, progress: float, firing: bool) -> void:
	for i in 2:
		if not rig.guns[i].visible:
			beams[i*2].hide()
			beams[i*2+1].hide()
			continue
		var side := signf(rig.pivot(i).x)
		var closing := smoothstep(0.,1.,progress)
		var start_angle := clampf(atan2(8.,aim_range),.27,.68)
		rig.guns[i].rotation.y = side*lerpf(start_angle,atan2(-1.54,maxf(3.,aim_range-2.)),closing)
		var tip := body.to_global(rig.muzzle(i))
		var a := flat(tip)
		var b := clip(a,a+body.basis*rig.line(i)*42.)
		var h := Vector3.UP*tip.y
		var floor_y := Vector3.UP*.26
		var width := .23 if firing else .032
		span(beams[i*2],a+h,b+h,width,width)
		span(beams[i*2+1],a+floor_y,b+floor_y,2.96,.06)
		if firing and not crossed and on_line(driver,a,b,1.48):
			crossed = true
			harm.emit(23,tip)

func _barrage(body: Node3D, rig: Rig, driver: Vector3, progress: float, firing: bool, load_up: float) -> void:
	_plates(smoothstep(0.,.42,load_up)*(1.-smoothstep(.88,1.,progress)))
	for i in 2:
		rig.guns[i].rotation = Vector3(.69*shield,0,0)
	for i in 3:
		if not markers[i].visible: continue
		if not rig.guns[i%2].visible and not shells[i].visible:
			markers[i].hide()
			continue
		charge(markers[i],load_up*.58+progress*.42)
		var t := clampf((progress-.12*i)/.63,0.,1.)
		if not firing or t<=0.: continue
		var shell := shells[i]
		if not shell.visible:
			launch_points[i] = body.to_global(rig.muzzle(i%2))
			rig.discharge(i%2)
			cue.emit("howitzer",launch_points[i],-11.)
			shell.show()
		var a := launch_points[i]
		var b := goals[i]
		shell.position = a.lerp(b,t)+Vector3.UP*61.*t*(1.-t)
		shell.basis = Basis(Quaternion(Vector3.UP,(b-a+Vector3.UP*61.*(1.-2.*t)).normalized()))
		if t>=1.:
			shell.hide()
			markers[i].hide()
			impact.emit(b,SHELL_RADIUS)
			if driver.distance_to(b)<=SHELL_RADIUS and Ground.clear_path(driver,b): harm.emit(22,b)

func step(dt: float, body: Node3D, rig: Rig, driver: Vector3, armed: bool, firing: bool, left: float, config: Dictionary) -> void:
	driver = flat(driver)
	_age(dt,driver)
	if not armed and not firing: return
	var t := clampf(1.-left/config.duration,0.,1.) if firing else 0.
	var load_up := 1. if firing else clampf(1.-left/config.wind,0.,1.)
	match move:
		Move.CORRIDOR: _corridor(body,rig,driver,t,firing)
		Move.FORT: _barrage(body,rig,driver,t,firing,load_up)
		Move.MARCH:
			if firing and previous.distance_to(body.position)>=2.3:
				_burn(previous,body.position)
				previous = body.position

func lay_mines(body: Node3D) -> void:
	var initial := hazards.size()
	for i in 3:
		var point := body.to_global(Vector3((i-1)*6.8,0.,4.7))
		if maxf(absf(point.x),absf(point.z))>58. or not Ground.clear_path(body.position,point): continue
		var item := Hazard.new()
		item.a = point
		item.mine = true
		item.origin = body.to_global(Vector3((i-1)*1.5,1.9,3.8))
		item.base = art.group(self,item.origin)
		art.drum(item.base,Vector3.UP*.22,.79,.42,Art.INK)
		art.drum(item.base,Vector3.UP*.48,.66,.17,Art.GOLD)
		var fuse := art.drum(item.base,Vector3.UP*.65,.36,.19,Art.RED)
		fuse.material_override = Bot._glow(FIRE)
		item.mark = disc(point,MINE_RADIUS,false)
		hazards.append(item)
	if hazards.size()>initial: cue.emit("mines",body.position,-11.)

func _burn(a: Vector3, b: Vector3) -> void:
	var item := Hazard.new()
	item.a = a
	item.b = b
	item.base = art.group(self,a.lerp(b,.5))
	item.mark = line(Color("ff461c95"))
	span(item.mark,a+Vector3.UP*.21,b+Vector3.UP*.21,FIRE_WIDTH*2.,.09)
	item.base.look_at(b)
	var flame := MeshInstance3D.new()
	flame.mesh = curtain
	flame.material_override = fire
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	item.base.add_child(flame)
	hazards.append(item)

func _age(dt: float, driver: Vector3) -> void:
	if hazards.is_empty(): return
	clock += dt
	fire.set_shader_parameter("clock",clock)
	for i in range(hazards.size()-1,-1,-1):
		var h := hazards[i]
		h.age += dt
		h.timer -= dt
		var expired := false
		if h.mine:
			charge(h.mark,h.age/1.35)
			var t := minf(1.,h.age/.54)
			h.base.position = h.origin.lerp(h.a,t)+Vector3.UP*(4.8*t*(1.-t)+maxf(0.,.95-h.age)*absf(sin(h.age*TAU*2.)))
			h.base.rotation.x = TAU*t
			expired = h.age>=7.
			if not expired and h.age>=1.35 and driver.distance_to(h.a)<=MINE_RADIUS and Ground.clear_path(driver,h.a):
				harm.emit(16,h.a)
				impact.emit(h.a,MINE_RADIUS)
				cue.emit("mine_blast",h.a,-9.)
				expired = true
		else:
			expired = h.age>=3.6
			h.base.scale.y = (.91+.32*sin(h.age*21.+h.a.x))*maxf(.02,1.-smoothstep(3.,3.6,h.age))
			if not expired and h.timer<=0. and on_line(driver,h.a,h.b,FIRE_WIDTH):
				harm.emit(12,h.a)
				h.timer = .85
		if expired:
			h.mark.queue_free()
			h.base.queue_free()
			hazards.remove_at(i)
