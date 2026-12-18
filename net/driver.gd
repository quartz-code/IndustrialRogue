extends RefCounted

const Run=preload("res://run.gd")
const Handling=preload("res://handling.gd")
const Spec=preload("res://net/spec.gd")
const Service=preload("res://models/service.gd")
const DOWN_TIME:=35.
const RESCUE_TIME:=4.
const PICK_TIME:=10.
var id:int
var slot:int
var nick:String
var body:=CharacterBody3D.new()
var run:=Run.new()
var drive:=Handling.new()
var model:Dictionary
var paint:Dictionary
var command:=0
var seq:=0
var stale:=0.
var destination:Vector3
var yaw:=0.
var gap:=0.
var correction:=Vector3.ZERO
var angle_error:=0.
var distance:=0.
var inflicted:=0
var received:=0
var rescues:=0
var helper:=0
var progress:=0.
var down:=0.
var picking:=0.
var left:=false
var smoke:CPUParticles3D

func setup(world:Node3D, peer:int, member:Dictionary, local:bool) -> void:
	id=peer
	slot=member.slot
	nick=member.nick
	var car:Dictionary=member.car
	model=Spec.Chassis.TYPES[car.model]
	paint=car.style
	world.add_child(body)
	world.add_child(run)
	body.collision_layer=0
	body.collision_mask=1
	var shape:=CylinderShape3D.new()
	shape.radius=model.body_radius
	shape.height=model.body_height
	var hit:=CollisionShape3D.new()
	body.add_child(hit)
	hit.shape=shape
	hit.position.y=shape.height*.5+.02
	destination=Vector3([-2.,2.,-6.,6.][slot],0,20.-[0.,2.,4.,5.][slot])
	body.position=destination
	var art=run.art
	model.generator.setup(art,body,true,car.mounted,model.mounts,model.hinge,not local)
	var slots:=[]
	for site:Dictionary in model.mounts.values():
		var code:int=car.mounted[site.key]
		if site.kind=="aux": slots.append(code)
		if not local and code>=0 and site.side=="back":
			var part:=Service.component(art,body.get_node("Suspension"),code)
			part.position=site.pos
			part.rotation.y=site.yaw
	if not local:
		Service.local_materials(body)
		Spec.Coat.markings(art,body.get_node("Suspension"),model)
		Spec.Coat.apply(body,model,paint)
	drive.eye=model.eye
	run.configure(Run.Engineering.calculate(car.mounted,[true,true,false,car.perks[0],car.perks[1]],model),slots)

func active() -> bool:
	return not left and run.hp>0

func move(dt:float, predict:=false) -> void:
	stale+=dt
	var keys:=command if active() and picking<=0 and stale<.45 else 16
	var gas:=float((keys&1)-((keys>>1)&1))
	var turn:=float(((keys>>2)&1)-((keys>>3)&1))
	var brake:bool=(keys&16)!=0
	var sys=run.systems
	var spec=sys.spec
	var before:=body.position
	sys.control(gas,brake,drive.speed)
	if predict:
		var weight:=1.-exp(-dt*13.)
		var offset:=correction*weight
		correction-=offset
		body.move_and_collide(offset)
		body.rotate_y(angle_error*weight)
		angle_error*=1.-weight
	drive.step(dt,body,gas,turn,brake,sys.speed_limit(),sys.acceleration(),spec.grip*.01,spec.handling,spec.braking)
	distance+=before.distance_to(body.position)

func interpolate(dt:float) -> void:
	var w:=1.-exp(-dt*18.)
	gap+=dt
	body.position=body.position.lerp(destination-Vector3.BACK.rotated(Vector3.UP,yaw)*drive.speed*minf(gap,.09),w)
	body.rotation.y=lerp_angle(body.rotation.y,yaw,w)

func show_damage() -> void:
	if run.hp>0:
		if smoke: smoke.emitting=false
		return
	if smoke:
		smoke.emitting=true
		return
	smoke=CPUParticles3D.new()
	body.add_child(smoke)
	smoke.position=Vector3(.4,1.35,-1.7)
	smoke.amount=14
	smoke.lifetime=1.6
	smoke.direction=Vector3.UP
	smoke.gravity=Vector3(.24,1.3,0)
	smoke.initial_velocity_min=.7
	smoke.initial_velocity_max=1.2
	smoke.scale_amount_min=.22
	smoke.scale_amount_max=.56
	var mesh:=SphereMesh.new()
	mesh.radial_segments=7
	mesh.rings=4
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=Color("34333e")
	mesh.material=mat
	smoke.mesh=mesh
