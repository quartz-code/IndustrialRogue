extends SceneTree
# Isolated components, no main scene, input polling or active game profile.
const Game=preload("res://main.gd")
const Mortar=preload("res://mortar.gd")
const Parts=Game.Parts
const Profile=Game.Profile
const Driver=preload("res://net/driver.gd")
const Spec=Driver.Spec
const Replicas=preload("res://net/replicas.gd")
var checks:=0
var failures:=0
var explosions:=0
var prefix:="user://mortars-%d"%Time.get_ticks_usec()
var crew:Dictionary
var uid:="test"
var tick:=0
var packet:=PackedFloat32Array()

func send(method:String,args:Array) -> void:
	if method=="projectiles": packet=args[2]

func _initialize() -> void:
	test.call_deferred()

func check(ok:bool,label:String) -> void:
	checks+=1
	if ok: return
	failures+=1
	push_error(label)

func test() -> void:
	if not OS.get_environment("XDG_DATA_HOME").begins_with(ProjectSettings.globalize_path("res://.local-test/")):
		quit(2)
		return
	var prefs:=Game.Preferences.new()
	prefs.path=prefix+".cfg"
	var cfg:=ConfigFile.new()
	cfg.set_value("controls","primary",KEY_M)
	cfg.set_value("controls","mortar_aim",KEY_K)
	cfg.save(prefs.path)
	prefs.restore()
	check(prefs.bindings.primary==KEY_M and prefs.bindings.size()==6,"drop old actions, preserve user controls")
	check(not prefs.rebind("primary",KEY_R).is_empty(),"no overlap")
	check(prefs.rebind("secondary",KEY_H).is_empty() and prefs.save(),"save controls")
	var copy:=Game.Preferences.new()
	copy.path=prefs.path
	copy.restore()
	check(copy.bindings==prefs.bindings,"control persistence")
	for code:int in Parts.MORTARS:
		var p:=Profile.new()
		p.path=prefix+"-%d.save"%code
		var spec:=Parts.spec(code)
		var id:int=spec.buy
		check(spec.maker==("Miller Weaponary Technology" if code==25 else "ВЕКТОР"),"manufacturer")
		check(not p.buy(id),"insufficient")
		p.credits=700
		check(Parts.SHOP[Parts.shop_page(id)].has(id) and p.buy(id) and p.credits==700-Parts.PRICE[id],"shop")
		var rack:=Node3D.new()
		root.add_child(rack)
		var objects:={}
		Game.Service.storage(Game.Art.new(),rack,p,-1,objects)
		check(objects[Parts.storage(code)].get_meta("serial")==code and Parts.shelf_code(Parts.storage(code))==code,"shelf")
		rack.free()
		check(p.commit_mount(40,18,true),"clear roof")
		p.held=code
		pick_mount(p,code)
		check(p.can_fit(41,code) and p.commit_mount(42,code,false) and p.restore(),"secondary mount")
		check(p.at(42)==code and p.commit_mount(42,code,true) and p.commit_mount(40,code,false),"transfer to roof")
		check(p.restore() and p.at(40)==code and Spec.valid(Spec.snapshot(p)),"restore equipment")
		check(p.buy_car() and p.commit_mount(40,code,true) and p.select_car(2),"transfer")
		check(p.commit_mount(40,p.at(40),true),"free other roof")
		p.held=code
		check(p.commit_mount(40,code,false) and p.owner_of(code)==2,"unique ownership")
		for model:Dictionary in Profile.Chassis.TYPES.values():
			var car:=Spec.snapshot(p)
			car.model=model.id
			car.mounted.starboard=26 if code==25 else 25
			var scene:=Node3D.new()
			root.add_child(scene)
			var d:=Driver.new()
			d.setup(scene,1,{slot=0,nick="Тест",car=car},false)
			var mount:=d.body.get_node("Suspension/roof") as MeshInstance3D
			check(Spec.valid(car) and mount.position==model.mounts[40].pos and mount.has_node("Traverse/Cradle/Tube"),model.id)
			var paint:=mount.mesh.surface_get_material(0) as StandardMaterial3D
			check(paint.albedo_texture!=null and paint.uv1_triplanar,"textured finish")
			var flank:=d.body.get_node("Suspension/starboard") as MeshInstance3D
			check(flank.has_node("Support") and flank.position==Parts.mount_point(model.mounts[42],car.mounted.starboard),"support")
			var bounds:=volume(mount)
			var side:=volume(flank)
			check(bounds.position.y>=mount.position.y-.001 and bounds.size.y>1.72 and bounds.size.y<2.1,"scale / deck "+str(bounds))
			check(not bounds.intersects(side) and side.position.x>model.bounds.x*.5,"separate stations")
			d.run.guns.trigger=2
			d.run.guns.step(.016,d.run,d.body)
			check(d.run.guns.mortars[2].cycle==1 and d.run.guns.mortars[0].cycle==0,"secondary only")
			d.run.guns.trigger=1
			d.run.guns.step(.016,d.run,d.body)
			check(d.run.guns.mortars[0].cycle==1,"independent primary")

			scene.free()
		await cycle_test(p,code)
	print("MORTARS checks=",checks," failed=",failures)
	quit(int(failures>0))

func pick_mount(p:Profile,code:int) -> void:
	var world:=Node3D.new()
	root.add_child(world)
	var actor:=CharacterBody3D.new()
	var car:=StaticBody3D.new()
	var camera:=Camera3D.new()
	for node in [actor,car,camera]: world.add_child(node)
	var game:={profile=p,world=world,actor=actor,car=car,camera=camera,held=code}
	var assembly:=preload("res://assembly.gd").new()
	camera.position=Vector3(2.42,3.13,-.08)
	camera.look_at(p.mounts[40].pos)
	check(assembly.aim(game)==40,"roof reachable from raised service view")
	for index in [41,42]:
		var site:Dictionary=p.mounts[index]
		camera.position=Vector3(signf(site.pos.x)*3.76,1.64,-.42)
		camera.look_at(Parts.mount_point(site,code)+Vector3.UP*.43)
		check(assembly.aim(game)==index,"side socket reachable "+str(index))
	world.free()

func volume(mount:MeshInstance3D) -> AABB:
	var box:=mount.transform*mount.get_aabb()
	for part:MeshInstance3D in mount.find_children("*","MeshInstance3D",true,false):
		if part.name=="Support": continue
		var pose:=mount.get_parent_node_3d().global_transform.affine_inverse()*part.global_transform
		box=box.merge(pose*part.get_aabb())
	return box

func controls(d:Driver) -> void:
	var game:=Game.new()
	root.add_child(game.sound)
	for cue in ["dragonfire","vasilek","hydraulic","cassette"]:
		check(game.sound.clips[cue].get_length()>.3,"sound "+cue)
	game.mode=Game.Mode.FIGHT
	game.run=d.run
	game.actor=d.body
	var guns:=d.run.guns
	var key:=InputEventKey.new()
	key.pressed=true
	check(guns.active_set==2,"only mortars start active")
	key.physical_keycode=KEY_1
	game._unhandled_input(key)
	check(guns.active_set==1,"set 1")
	key.physical_keycode=KEY_3
	game._unhandled_input(key)
	check(guns.active_set==1 and guns.selected==0,"3 free")
	var click:=InputEventMouseButton.new()
	click.pressed=true
	click.button_index=MOUSE_BUTTON_LEFT
	game._unhandled_input(click)
	guns.trigger=game.buttons()
	guns.step(.016,d.run,d.body)
	check(guns.mortars[0].cycle==0,"no mortar on 1")
	key.physical_keycode=KEY_2
	game._unhandled_input(key)
	check(guns.active_set==2,"set 2")
	game._unhandled_input(click)
	check(game.buttons()==1,"primary")
	click.button_index=MOUSE_BUTTON_RIGHT
	game._unhandled_input(click)
	check(game.buttons()==2,"secondary")
	var cam:=Camera3D.new()
	d.body.add_child(cam)
	var dash:=Node3D.new()
	dash.name="InstrumentBinnacle"
	cam.add_child(dash)
	game.view.outside=true
	game.view.update(.016,d.body,cam,guns)
	check(not dash.visible and cam.global_basis.z.is_equal_approx(Vector3.BACK) and cam.position.y>4.1,"standard camera clears roof")
	guns.boom=0.
	cam.free()
	game.sun.free()
	game.sound.free()
	game.hud.workshop.free()
	game.hud.free()
	game.free()

func cycle_test(p:Profile,code:int) -> void:
	var world:=Node3D.new()
	root.add_child(world)
	var host:=Driver.new()
	var guest:=Driver.new()
	for d in [host,guest]:
		d.setup(world,1,{slot=0,nick="Тест",car=Spec.snapshot(p)},false)
		d.body.position=Vector3.ZERO
	controls(host)
	var r:=host.run
	var guns:=r.guns
	var m:=guns.mortars[0]
	var proxy:=guest.run.guns.mortars[0]
	var spec:=m.spec
	var goal:=Vector3(0,0,-20)
	var head:=host.body.get_node("Suspension/roof/Traverse") as Node3D
	var replicas:=Replicas.new(guest.run)
	crew={1:host}
	explosions=0
	guns.explosion.connect(func(_point): explosions+=1)
	check(m.target(Vector3(0,0,-100),host.body,true).z==-spec.reach,"horizon clamped")
	var eye:=guns.driver_eye
	guns.look.y=-atan2(eye.y-.88,20.+eye.z)
	r.spawn(host.body)
	r.spawn(host.body)
	var stationary:=r.bots[0]
	var escaping:=r.bots[1]
	for bot in r.bots:
		bot.hp=2000
		bot.position=goal
	# A low obstruction in the line of sight must not block a high arc.
	r.art.solid(world,Vector3(0,.35,-10),Vector3(7,.7,1),Color.WHITE)
	await physics_frame
	var dt:=1./60.
	for n in 2:
		guns.trigger=1
		guns.step(dt,r,host.body)
		check(m.destination.distance_to(goal)<.05,"standard crosshair "+str(m.destination))
		guns.trigger=0
		var old:=host.pack()
		check(old.size()==Driver.STRIDE and m.phase==m.Phase.PREPARE,"prepare")
		var moved:=false
		var peak:=0.
		var ejected:=false
		var loaded:=false
		var flight:=false
		for i in 470:
			guns.step(dt,r,host.body)
			guns.pose(host.body,dt)
			if not guns.rockets.is_empty():
				var shell:=guns.rockets[0]
				peak=maxf(peak,shell.pos.y)
				if not moved:
					escaping.position=Vector3(17,0,-10)
					moved=true
				if not flight:
					flight=true
					guns.select_set(1)
					replicas.send_rounds(self)
					replicas.receive_rounds(n+1,packet,{1:guest})
					replicas.receive_rounds(n+1,packet,{1:guest})
					check(guest.run.guns.rockets.size()==1 and guest.run.guns.rockets[0].kind==Mortar.SHELL,"replicate once")
					check(guest.run.guns.rockets[0].pos.is_equal_approx(shell.pos),"replica flight")
			if i%3==0:
				var frame:=host.pack()
				guest.unpack(frame,0,false,0.)
				guest.unpack(frame,0,false,0.)
				guest.run.guns.pose(guest.body,.05)
			if m.phase==m.Phase.EJECT and m.progress()>.48 and not ejected:
				ejected=true
				check(m.take_reload_sound() and not m.take_reload_sound(),"single cassette cue")
				var tray:=head.get_node("Cassette") as Node3D
				check(tray.visible and tray.get_node("Label3D").visible and not tray.get_node("Cell0").visible and not tray.get_node("Cell1").visible and not tray.get_node("Cell2").visible and tray.position.x>1.,"empty tray visible")
				var before:=tray.transform
				guns.pose(host.body,dt)
				check(tray.transform.is_equal_approx(before),"idempotent pose")
			if m.phase==m.Phase.RELOAD and m.progress()>.42 and not loaded:
				loaded=true
				check(m.ammo==0 and m.cycle==n+1,"reload lock")
				guns.select_set(2)
				guns.trigger=1
				guns.step(dt,r,host.body)
				check(m.phase==m.Phase.RELOAD and m.cycle==n+1 and m.remaining==0,"cannot fire during reload")
				guns.select_set(1)
				check(m.take_reload_sound()==m.heavy and not m.take_reload_sound(),"no repeated cue")
				guns.trigger=1
				if code==25: check(head.get_node("Lift").position.y>.65 and head.get_node("Port").position.x<-.51,"external lift")
				guest.unpack(old,0,false,0.)
				check(proxy.phase==m.Phase.RELOAD,"reject stale animation")
			if m.phase==m.Phase.READY: break
		check(guns.active_set==1 and m.phase==m.Phase.READY and m.ammo==spec.magazine and loaded,"reload persists across sets")
		guns.select_set(2)
		if code==26:
			var fresh:=head.get_node("Cassette") as Node3D
			check(fresh.visible and fresh.get_node("Cell0").visible and fresh.transform.is_equal_approx(Transform3D(Basis.IDENTITY,Mortar.TRAY)),"fresh cassette seated")
		check(ejected==(code==26) and peak>spec.arc,"different reload / high arc")
		check(explosions==(n+1)*spec.volley and guns.shots==explosions,"exact salvo")
		check(escaping.hp==2000 and stationary.hp==2000-explosions*spec.damage,"fixed point, single damage")
		check(guest.run.guns.damage==0,"host damage only")
		guest.unpack(host.pack(),0,false,0.)
		check(proxy.ammo==m.ammo and proxy.phase==m.Phase.READY,"ready replicated")
	guns.trigger=1
	guns.step(dt,r,host.body)
	guns.trigger=0
	m.interrupt()
	guns.step(dt,r,host.body)
	check(m.phase==m.Phase.READY and m.remaining==0 and m.ammo==spec.magazine,"no deferred shot on revival")
	# A suspended blocker misses the camera ray, but intersects the rising arc.
	var shield:=r.art.solid(world,Vector3(0,spec.arc+1.,-10),Vector3(6,5,1),Color.WHITE)
	await physics_frame
	var before:=stationary.hp
	guns.trigger=1
	guns.step(dt,r,host.body)
	guns.trigger=0
	for i in 200: guns.step(dt,r,host.body)
	check(stationary.hp==before and explosions==spec.volley*3,"arc blocked above the sightline")
	shield.free()
	crew.clear()
	world.free()
