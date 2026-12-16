extends RefCounted

const Parts = preload("res://parts.gd")
const Service = preload("res://models/service.gd")
var carried: MeshInstance3D
var animation: Tween
var swing := Vector2.ZERO
var phase := 0.
var pending := {}
var moving: Node3D
var start:Transform3D
var finish:Transform3D

func busy() -> bool:
	return not pending.is_empty()

func rest(camera:Camera3D) -> Vector3:
	var h := tan(deg_to_rad(camera.fov*.5))*.66
	return Vector3(h*1.04,-h*.635,-.66)

func follow(delta:float,camera:Camera3D,velocity:Vector3) -> void:
	if busy() or not is_instance_valid(carried):
		return
	phase += delta*velocity.length()*2.2
	swing = swing.limit_length(.048).lerp(Vector2.ZERO,1-exp(-delta*9))
	var off := Vector3(swing.x,swing.y+sin(phase)*.011,0)
	carried.position=carried.position.lerp(rest(camera)+off,1-exp(-delta*14))

func begin(game,index:int,id:int,taking:bool) -> void:
	if busy():
		return
	pending={index=index,id=id,taking=taking}
	var mount := Parts.MOUNTS.has(index)
	if taking:
		moving=game.objects[index]
		if moving.get_parent()!=game.camera:
			moving.reparent(game.camera)
		moving.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var extent:Vector3=moving.get_aabb().size
		var angle := Vector3(.35,-.3,-.08)
		if id>=9: angle.y=-1.
		elif id in [3,4,5,6,7]: angle=Vector3(-.63,2.85,.1)
		var k:float=.248/extent[extent.max_axis_index()]
		finish=Transform3D(Basis.from_euler(angle).scaled(Vector3.ONE*k),rest(game.camera))
		game.sound.at("seat" if id>=9 else "pickup",moving.global_position)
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
	animation.tween_method(_move,0.,1.,.34 if taking else .42)
	animation.tween_callback(confirm.bind(game))

func _move(t:float) -> void:
	var eased := smoothstep(0.,1.,t)
	var pose := start.interpolate_with(finish,eased)
	pose.origin.y+=sin(t*PI)*.09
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
		moving.transform=start
	pending.clear()
	game.refresh()

func confirm(game) -> void:
	var index:int=pending.index
	var serial:int=pending.id
	var taking:bool=pending.taking
	var mount := Parts.MOUNTS.has(index)
	var profile:RefCounted=game.profile
	if mount:
		if not profile.commit_mount(index,serial,taking):
			cancel(game)
			game.hud.note("Запись недоступна. Сборка не изменена.")
			return
		game.sound.at("seat" if serial>=9 else "lock",Parts.MOUNTS[index].pos)
		game.hud.note(("Снято   /   " if taking else "Закреплено   /   ")+Parts.title(serial))
		if not taking:
			var ok:Label3D=game.art.sign3(game.world,Parts.MOUNTS[index].pos+Vector3.UP*.26,"✓  ГОТОВО",Service.GREEN,.002)
			ok.billboard=BaseMaterial3D.BILLBOARD_ENABLED
			var flash := ok.create_tween()
			flash.tween_property(ok,"position:y",ok.position.y+.16,.5)
			flash.tween_callback(ok.queue_free)
	elif not taking:
		game.sound.at("pickup",Parts.shelf(serial))
		game.hud.note("На стеллаже   /   "+Parts.title(serial))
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
		if id<3:
			p.y+=.25
			size=Vector3(.84,.9,1.08)
		elif id>=9:
			size=Vector3(.67,1.17,1.17)
		candidates[Parts.storage(id)]=AABB(p-size*.5,size)
	candidates[6]=AABB(Vector3(3.77,.94,.27),Vector3(1.46,1,1.46))
	if eye.z < -1.96 and absf(eye.x)<1.86:
		candidates[7]=AABB(Vector3(-.77,1.42,-1.47),Vector3(1.54,.6,.16)) if game.profile.hood_open else AABB(Vector3(-.77,1.32,-2.03),Vector3(1.54,.2,.65))
	for idx:int in Parts.MOUNTS:
		var site:Dictionary=Parts.MOUNTS[idx]
		var p:Vector3=site.pos
		var size:Vector3
		match site.side:
			"wheel":
				if eye.x*signf(p.x)<1.39: continue
				size=Vector3(.63,1.1,1.1)
			"back":
				if eye.z<1.78: continue
				size=Vector3(1.24,.45,.18) if idx==11 else Vector3(.86,.78,.85)
				if idx!=11: p.y+=.16
			"bay":
				if not game.profile.hood_open or eye.z>=-1.96 or absf(eye.x)>1.86: continue
				size=Vector3(.63 if idx==8 else .392,.29,.42)
			_: continue
		if idx in [3,4] and game.profile.at(idx)<0 and game.held<0: continue
		candidates[idx]=AABB(p-size*.5,size)
	if game.held<0 and eye.z > -1.72:
		candidates[5]=AABB(Vector3(-.96,1.035,-1.32),Vector3(1.92,1.17,1.76))
	for idx:int in candidates:
		var hit:Variant=candidates[idx].intersects_ray(eye,ray)
		if hit==null: continue
		var dist:=eye.distance_to(hit)
		if dist>=best: continue
		var query:=PhysicsRayQueryParameters3D.create(eye,hit-ray*.025)
		var excluded:Array[RID]=[game.actor.get_rid()]
		if idx in [5,7] or Parts.MOUNTS.has(idx):
			excluded.append(game.car.get_rid())
		query.exclude=excluded
		if game.world.get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			result=idx
			best=dist
	return result
