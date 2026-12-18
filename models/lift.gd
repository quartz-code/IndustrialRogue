extends Node3D

const Parts = preload("res://parts.gd")
const Builder = preload("res://models/machines.gd")
const Vehicle = preload("res://models/vehicle.gd")
const RISE := .36
const FRAME_Y := .345
var motion:Tween
var pads:Node3D
var pistons:Node3D
var car:StaticBody3D
var raised:=false
var car_height:=0.

func setup(art,body:StaticBody3D,profile) -> void:
	car=body
	var base:=Builder.new()
	var saddle:=Builder.new()
	var rods:=Builder.new()
	for side in [-1,1]:
		var x:float=.736*side
		base.plate(Vector3(x,.043,0),Vector3(.442,.084,1.52),base.DARK)
		saddle.plate(Vector3(x,FRAME_Y-.066,0),Vector3(.328,.084,1.31),base.PAINT)
		for j in 8:
			saddle.plate(Vector3(x+.166*side,FRAME_Y-.066,.133*j-.465),Vector3(.007,.061,.055),base.RUBBER,.002,Vector3(.4,0,0))
		for z in [-.48,.48]:
			var p:=Vector3(x,0,z)
			base.rod(p+Vector3.UP*.075,p+Vector3.UP*.219,.159,base.IRON,16)
			base.rod(p+Vector3.UP*.155,p+Vector3.UP*.19,.164,base.PAINT,16)
			base.rod(p+Vector3.UP*.204,p+Vector3.UP*.226,.148,base.RUBBER,16)
			rods.rod(p,p+Vector3.UP,.099,base.EDGE,16)
			saddle.plate(p+Vector3.UP*(FRAME_Y-.012),Vector3(.262,.024,.259),base.RUBBER)
			for s in [-1,1]:
				var bolt:=p+Vector3(side*.165,.081,.159*s)
				base.rod(bolt,bolt+Vector3.UP*.025,.026,base.EDGE,6)
	Vehicle.mesh_node(art,self,base.bake(),"workshop")
	pads=Vehicle.mesh_node(art,self,saddle.bake(),"rover")
	pistons=Vehicle.mesh_node(art,self,rods.bake(),"rover")
	pistons.position.y=.204
	raised=needs_lift(profile)
	set_height(RISE if raised else 0.)

func needs_lift(profile) -> bool:
	for i:int in profile.mounts:
		if profile.mounts[i].kind=="wheel" and profile.at(i)<0:
			return true
	return false

func busy() -> bool:
	return motion!=null and motion.is_running()

func set_height(height:float) -> void:
	car_height=height
	car.position.y=position.y+height
	pads.position.y=height
	pistons.scale.y=FRAME_Y-.108+height-pistons.position.y

func sync(profile,sound) -> void:
	var up:=needs_lift(profile)
	if up==raised: return
	raised=up
	if sound: sound.at("lift_up" if up else "lift_down",car.position,-15)
	motion=create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	motion.tween_method(set_height,car.position.y-position.y,RISE if up else 0.,.52 if up else .43).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if sound: motion.tween_callback(func(): sound.at("seat",car.position,-19))
