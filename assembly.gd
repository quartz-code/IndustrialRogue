extends RefCounted

const Parts = preload("res://parts.gd")
const Service = preload("res://models/service.gd")
var carried: MeshInstance3D
var animation: Tween
var swing := Vector2.ZERO
var carry_basis:=Basis.IDENTITY
var weight:=0.
var depth:=.66
var center:=Vector2(1.04,-.635)
var stride:=Vector2.ZERO
var phase := 0.
var pending := {}
var moving: Node3D
var start:Transform3D
var finish:Transform3D
var clearance:=Vector3.ZERO

func busy() -> bool:
	return not pending.is_empty()

func rest(camera:Camera3D) -> Vector3:
	var h := tan(deg_to_rad(camera.fov*.5))*depth
	return Vector3(h*center.x,h*center.y,-depth)

func follow(delta:float,camera:Camera3D,velocity:Vector3) -> void:
	if busy() or not is_instance_valid(carried):
		return
	phase += delta*velocity.length()*2.2
	var local:=camera.global_basis.inverse()*velocity
	swing=swing.limit_length(.064).lerp(Vector2.ZERO,1-exp(-delta*(11.-4.*weight)))
	var response:=1.-exp(-delta*(15.-6.*weight))
	stride=stride.lerp(Vector2(-local.x*.004,sin(phase)*.009-local.length()*.002),response)
	var off:=Vector3(swing.x+stride.x,stride.y-swing.y,-local.z*.004)
	carried.position=carried.position.lerp(rest(camera)+off,response)
	carried.basis=Basis(Vector3.FORWARD,(stride.x+swing.x)*1.24)*carry_basis

func begin(game,index:int,id:int,taking:bool) -> void:
	if busy():
		return
	pending={index=index,id=id,taking=taking}
	var kind:String=Parts.spec(game.profile.catalog(id)).kind
	weight=1. if kind in ["motor","wheel","gun"] else (.6 if kind=="armor" else .18)
	var mount:bool = game.profile.mounts.has(index)
	clearance=Vector3.ZERO
	if mount:
		var site:Dictionary=game.profile.mounts[index]
		# Clear the socket along its axis before turning the part toward the player.
		if kind=="wheel" or (kind=="gun" and site.side=="flank"):
			clearance=Vector3.RIGHT*signf(site.pos.x)*.24
		elif kind=="armor":
			clearance=Vector3.BACK*.22
		else:
			clearance=Vector3.UP*(.14 if kind=="control" else .23)
		if taking: clearance=game.camera.global_basis.inverse()*clearance
	if taking:
		moving=game.objects[index]
		if moving.has_node("Support") and game.profile.catalog(id) in Parts.MORTARS: moving.get_node("Support").hide()
		if mount and kind=="gun" and game.profile.controls.has(id):
			game.objects[index+3].reparent(moving)
		if moving.get_parent()!=game.camera:
			moving.reparent(game.camera)
		moving.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var extent:Vector3=moving.get_aabb().size
		var code:int=game.profile.catalog(id)
		if code in Parts.MODULES or code in Parts.MORTARS: extent=preload("res://models/turret.gd").bounds(code).size
		var angle:=Vector3(.32,-.32,-.08)
		var span:=.73
		center=Vector2(1.03,-.62)
		depth=.64
		match kind:
			"gun":
				angle=Vector3(.12,.83,-.06)
				depth=.86
				span=.93
				center=Vector2(.84,-.76)
			"motor":
				angle=Vector3(-.57,2.77,.035)
				depth=.78
				span=1.02
				center=Vector2(.91,-.51)
			"wheel":
				angle=Vector3(.13,-1.03,-.11)
				span=.94
				depth=.74
			"armor":
				span=.99
			"cell","cooler":
				angle=Vector3(-.68,2.77,.04)
				span=.69
		var k:float=span*tan(deg_to_rad(game.camera.fov*.5))*depth/extent[extent.max_axis_index()]
		carry_basis=Basis.from_euler(angle).scaled(Vector3.ONE*k)
		finish=Transform3D(carry_basis,rest(game.camera))
		game.sound.at("seat" if kind=="wheel" else "pickup",moving.global_position)
	else:
		moving=carried
		if mount:
			var preview:Node3D=game.objects[index]
			finish=preview.global_transform
			preview.hide()
			moving.reparent(game.rack)
		else:
			finish=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*.005),rest(game.camera)+Vector3.DOWN*.24)
	start=moving.transform
	animation=game.rack.create_tween()
	animation.tween_method(_move,0.,1.,(.235 if taking else .31)+weight*.19)
	animation.tween_callback(confirm.bind(game))

func _move(t:float) -> void:
	var from_socket:bool=pending.taking and clearance!=Vector3.ZERO
	var into_socket:bool=not pending.taking and clearance!=Vector3.ZERO
	var progress:=inverse_lerp(.24 if from_socket else 0.,.73 if into_socket else 1.,t)
	var eased:=smoothstep(0.,1.,progress)
	var pose:=start.interpolate_with(finish,eased)
	pose.origin.y+=sin(clampf(progress,0.,1.)*PI)*(.064+weight*.052)
	if from_socket:
		pose.origin+=clearance*smoothstep(0.,.24,t)*(1.-eased)
	elif into_socket:
		pose.origin+=clearance*eased*(1.-smoothstep(.73,1.,t))
	moving.transform=pose

func cancel(game) -> void:
	if not busy():
		return
	animation.kill()
	if pending.taking:
		moving.queue_free()
	else:
		if moving.get_parent()!=game.camera:
			moving.reparent(game.camera)
		moving.transform=Transform3D(carry_basis,rest(game.camera))
	pending.clear()
	game.refresh()

func confirm(game) -> void:
	var index:int=pending.index
	var serial:int=pending.id
	var taking:bool=pending.taking
	var mount:bool = game.profile.mounts.has(index)
	var profile:RefCounted=game.profile
	if mount:
		if not profile.commit_mount(index,serial,taking):
			cancel(game)
			game.hud.note("Запись недоступна. Сборка не изменена.")
			return
		game.lift.sync(profile,game.sound)
		game.sound.at({"gun":"mount","control":"chip","wheel":"seat"}.get(Parts.spec(profile.catalog(serial)).kind,"latch"),game.car.to_global(game.profile.mounts[index].pos))
		if not taking:
			game.hud.workshop.flash()
	elif not taking:
		if profile.catalog(serial)>=18:
			# Put returned equipment last so every copy, including a linked one, is reachable.
			var code:int=profile.catalog(serial)
			profile.stock.erase(serial)
			profile.stock[serial]=code
		game.sound.at("pickup",Parts.shelf(profile.catalog(serial)))
		game.hud.workshop.flash()
	if taking:
		carried=moving
		game.held=serial
	else:
		moving.queue_free()
		carried=null
		game.held=-1
	pending.clear()
	swing=Vector2.ZERO
	game.refresh()

# The walk collider encloses the bay. Test its front sill and side panels
# separately in chassis space when looking under the raised hood.
const BAY_EDGES := [
	AABB(Vector3(-.75,0,-1.94),Vector3(1.5,1.284,.046)),
	AABB(Vector3(-.77,0,-1.93),Vector3(.055,1.381,.52)),
	AABB(Vector3(.715,0,-1.93),Vector3(.055,1.381,.52))]

func obscured(eye:Vector3,hit:Vector3) -> bool:
	for edge:AABB in BAY_EDGES:
		if edge.intersects_segment(eye,hit)!=null: return true
	return false

# Actual contact volumes, nearest first. Exclude the car's walk blocker only
# when picking a surface accessible from the player's side of the chassis.
func aim(game) -> int:
	var eye:Vector3=game.camera.global_position
	var ray:Vector3=-game.camera.global_basis.z
	var best:=2.62
	var result:=-1
	var candidates := {}
	for id in Parts.INSTANCES.size():
		var p := Parts.shelf(id)
		var size := Vector3(.74,.52,.56)
		if id>=18:
			p.y+=.135
			size=Vector3(.94,.84 if id in Parts.MORTARS else .48,.8)
		elif id<3:
			p.y+=.25
			size=Vector3(.84,.9,1.08)
		elif Parts.spec(id).kind=="wheel":
			size=Vector3(.67,1.17,1.17)
		candidates[Parts.storage(id)]=AABB(p-size*.5,size)
	var service:=preload("res://models/service.gd")
	candidates[service.HULL_TERMINAL]=AABB(service.TERMINAL_POS-Vector3(.56,.5,.68),Vector3(1.12,1.,1.36))
	candidates[6]=AABB(Vector3(3.77,.94,.27),Vector3(1.46,1,1.46))
	if game.profile.mounts[40].has("service_frame") and eye.z < -1.96 and absf(eye.x)<1.86:
		var front:float=-game.profile.chassis.bounds.z*.5
		candidates[7]=AABB(Vector3(-.84,.53,front),Vector3(1.68,.46,.25)) if game.profile.hood_open else AABB(Vector3(-.9,.65,front),Vector3(1.8,.85,.82))
	elif eye.z < -1.96 and absf(eye.x)<1.86:
		candidates[7]=AABB(Vector3(-.77,1.42,-1.47),Vector3(1.54,.6,.16)) if game.profile.hood_open else AABB(Vector3(-.77,1.32,-2.03),Vector3(1.54,.2,.65))
	for idx:int in game.profile.mounts:
		var site:Dictionary=game.profile.mounts[idx]
		if service.enclosed(game.profile.mounts,site,game.profile.hood_open): continue
		var p:Vector3=site.pos
		var size:Vector3
		match site.side:
			"roof","flank":
				if site.side=="flank" and eye.x*signf(p.x)<1.4: continue
				if site.kind=="control":
					if not game.profile.compatible(idx,game.held) and game.profile.at(idx)<0: continue
					p=game.profile.mounts[idx-3].pos+Parts.adapter(game.profile.catalog(game.profile.at(idx-3)))
					size=Vector3(.5,.2,.39)
				else:
					if game.held>=0 and game.profile.catalog(game.held)==22 and game.profile.compatible(idx+3,game.held): continue
					if game.held<0 and game.profile.at(idx)<0: continue
					var code:=int(game.profile.catalog(game.profile.at(idx) if game.profile.at(idx)>=0 else game.held))
					if site.side=="flank":
						# From the raised inspection position, keep the roof accessible
						# even when an outboard module fills the near field of view.
						if code in Parts.MORTARS and eye.y>game.car.position.y+2.7: continue
						if code not in Parts.MORTARS and eye.y<p.y+.45 and ray.y>.18: continue
					p.y+=.14
					size=Vector3(.85 if site.side=="roof" else .49,.4,.7)
					if site.side=="roof" and game.profile.catalog(game.profile.at(idx)) in Parts.MODULES:
						p.y+=.05
						size=Vector3(1.05,.51,.89)
					elif code in Parts.MORTARS:
						p=Parts.mount_point(site,code)+Vector3.UP*.81
						size=Vector3(1.66,1.71,1.55)
			"wheel":
				if eye.x*signf(p.x)<1.39: continue
				size=Vector3(.63,1.1,1.1)
			"back":
				if eye.z<1.78: continue
				size=Vector3(1.24,.45,.18) if site.kind=="armor" else Vector3(.86,.78,.85)
				if site.kind!="armor": p.y+=.16
			"bay":
				if not game.profile.hood_open or eye.z>=-1.96 or absf(eye.x)>1.86: continue
				size=Vector3(.63 if idx==8 else .392,.29,.42)
			_: continue
		if site.kind=="aux" and game.profile.at(idx)<0 and game.held<0: continue
		candidates[idx]=AABB(p-size*.5,size)
	if game.held<0 and eye.z > -1.72:
		candidates[5]=AABB(Vector3(-.96,1.035,-1.32),Vector3(1.92,1.17,1.76))
	for idx:int in candidates:
		var volume:AABB=candidates[idx]
		if idx==5 and (ray.y>.19 or eye.y>game.car.position.y+2.55): continue
		if idx in [5,7] or game.profile.mounts.has(idx):
			volume.position+=game.car.position
		var hit:Variant=volume.intersects_ray(eye,ray)
		if hit==null: continue
		var dist:=eye.distance_to(hit)
		if dist>=best: continue
		if game.profile.mounts.has(idx) and game.profile.mounts[idx].side=="bay":
			if not game.profile.mounts[40].has("service_frame") and obscured(eye-game.car.position,hit-game.car.position): continue
		var query:=PhysicsRayQueryParameters3D.create(eye,hit-ray*.025)
		var excluded:Array[RID]=[game.actor.get_rid()]
		if idx in [5,7] or game.profile.mounts.has(idx):
			excluded.append(game.car.get_rid())
		query.exclude=excluded
		if game.world.get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			result=idx
			best=dist
	return result
