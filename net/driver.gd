extends RefCounted

const Yard=preload("res://models/scrapyard.gd")
const Run=preload("res://run.gd")
const Handling=preload("res://handling.gd")
const Spec=preload("res://net/spec.gd")
const Service=preload("res://models/service.gd")
const DOWN_TIME:=35.
const RESCUE_TIME:=4.
var id:int
var slot:int
var nick:String
var body:=CharacterBody3D.new()
var run:=Run.new()
var drive:=Handling.new()
var model:Dictionary
var paint:Dictionary
var command:=0
var fire_edges:=0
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
	var hit:=CollisionShape3D.new()
	body.add_child(hit)
	Spec.Chassis.driving_hitbox(hit,model)
	destination=Vector3([-2.,2.,-6.,6.][slot],0,20.-[0.,2.,4.,5.][slot])
	destination=Yard.on_ground(destination)
	body.position=destination
	var art=run.art
	model.generator.setup(art,body,true,car.mounted,model.mounts,model.hinge,true)
	var slots:=[]
	for site:Dictionary in model.mounts.values():
		var code:int=car.mounted[site.key]
		if site.kind=="aux": slots.append(code)
		if code>=0 and site.side in ["back","roof","flank"]:
			var part:=Service.component(art,body.get_node("Suspension"),code)
			part.name=site.key
			Service.mount(part,site,code)
			if site.kind=="control":
				var key:String=site.key.trim_suffix("_ai")
				part.position=model.mounts[40+Spec.Parts.GUNS.find(key)].pos+Spec.Parts.adapter(car.mounted[key])
			part.rotation.y=site.yaw
	Service.local_materials(body)
	Spec.Coat.markings(art,body.get_node("Suspension"),model)
	Spec.Coat.apply(body,model,paint)
	if local:
		# The cockpit camera excludes our exterior. Spectator mode reveals it.
		for mesh:GeometryInstance3D in body.find_children("*","GeometryInstance3D",true,false):
			mesh.layers=2
	drive.eye=model.eye
	run.guns.configure(car.mounted,car.modes,model,car.drones)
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
	body.position=Yard.on_ground(body.position.lerp(destination-Vector3.BACK.rotated(Vector3.UP,yaw)*drive.speed*minf(gap,.09),w))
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

# Keep the original turret data intact. Five words per mortar, one for the set.
# A full four-car frame is 1176 bytes including the team header.
const MORTAR_OFFSET:=56
const STRIDE:=72
func pack() -> PackedFloat32Array:
	var sys=run.systems
	var data:=PackedFloat32Array([slot,seq,body.position.x,body.position.z,body.rotation.y,drive.speed,drive.steer,run.hp,run.max_hp,sys.energy,sys.temperature,sys.phase,int(sys.field),int(sys.turbo),run.safe_drive,run.reloads[0],run.reloads[1],run.surge,run.suction,run.safe,picking,down,progress,run.kills,run.threat.x,run.threat.z,minf(100.,run.threat_range),int(left)])
	for index in 3:
		var g:=run.guns.stations[index]
		var status:int=g.status+8*int(g.auto)+16*run.guns.supply.pack(index)
		data.append_array(PackedFloat32Array([g.yaw,g.pitch,g.delay,status]))
	data.append(run.guns.hit_time)
	if run.guns.has_module():
		var roof:=run.guns.stations[0]
		var point:Vector3=roof.lock_point
		var target:int=roof.lock_id
		# Two exact words preserve integer identities past float32's 24-bit precision.
		data.append_array(PackedFloat32Array([roof.ammo,roof.secondary_ammo,roof.secondary_delay,
			roof.missiles,roof.missile_delay,roof.lock_state,roof.lock_progress,
			point.x,point.y,point.z,roof.optic_yaw,roof.optic_pitch,roof.get("arc_pitch",0.),
			target & 65535,target >> 16]))
	data.resize(STRIDE)
	for index in 3:
		var offset:=MORTAR_OFFSET+5*index
		if run.guns.mortars.has(index): run.guns.mortars[index].pack(data,offset)
		elif run.guns.stations[index].code not in Spec.Parts.MODULES: data[offset]=run.guns.stations[index].get("ammo",0)
	data[STRIDE-1]=run.guns.active_set
	return data

func unpack(a:PackedFloat32Array,i:int,local:bool,lag:float) -> void:
	for n in 3:
		var g:=run.guns.stations[n]
		var j:=i+28+4*n
		g.yaw=a[j]
		g.pitch=a[j+1]
		g.delay=a[j+2]
		g.status=int(a[j+3])&7
		g.auto=bool(int(a[j+3])&8)
		run.guns.supply.unpack(n,int(a[j+3])>>4)
		if g.has("ammo") and g.code not in Spec.Parts.MODULES: g.ammo=int(a[i+MORTAR_OFFSET+n*5])
	run.guns.hit_time=a[i+40]
	if not local: run.guns.select_set(int(a[i+STRIDE-1]))
	for slot:int in run.guns.mortars: run.guns.mortars[slot].unpack(a,i+MORTAR_OFFSET+5*slot)
	if run.guns.has_module():
		var roof:=run.guns.stations[0]
		roof.ammo=int(a[i+41])
		roof.secondary_ammo=int(a[i+42])
		roof.secondary_delay=a[i+43]
		roof.missiles=int(a[i+44])
		roof.missile_delay=a[i+45]
		roof.lock_state=int(a[i+46])
		roof.lock_progress=a[i+47]
		roof.lock_point=Vector3(a[i+48],a[i+49],a[i+50])
		roof.optic_yaw=a[i+51]
		roof.optic_pitch=a[i+52]
		roof.arc_pitch=a[i+53]
		roof.lock_id=int(a[i+54]) | (int(a[i+55]) << 16)
	run.guns.supply.waiting.clear()
	run.guns.supply.collect(run.guns)
	seq=int(a[i+1])
	destination=Yard.on_ground(Vector3(a[i+2],0,a[i+3]))
	yaw=a[i+4]
	gap=0.
	if local:
		# Compare at estimated delivery time. Preserve unacknowledged steering.
		var ahead:=Vector3.FORWARD.rotated(Vector3.UP,yaw)*a[i+5]*lag
		correction=destination+ahead-body.position
		correction.y=0.
		angle_error=angle_difference(body.rotation.y,yaw)
		if correction.length()>4.:
			body.position=destination
			correction=Vector3.ZERO
		drive.speed=lerpf(drive.speed,a[i+5],.32)
	else:
		drive.speed=a[i+5]
		drive.steer=a[i+6]
	run.hp=int(a[i+7])
	run.max_hp=int(a[i+8])
	var sys=run.systems
	sys.energy=a[i+9]
	sys.temperature=a[i+10]
	sys.phase=int(a[i+11])
	sys.field=a[i+12]>0
	sys.turbo=a[i+13]>0
	run.safe_drive=a[i+14]
	run.reloads[0]=a[i+15]
	run.reloads[1]=a[i+16]
	run.surge=a[i+17]
	run.suction=a[i+18]
	run.safe=a[i+19]
	down=a[i+21]
	progress=a[i+22]
	run.kills=int(a[i+23])
	run.threat=Vector3(a[i+24],0,a[i+25])
	run.threat_range=a[i+26]
	if a[i+27]>0:
		left=true
		body.hide()
