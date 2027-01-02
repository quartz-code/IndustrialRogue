extends SceneTree
# Isolated station, profile, rig and debris tests. No arena or live saves.
const Driver=preload("res://net/driver.gd")
const Profile=preload("res://profile.gd")
const Parts=Profile.Parts
const Fx=preload("res://fx.gd")
const Supply=preload("res://supply.gd")
var stage:=Node3D.new()
var checks:=0
var failed:=0
var events:Array[int]=[]

func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		failed+=1
		push_error(label)

func _initialize() -> void:
	exercise.call_deferred()

func exercise() -> void:
	root.add_child(stage)
	economy()
	cabins()
	for code:int in Parts.GUN_CODES: cycle(code)
	parallel()
	packets()
	await debris()
	print("Supply checks ",checks," failures ",failed)
	quit(int(failed>0))

func economy() -> void:
	var p:=Profile.new()
	p.path="user://drones-%d.save"%Time.get_ticks_usec()
	check(p.drones==1 and not p.buy(26),"starter")
	p.credits=2500
	check(p.buy(25) and p.owns(27) and p.commit_mount(40,18,true),"Arbalet sold separately")
	p.held=27
	check(p.commit_mount(40,27,false) and p.restore() and p.at(40)==27,"mount")
	var legacy:Dictionary=FileAccess.open(p.path,FileAccess.READ).get_var()
	legacy.erase("drones")
	var f:=FileAccess.open(p.path,FileAccess.WRITE)
	f.store_var(legacy)
	f.close()
	check(p.restore() and p.drones==1,"legacy v4")
	for cost:int in Parts.DRONE_PRICES:
		var before:=p.credits
		var n:=p.drones
		check(p.buy(26) and p.restore() and p.credits==before-cost and p.drones==n+1,"buy and persist")
	check(not p.buy(26),"cap")
	legacy.drones=99
	f=FileAccess.open(p.path,FileAccess.WRITE)
	f.store_var(legacy)
	f.close()
	check(not p.restore() and p.drones==6,"reject invalid count")
	var other:=Profile.new()
	other.credits=500
	other.path="user://absent-folder/drone.save"
	check(not other.buy(26) and other.drones==1 and other.credits==500,"rollback")
	var snap:=Driver.Spec.snapshot(other)
	check(not Driver.Spec.valid(snap.merged({drones=9},true)),"reject invalid roster")

func cabins() -> void:
	var geometry:=[]
	var art:=preload("res://art.gd").new()
	for model:Dictionary in Profile.Chassis.TYPES.values():
		var camera:=Camera3D.new()
		root.add_child(camera)
		camera.position=model.eye
		art.cockpit(camera,model.id)
		var panel:=camera.get_node("InstrumentBinnacle")
		var mesh:Mesh=panel.find_children("*","MeshInstance3D",false,false)[0].mesh
		var signature:=mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
		check(panel.get_meta("hull")==model.id and signature not in geometry and panel.has_node("Lamp2"),model.id)
		geometry.append(signature)
		camera.free()
		for code:int in Parts.MODULES:
			var car:=Driver.Spec.snapshot(Profile.new())
			car.model=model.id
			car.mounted.roof=code
			car.mounted.starboard=25
			var d:=Driver.new()
			d.setup(stage,1,{slot=0,nick="A",car=car},false)
			var roof:=d.body.get_node("Suspension/roof") as MeshInstance3D
			var side:=d.body.get_node("Suspension/starboard") as MeshInstance3D
			check(roof.position==model.mounts[40].pos and roof.scale.is_equal_approx(Vector3.ONE*Parts.TURRET_SCALE),"scale and base")
			check(not (roof.transform*roof.get_aabb()).intersects(side.transform*side.get_aabb()),"bases")
			check(d.run.guns.driver_eye==model.eye and d.drive.eye==model.eye,"view and ray")
			d.run.free()
			d.body.free()

func record(_serial:int,key:int,_p:Vector3,_v:Vector3) -> void:
	events.append(key)

func cycle(code:int) -> void:
	var car:=Driver.Spec.snapshot(Profile.new())
	car.mounted.roof=code
	var d:=Driver.new()
	d.setup(stage,1,{slot=0,nick="A",car=car},false)
	var a:=d.run.guns
	var g:=a.stations[0]
	var spec:=Parts.spec(code)
	var service:=a.supply
	events.clear()
	service.discarded.connect(record)
	d.body.position=Vector3.ZERO
	a.pose(d.body,.01)
	check(service.count==1 and service.rig.bots.size()==1 and service.rig.sockets[0][0].visible,"initial prop %d"%code)
	if code==27:
		check(g.ammo==200 and d.body.has_node("Suspension/roof/Traverse/Elevation"),"RM-127")
		a.trigger=1
		for i in 200:
			d.run.systems.energy=100
			a.step(.11,d.run,d.body)
		check(a.shots==200 and g.ammo==0,"200 shots")
		a.trigger=0
	elif code in Parts.MORTARS:
		var m:=a.mortars[0]
		m.ammo=0
		m.phase=m.Phase.RELOAD
		m.timer=spec.reload
	else: g.ammo=0
	var before:=a.shots
	for step in 100:
		a.trigger=1 if step<75 else 0
		a.step(spec.reload*.01,d.run,d.body)
		a.pose(d.body,spec.reload*.01)
		var boxes:Array=service.rig.sockets[0]
		if step==28: check(boxes[1].visible and boxes[2].visible and not boxes[0].visible,"lifting")
		if step==51: check(not boxes[1].visible and boxes[2].visible and events==[0],"one drop")
		if step==93:
			check(service.busy(0) and a.shots==before and (a.mortars[0].ammo if code in Parts.MORTARS else g.ammo)==0,"blocked")
	check(service.jobs.is_empty() and events==[0] and service.rig.sockets[0][0].visible,"service completion")
	check((a.mortars[0].ammo if code in Parts.MORTARS else g.ammo)==spec.magazine,"refilled")
	if code in Parts.MODULES:
		g.secondary_ammo=0
		g.missiles=0
		g.missile_delay=Parts.ATGM.service
		for i in 450: a.step(.02,d.run,d.body)
		check(events==[0,3,4] and g.missiles==4 and g.secondary_ammo==spec.secondary.magazine,"shared station")
	d.run.free()
	d.body.free()

func parallel() -> void:
	for count in range(1,7):
		var data:=Driver.Spec.snapshot(Profile.new())
		data.drones=count
		data.mounted.merge({roof=27,port=18,starboard=20},true)
		var d:=Driver.new()
		d.setup(stage,1,{slot=0,nick="Test",car=data},false)
		var a:=d.run.guns
		for g in a.stations: g.ammo=0
		var s:=a.supply
		events.clear()
		s.discarded.connect(record)
		var closest:=INF
		var time:=0.
		var first:=0.
		var teams:=true
		for frame in 410:
			a.step(1./60.,d.run,d.body)
			a.pose(d.body,1./60.)
			time+=1./60.
			if frame==0: check(s.jobs.size()==mini(count,3),"parallelism")
			for j:Dictionary in s.jobs.values(): teams=teams and j.team.size()<=2
			if first==0. and a.stations[0].ammo>0: first=time
			for i in count:
				for k in range(i):
					var delta:=s.rig.bots[i].position-s.rig.bots[k].position
					closest=minf(closest,(delta/Vector3(1.,.88,.75)).length())
		check(closest>.98,"worker separation %d %.3f"%[count,closest])
		check(teams and events.size()==3 and s.free_ids().size()==count,"capacity and release")
		if count==1: check(events==[0,1,2],"FIFO")
		if count>=4: check(first>0 and first<1.5,"pair faster")
		d.body.free()
		d.run.free()
	var queue:=Supply.new(3)
	queue.request(0)
	queue.request(0)
	queue.request(1)
	queue.dispatch()
	check(queue.jobs[0].team.size()==2 and queue.jobs[1].team.size()==1,"2 + 1")

func packets() -> void:
	var data:=Driver.Spec.snapshot(Profile.new())
	data.mounted.merge({roof=27,port=18,starboard=20},true)
	data.drones=6
	var host:=Driver.new()
	var peer:=Driver.new()
	for driver in [host,peer]: driver.setup(stage,1,{slot=0,nick="Test",car=data},false)
	var a:=host.run.guns
	for g in a.stations: g.ammo=0
	a.step(.77,host.run,host.body)
	var frame:=host.pack()
	var copy:=peer.run.guns
	for i in 3:
		peer.unpack(frame,0,false,0.)
		copy.supply.interpolate(copy,.05)
		copy.pose(peer.body,.05)
	check(frame.size()*4*4+24==1176 and copy.supply.rig.bots.size()==6,"frame budget and stable crew")
	for i in 3:
		check(copy.stations[i].ammo==0 and a.supply.jobs[i].team==copy.supply.jobs[i].team and not copy.stations[i].auto,"crew snapshot")
	copy.supply.interpolate(copy,10.)
	check(copy.supply.jobs.size()==3 and copy.stations[0].ammo==0,"no speculative refill")
	for driver in [host,peer]:
		driver.run.free()
		driver.body.free()

func debris() -> void:
	var fx:=Fx.new()
	root.add_child(fx)
	var car:=Node3D.new()
	root.add_child(car)
	var s:=Supply.new()
	var guns:=[{code=27}]
	var origin:=Vector3(0,2,0)
	var v:=Vector3(6,3,2)
	for id in [2,2,1]: s.receive_drop(id,0,origin,v,guns,fx)
	check(fx._active.size()==1,"deduplicate")
	var box:=fx._active[0].prop
	check(box.find_children("*","CollisionObject3D").is_empty() and box.get_child_count()==0,"no collisions with drivers")
	for frame in 120: fx.tick(1./60.,car,0.)
	check(fx._active[0].resting and box.position.x>3 and box.position.y<.2 and box.visible,"rest at ground")
	for frame in 160: fx.tick(1./60.,car,0.)
	await process_frame
	check(not is_instance_valid(box) and fx._active.is_empty(),"cleanup")
	var wall:=preload("res://art.gd").new().solid(stage,Vector3(1.,1.5,0),Vector3(.1,3.,4.),Color.GRAY)
	await physics_frame
	s.receive_drop(3,0,origin,Vector3(6,0,0),guns,fx)
	for frame in 60: fx.tick(1./60.,car,0.)
	check(fx._active[0].point.x<.95 and fx._active[0].velocity.x<0,"wall deflection")
	wall.free()
	for i in 50: s.receive_drop(4+i,0,origin,v,guns,fx)
	check(fx._active.size()==Fx.BUDGET[Fx.Kind.CARGO],"bounded debris")
	car.free()
	fx.free()
