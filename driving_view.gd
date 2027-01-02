extends RefCounted

const PATH:="user://driving.cfg"
const PIVOT:=Vector3(0,3.38,0)
var impact:=0.
var recoil:=0.
var outside:=true
var edge_limit:=43.8
var distance:=7.5
var boom:=7.5
var spring:=SphereShape3D.new()

func _init() -> void:
	spring.radius=.24
	var cfg:=ConfigFile.new()
	if cfg.load(PATH)==OK:
		outside=cfg.get_value("view","outside",true)==true
		var value=cfg.get_value("view","distance")
		if value is float and is_finite(value): distance=clampf(value,5.,12.)
	boom=distance

func save() -> void:
	var cfg:=ConfigFile.new()
	cfg.set_value("view","outside",outside)
	cfg.set_value("view","distance",distance)
	if cfg.save(PATH)!=OK: push_warning("Не удалось сохранить вид камеры")

func center(guns) -> void:
	guns.look=Vector2(0,-.17 if outside else 0.)

func toggle(guns) -> void:
	outside=not outside
	center(guns)
	save()

func update(dt:float,body:CharacterBody3D,cam:Camera3D,guns,shake:=0.) -> void:
	impact=maxf(0.,impact-dt)
	recoil*=exp(-dt*17.)
	var dash:=cam.get_node("InstrumentBinnacle") as Node3D
	var frame:=Basis.from_euler(Vector3(guns.look.y,guns.look.x,0))
	guns.boom=0.
	if not guns is Dictionary and guns.mortar and guns.mortar.aiming:
		dash.hide()
		cam.set_cull_mask_value(2,true)
		var cursor:Vector3=guns.mortar.cursor
		var focus:=body.global_position.lerp(cursor,.58)
		var half_span:=maxf(12.,body.global_position.distance_to(cursor)*.6+6.)
		var altitude:=half_span/tan(deg_to_rad(cam.fov*.5))+5.
		cam.global_transform=Transform3D(Basis(Vector3.RIGHT,-PI/2),focus+Vector3.UP*altitude)
		return
	if outside:
		var reach:=minf(12.,distance+body.velocity.length()*.035)
		var q:=PhysicsShapeQueryParameters3D.new()
		q.shape=spring
		q.transform.origin=body.to_global(PIVOT)
		q.exclude=[body.get_rid()]
		q.collision_mask=5
		q.motion=body.basis*frame.z*reach
		var safe:=reach*body.get_world_3d().direct_space_state.cast_motion(q)[0]
		# Arena collision walls are lower than the camera. Keep the boom inside their footprint.
		var edge:=preload("res://models/scrapyard.gd").WALL-1.2 if body.get_parent().has_meta("scrapyard") else edge_limit
		for axis in [0,2]:
			var step:float=q.motion[axis]/reach
			if absf(step)>.001: safe=minf(safe,maxf(0.,(edge*signf(step)-body.position[axis])/step))
		boom=minf(safe,lerpf(boom,reach,1.-exp(-dt*8.)))
		if boom>2.9:
			guns.boom=boom
	var external:bool=guns.boom>0.
	cam.set_cull_mask_value(2,external)
	dash.visible=not external
	if external:
		cam.transform=Transform3D(frame,PIVOT+frame.z*boom)
		cam.rotate_object_local(Vector3.RIGHT,recoil*.067*shake)
		if impact>0:
			cam.rotate_object_local(Vector3.FORWARD,impact*.12*sin(impact*63.)*shake)
	else:
		cam.position+=frame.z*recoil*.35*shake
		cam.rotate_object_local(Vector3.RIGHT,recoil*.08*shake)
		var rest:=cam.basis
		cam.basis=frame*rest
		dash.basis=cam.basis.inverse()*rest
