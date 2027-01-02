extends SceneTree
# Isolated data, scene and loopback tests. No launch.tscn or playable sortie.
const Profile=preload("res://profile.gd")
const Chassis=preload("res://chassis.gd")
const Session=preload("res://net/session.gd")
const Spec=Session.Spec
const Service=preload("res://models/service.gd")
const Arsenal=preload("res://arsenal.gd")
const Terminal=preload("res://ui/hulls.gd")
var failures:=0
var checks:=0
var art:=preload("res://art.gd").new()
var profile:=Profile.new()
var session=null
enum Mode { SHOP, FLEET }
var mode:=Mode.FLEET
var rebuilt:=false

func _initialize() -> void:
	exercise.call_deferred()

func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func can_switch() -> bool:
	return true

func rebuild_vehicle() -> void:
	rebuilt=true

func exercise() -> void:
	if not OS.get_environment("XDG_DATA_HOME").begins_with(ProjectSettings.globalize_path("res://.local-test/")):
		quit(2)
		return
	profile.path="user://hulls-test.save"
	var p:=profile
	check(not p.transact_hull("ba07",false) and not p.transact_hull("ba07",true),"insufficient / locked")
	p.credits=2500
	check(p.save(),"starter")
	var file:=FileAccess.open(p.path,FileAccess.READ)
	var legacy:Dictionary=file.get_var(false)
	file.close()
	legacy.erase("hulls")
	file=FileAccess.open(p.path,FileAccess.WRITE)
	file.store_var(legacy)
	file.close()
	check(p.restore() and p.hulls==["zenit"],"v4 without hull list")
	check(not Chassis.valid_hulls(["zenit","zenit"]) and not Chassis.valid_hulls(["zenit","x"]),"invalid list")
	var path:=p.path
	p.path+="/missing"
	check(not p.transact_hull("gk06",false) and p.credits==2500 and p.hulls==["zenit"],"sale rollback")
	p.path=path
	check(p.buy(21) and p.buy(22) and p.buy(18) and p.buy(20),"existing shop")
	p.mounted.port=18
	p.mounted.starboard=20
	p.mounted.aux_l=0
	p.mounted.aux_r=1
	p.mounted.roof=23
	p.mounted.roof_ai=22
	p.controls[23]=22
	p.automatic[23]=true
	var gear:=p.mounted.duplicate()
	var stock:=p.stock.duplicate()
	var terminal:=Terminal.new()
	root.add_child(terminal)
	terminal.size=Vector2(1280,720)
	terminal.open(self)
	for key:String in ["ba07","br04","gk06"]:
		var model:Dictionary=Chassis.TYPES[key]
		var before:=p.credits
		var previous:String=p.current.model
		terminal.select(key)
		if "--capture" in OS.get_cmdline_user_args():
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://.local-test/"+key+".png")
			terminal.angle(true)
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://.local-test/"+key+"-rear.png")
		terminal.apply_order()
		check(key in p.hulls and p.current.model==previous and p.credits==before-model.hull_price,"buy only")
		check(not p.transact_hull(key,false) and p.credits==before-model.hull_price,"deduplicate")
		terminal.apply_order()
		check(terminal.confirming and p.current.model==previous,"confirm first")
		terminal.back()
		check(not terminal.confirming and p.current.model==previous,"cancel")
		rebuilt=false
		terminal.apply_order()
		terminal.apply_order()
		check(rebuilt and p.current.model==key and p.mounted==gear and p.stock==stock,"install without loss")
		var copy:=Profile.new()
		copy.path=path
		check(copy.restore() and copy.current.model==key and copy.hulls==p.hulls and copy.controls==p.controls,"reload")
		check(copy.stats(copy.mounted)==p.stats(p.mounted) and p.missing().is_empty(),"stats")
		check(p.stats(Chassis.ZENIT.kit).hull==model.hull,"stock durability")
		p.path+="/missing"
		check(not p.transact_hull("zenit",true) and p.current.model==key,"install rollback")
		p.path=path
		validate_scene(model)
	terminal.free()
	check(p.transact_hull("zenit",true) and p.buy_car() and p.select_car(2) and p.transact_hull("br04",true),"second car")
	check(p.cars[1].model=="zenit" and p.select_car(1) and p.mounted==gear,"fleet isolation")
	await network()
	print("Hull checks ",checks," failures ",failures)
	quit(int(failures!=0))

func validate_scene(model:Dictionary) -> void:
	var p:=profile
	var driver:=preload("res://net/driver.gd").new()
	var yard:=Node3D.new()
	root.add_child(yard)
	driver.setup(yard,1,{slot=1,nick="Тест",car=Spec.snapshot(p)},false)
	check(driver.run.systems.spec==p.stats(p.mounted) and driver.drive.eye==model.eye,"driver parity")
	check(driver.body.get_child(0).shape.size==model.bounds,"collision size")
	check(driver.body.get_node("Suspension/roof").position==model.mounts[40].pos,"mounted module")
	yard.free()
	var body:=Node3D.new()
	root.add_child(body)
	model.generator.setup(art,body,true,p.resolve(p.mounted),model.mounts)
	model.generator.animate(body,0.,0.,0.)
	var shell:=body.get_node("Suspension/Shell") as Node3D
	check(body.get_meta("rollers").size()==(16 if model.id=="gk06" else 4),"wheel pivots "+model.id)
	var bounds:=AABB()
	var textures:=0
	for mesh:MeshInstance3D in shell.find_children("*","MeshInstance3D",true,false):
		bounds=bounds.merge(mesh.global_transform*mesh.get_aabb())
		for i in mesh.mesh.get_surface_count():
			var mat:=mesh.mesh.surface_get_material(i) as StandardMaterial3D
			if mat and mat.albedo_texture: textures+=1
	check(textures>0 and bounds.size.z>4. and bounds.size.z<5.6,"GLB materials and length")
	check(model.mounts[40].pos.y>=bounds.end.y-.02,"roof clearance "+model.id)
	check(absf(bounds.position.y)<.01,"ground contact")
	model.generator.animate(body,.1,10.,.25)
	check(not body.get_meta("rollers")[0].basis.is_equal_approx(Basis.IDENTITY),"running gear animation")
	print(model.id," ",bounds," textured surfaces ",textures)
	body.free()
	for code:int in Spec.Parts.GUN_CODES:
		var c:=Spec.snapshot(p)
		c.mounted.roof=code
		if code in Spec.Parts.MORTARS:
			check(not Spec.valid(c),"manual mortar only")
			c.mounted.roof_ai=-1
			c.modes=0
		check(Spec.valid(c),"weapon fit")
		var guns:=Arsenal.new()
		guns.configure(c.mounted,c.modes,model)
		check(guns.layout==model.mounts and guns.clear_path(0,Vector3.FORWARD) and not guns.clear_path(1,Vector3.RIGHT),"clearance")
		var rig:=Node3D.new()
		root.add_child(rig)
		var car:=p.current.duplicate(true)
		car.mounted.roof=code
		if code in Spec.Parts.MORTARS: car.mounted.roof_ai=-1
		Service.preview(art,rig,p,car)
		check(rig.get_node("Suspension/Shell").visible,"preview")
		Service.service_frame(rig,true)
		check(rig.get_node("Suspension/ServiceFrame").visible and not rig.get_node("Suspension/Shell").visible,"cutaway")
		rig.free()

func endpoint(label:String) -> Session:
	var branch:=Node.new()
	branch.name=label
	root.add_child(branch)
	set_multiplayer(SceneMultiplayer.new(),branch.get_path())
	var node:=Session.new()
	node.name="Session"
	branch.add_child(node)
	return node

func until(test:Callable) -> bool:
	var deadline:=Time.get_ticks_msec()+3500
	while not test.call() and Time.get_ticks_msec()<deadline: await process_frame
	return test.call()

func network() -> void:
	var host:=endpoint("Server")
	var client:=endpoint("Client")
	var guest:=Profile.new()
	guest.path="user://hulls-guest.save"
	guest.credits=400+Spec.Parts.drone_cost(1)
	var port:=31000+OS.get_process_id()%10000
	host.start("Host",Spec.snapshot(profile),port,"","Test")
	host.bind_hulls(profile)
	client.start("Guest",Spec.snapshot(guest),port,"127.0.0.1")
	var joined:=await until(func(): return client.members.size()==2)
	check(joined,"ENet join")
	if joined:
		client.bind_hulls(guest)
		var id:=client.local_id
		var fake:=Spec.snapshot(guest)
		fake.drones=6
		check(not host.hull_orders.permits(id,host.members[id].car,fake,Vector3.ZERO),"unpaid crew blocked")
		client.request_hull("drone",false)
		check(await until(func(): return client.order.is_empty()),"drone purchase reply")
		client.submit(Spec.snapshot(guest))
		check(await until(func(): return host.members[id].car.drones==2),"crew replicated")
		check(guest.credits==400 and host.hull_orders.accounts[id].drones==2,"host purchase")
		client.request_hull("ba07",false)
		check(await until(func(): return client.order.is_empty()),"host reply")
		check(guest.hulls==["zenit","ba07"] and guest.credits==80 and guest.current.model=="zenit","host price")
		client.request_hull("ba07",false)
		await until(func(): return client.order.is_empty())
		check(guest.credits==80,"no double charge")
		guest.credits=800
		client.request_hull("gk06",false)
		await until(func(): return client.order.is_empty())
		check("gk06" not in guest.hulls,"host balance ceiling")
		guest.credits=80
		client.request_hull("ba07",true)
		await until(func(): return client.order.is_empty())
		client.submit(Spec.snapshot(guest))
		check(await until(func(): return client.members[id].rev==2),"install acknowledged")
		check(host.members[id].car.model=="ba07" and host.members[id].car==client.members[id].car and guest.current.model=="ba07","replication")
		var old:Dictionary=host.members[id].car
		check(not host.hull_orders.permits(id,old,old.merged({model="gk06"},true),Vector3.ZERO),"unapproved swap")
		check(host.rejected==0 and host.hull_orders.accounts[id].balance==80,"host debit")
		await mortar_network(host,client,id,guest)
	client.close()
	host.close()
	for node in [client,host]:
		var branch:Node=node.get_parent()
		set_multiplayer(null,branch.get_path())
		branch.free()

# Reuse the two connected ENet peers without starting the playable arena.
func mortar_network(host:Session,client:Session,id:int,guest:Profile) -> void:
	var world:=Node3D.new()
	root.add_child(world)
	var car:=Spec.snapshot(guest)
	car.mounted.roof=24
	car.mounted.port=26
	for peer:Session in [host,client]:
		var link:=peer.sortie
		link.set_physics_process(false)
		link.s=peer
		link.host=peer==host
		link.uid="mortar-test"
		link.phase=link.Phase.COMBAT
		link.own=link.Driver.new()
		link.own.setup(world,id,{slot=1,nick="Guest",car=car},false)
		link.own.body.position=Vector3.ZERO
		link.crew[id]=link.own
		link.game={fx=preload("res://fx.gd").new()}
		world.add_child(link.game.fx)
		if link.host: link.own.run.guns.supply.discarded.connect(link._discard.bind(id))
	var src:=host.sortie.own.run
	var dst:=client.sortie.own.run
	var m:=src.guns.mortars[1]
	var link:=client.sortie
	check(src.guns.active_set==1 and dst.guns.active_set==1,"mixed armament")
	link.steer.rpc_id(1,link.uid,1,512|128,Vector2.ZERO,0.)
	check(await until(func(): return host.sortie.own.seq==1),"set and trigger received")
	check(src.guns.active_set==2 and dst.guns.mortars[1].cycle==0,"no speculative shot")
	src.guns.trigger=host.sortie.own.fire_edges
	src.guns.step(1./60.,src,host.sortie.own.body)
	check(m.phase==m.Phase.PREPARE and m.cycle==1 and src.systems.energy<dst.systems.energy,"host charges once")
	check(src.guns.stations[0].secondary_ammo==Spec.Parts.spec(24).secondary.magazine,"no secondary on set 2")
	link.steer.rpc_id(1,link.uid,1,0,Vector2.ZERO,0.)
	link.steer.rpc_id(1,link.uid,2,512,Vector2.ZERO,0.)
	check(await until(func(): return host.sortie.own.seq==2),"release")
	src.guns.trigger=0
	for i in 55: src.guns.step(1./60.,src,host.sortie.own.body)
	host.sortie.broadcast()
	check(await until(func(): return dst.guns.mortars[1].phase==m.Phase.EJECT),"client sees ejection")
	check(dst.guns.mortars[1].ammo==0 and dst.guns.mortars[1].fired==3,"replicated salvo")
	check(m.cycle==1 and src.guns.active_set==2,"ignore stale command")
	check(dst.guns.stations[0].missiles==4,"ATGM snapshot intact")
	for i in 95: src.guns.step(1./60.,src,host.sortie.own.body)
	host.sortie.tick+=1
	host.sortie.broadcast()
	check(await until(func(): return dst.guns.supply.last_drop==2 and dst.guns.supply.jobs.has(1)),"service event and frame")
	if dst.guns.supply.jobs.has(1):
		check(dst.guns.supply.jobs[1].team==src.guns.supply.jobs[1].team and dst.guns.supply.jobs[1].team.size()==2,"same crew")
		check(absf(dst.guns.supply.jobs[1].progress-src.guns.supply.jobs[1].progress)<.001,"phase")
		var fx=link.game.fx
		var nodes:int=fx.get_child_count()
		check(nodes==fx._batches.size()+2,"one tray and one crate")
		host.sortie.send("drop_cargo",[link.uid,id,2,1,Vector3.ZERO,Vector3.ZERO])
		for i in 90: src.guns.step(1./60.,src,host.sortie.own.body)
		host.sortie.tick+=1
		host.sortie.broadcast()
		check(await until(func(): return dst.guns.mortars[1].ammo==3),"host completion")
		check(fx.get_child_count()==nodes and dst.guns.supply.jobs.is_empty(),"duplicate drop ignored")
	for peer:Session in [host,client]: peer.sortie.phase=peer.sortie.Phase.WORKSHOP
	world.free()
