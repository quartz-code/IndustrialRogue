extends SceneTree

const Yard=preload("res://models/scrapyard.gd")
const Vehicle=preload("res://models/vehicle.gd")
const Game=preload("res://main.gd")
const POINTS := [
	Vector3(-23,0,-10),Vector3(-19,0,-12),Vector3(-16,0,-17),
	Vector3(21,0,31),Vector3(24,0,-15),Vector3(19,0,-21),
	Vector3(-24,0,18),Vector3(-16,0,22),Vector3(2,0,-2),
	Vector3(5,0,-30),Vector3(-8,0,-20),Vector3(7,0,12)
]
var samples: Dictionary={}
var worst_old:=0.
var worst_new:=0.
var biggest_gap:=0.
var car:CharacterBody3D
var worst_pose:=Vector4.ZERO

func _initialize() -> void:
	exercise.call_deferred()

func lower_points(mesh:Mesh) -> PackedVector3Array:
	if not samples.has(mesh):
		var tyre:=PackedVector3Array()
		for si in mesh.get_surface_count():
			for v:Vector3 in mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]:
				if Vector2(v.y,v.z).length_squared()>.20: tyre.append(v)
		samples[mesh]=tyre
	return samples[mesh]

func contact() -> void:
	var mounts:Array=car.get_meta("axles")
	for i in mounts.size():
		var wheel:=car.get_node("Wheel%d"%i) as MeshInstance3D
		var forward:=wheel.global_transform
		var old:=forward
		old.origin.y=Yard.height(old.origin.x,old.origin.z)+float(mounts[i].pos.y)
		var gap:=INF
		for v in lower_points(wheel.mesh):
			var off:=forward.basis*v
			if off.y>-.36: continue
			var point:=forward.origin+off
			var surf:=Yard.height(point.x,point.z)
			var penetration:=surf-(old.origin.y+off.y)
			if penetration>worst_old:
				worst_old=penetration
				worst_pose=Vector4(car.position.x,car.rotation.y,car.position.z,i)
			worst_new=maxf(worst_new,surf-point.y)
			gap=minf(gap,point.y-surf)
		biggest_gap=maxf(biggest_gap,gap)

func exercise() -> void:
	var game:Game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.board()
	game.launch()
	game.set_physics_process(false)
	car=game.actor
	await physics_frame
	var trail:Mesh=preload("res://assets/models/trail.res")
	for tyre in 2:
		if tyre==1:
			for i in 4:
				var wheel:=car.get_node("Wheel%d"%i) as MeshInstance3D
				wheel.mesh=trail
		for position:Vector3 in POINTS:
			for angle in [0.,.39,1.14,2.38]:
				car.position=Yard.on_ground(position)
				car.rotation.y=angle
				Vehicle.animate(car,1./60.,11.0,.62)
				contact()
	# Also inspect a moving pass over the driveable south-east mound.
	car.position=Yard.on_ground(Vector3(21,0,32))
	car.rotation.y=0.
	game.handling.reset(car)
	for i in 105:
		game.drive(1./60.,.8,.065,false)
		if i%10==0: contact()
	var under:=Vehicle.underbody_pad(car.get_node("Suspension"))
	print("TYRE old=%.4f new=%.4f max_air=%.4f underbody=%.4f worst=%s"%[worst_old,worst_new,biggest_gap,under,worst_pose])
	var ok:=worst_old>.05 and worst_new<.001 and biggest_gap<.04 and under<.001
	if not ok: push_error("Tyre contact envelope outside tolerance")
	if "--capture-tyre" in OS.get_cmdline_user_args():
		car.position=Yard.on_ground(Vector3(worst_pose.x,0,worst_pose.z))
		car.rotation.y=worst_pose.y
		for i in 24: Vehicle.animate(car,1./60.,0.,0.)
		var wheel:=car.get_node("Wheel%d"%int(worst_pose.w)) as MeshInstance3D
		var focus:=wheel.global_position
		var cam:=Camera3D.new()
		game.world.add_child(cam)
		cam.current=true
		cam.fov=57.
		cam.position=focus+car.basis*Vector3(signf(wheel.position.x)*3.25,1.10,3.8)
		cam.look_at(focus+Vector3.UP*.50)
		game.hud.hide()
		for i in 4: await process_frame
		await RenderingServer.frame_post_draw
		var pic:=root.get_texture().get_image()
		if pic.save_jpg(OS.get_environment("IR_TYRE_SHOT"),.92)!=OK: ok=false
	game.sound.garage()
	await create_timer(.5).timeout
	game.queue_free()
	await process_frame
	await create_timer(.18).timeout
	quit(0 if ok else 1)
