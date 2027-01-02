extends Node3D

const Spec=preload("res://net/spec.gd")
const Service=preload("res://models/service.gd")
const Lift=preload("res://models/lift.gd")
var body:StaticBody3D
var lift:Node3D
var lid:Node3D
var lid_motion:Tween
var internals:Array[Node3D]=[]
var avatar:Node3D
var label:Label3D
var config:Dictionary={}
var art
var mounts:Dictionary
var remote:=false

# Public configurations already contain catalogue keys, never private serials.
func catalog(code:int) -> int: return code
func at(index:int) -> int: return config.mounted[mounts[index].key]

func setup(factory,slot:int,local_slot:int) -> void:
	art=factory
	remote=slot!=local_slot
	position=Spec.BAYS[slot]-Spec.BAYS[local_slot]
	var tint:Color=Spec.COLORS[slot]
	var builder:=preload("res://models/mesh_builder.gd").new()
	for s in [-1,1]:
		builder.plate(Vector3(2*s,.015,0),Vector3(.085,.025,7),tint,0.)
		for j in 6:
			builder.plate(Vector3(2.28*s,.023,-1.25+j*.5),Vector3(.38,.022,.16),tint,0.,Vector3(0,.5*s,0))
		builder.plate(Vector3(4.5,1.421,1+.754*s),Vector3(1.21,.57,.021),tint,0.)
		builder.plate(Vector3(-4.406,2.15,3.038*s),Vector3(.95,1.69,.048),tint)
		var num:Label3D=art.sign3(self,Vector3(-4.406,2.27,3.076*s),"%02d"%(slot+1),art.INK,.011)
		num.rotation.y=PI if s<0 else 0.
	builder.plate(Vector3(0,4.75,-3.6),Vector3(5.56,.72,.15),art.INK)
	builder.plate(Vector3(0,4.36,-3.6),Vector3(5.56,.055,.15),tint)
	var stripes:=MeshInstance3D.new()
	add_child(stripes)
	stripes.mesh=builder.bake()
	stripes.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label=art.sign3(self,Vector3(0,4.75,-3.5),"",tint,.005)
	reset(slot)

func reset(slot:int) -> void:
	for node in [body,lift,avatar]:
		if is_instance_valid(node): node.free()
	internals.clear()
	config={}
	label.text="ПОСТ  %02d    /    СВОБОДЕН"%(slot+1)

func sync(m:Dictionary) -> void:
	label.text="ПОСТ  %02d    /    %s"%[m.slot+1,m.nick]
	if not remote: return
	if not is_instance_valid(avatar):
		avatar=preload("res://net/avatar.gd").new()
		add_child(avatar)
		avatar.setup(art,m)
	else: avatar.update_state(m)
	var c:Dictionary=m.car
	var rebuild:bool=config.is_empty() or config.model!=c.model or config.mounted!=c.mounted
	var model:Dictionary=Spec.Chassis.TYPES[c.model]
	var rotated:bool=not config.is_empty() and config.hood!=c.hood
	var paint_changed:bool=rebuild or config.style!=c.style
	config=c
	mounts=model.mounts
	if rebuild or (rotated and mounts[40].has("service_frame")):
		if is_instance_valid(body): body.free()
		internals.clear()
		body=StaticBody3D.new()
		add_child(body)
		art.collider(body,model.bounds).position.y=model.bounds.y*.5
		model.generator.setup(art,body)
		lid=Service.bay(art,body,model.mounts,model.hinge)
		lid.rotation.x=1.32 if c.hood else 0.
		Service.service_frame(body,c.hood)
		for index:int in mounts:
			if Service.enclosed(mounts,mounts[index],c.hood): continue
			var code:=at(index)
			if code<0: continue
			var part:=Service.component(art,body,code)
			if mounts[index].side=="bay":
				internals.append(part)
				part.visible=c.hood
			Service.mount(part,mounts[index],code)
			if mounts[index].kind=="control":
				part.position=mounts[index-3].pos+Spec.Parts.adapter(at(index-3))
			part.rotation.y=mounts[index].yaw
		Service.local_materials(body)
		Spec.Coat.markings(art,body,model)
		if not is_instance_valid(lift):
			lift=Lift.new()
			add_child(lift)
			lift.setup(art,body,self)
		else:
			var y:float=lift.car_height
			lift.car=body
			lift.set_height(y)
			lift.sync(self,null)
	elif rotated:
		if lid_motion and lid_motion.is_valid(): lid_motion.kill()
		lid_motion=lid.create_tween()
		for part in internals: part.show()
		lid_motion.tween_property(lid,"rotation:x",1.32 if c.hood else 0.,.38)
		if not c.hood:
			lid_motion.tween_callback(func():
				for part in internals: part.hide())
	if paint_changed: Spec.Coat.apply(body,model,c.style)
