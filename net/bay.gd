extends Node3D

const Spec=preload("res://net/spec.gd")
const Service=preload("res://models/service.gd")
const Lift=preload("res://models/lift.gd")
var body:StaticBody3D
var lift:Node3D
var lid:Node3D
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
	for s in [-1,1]:
		art.box(self,Vector3(2*s,.015,0),Vector3(.085,.025,7),tint)
		for j in 6:
			art.box(self,Vector3(2.28*s,.023,-1.25+j*.5),Vector3(.38,.022,.16),tint).rotation.y=.5*s
	art.box(self,Vector3(0,4.75,-3.6),Vector3(5,.72,.15),art.INK)
	art.box(self,Vector3(0,4.36,-3.6),Vector3(5,.055,.15),tint)
	label=art.sign3(self,Vector3(0,4.75,-3.5),"",tint,.005)
	reset(slot)

func reset(slot:int) -> void:
	for node in [body,lift,avatar]:
		if is_instance_valid(node): node.free()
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
	config=c
	mounts=model.mounts
	if rebuild:
		if is_instance_valid(body): body.free()
		body=StaticBody3D.new()
		add_child(body)
		art.collider(body,model.bounds).position.y=model.bounds.y*.5
		model.generator.setup(art,body)
		lid=Service.bay(art,body,model.mounts,model.hinge)
		lid.rotation.x=1.32 if c.hood else 0.
		for index:int in mounts:
			var code:=at(index)
			if code<0: continue
			var part:=Service.component(art,body,code)
			part.position=mounts[index].pos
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
		lid.create_tween().tween_property(lid,"rotation:x",1.32 if c.hood else 0.,.38)
	Spec.Coat.apply(body,model,c.style)
