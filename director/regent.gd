extends "res://director/yard_thistle.gd"
## Twin converging shots followed by a plough charge. Only the proving
## ground instantiates this boss. Shared steering handles cover and contact.
const Rig = preload("res://models/regent.gd")
const Modules = preload("res://director/modules.gd")
var modules := Modules.new()
var fuse := preload("res://director/fuse.gd").new()
const Special = preload("res://director/regent_special.gd")
var special := Special.new()
const RANGE := 38.
const HALF_WIDTH := 1.48
const SHAPES := [
	AABB(Vector3(-2.2,0,-3.58),Vector3(4.4,2.24,8.09)),
	AABB(Vector3(-1.36,2.24,-1.58),Vector3(2.72,1.8,2.3)),
	AABB(Vector3(-.96,4.04,-.94),Vector3(1.92,1.47,1.06))]
var rig := Rig.new()
var sights: Array[MeshInstance3D] = []
var plough_next := false
const DRILLS := ["Огненный коридор","Королевский марш","Минный заградитель","Оборонительная позиция"]
const MODES := [Special.Move.CORRIDOR,Special.Move.MARCH,Special.Move.BASIC,Special.Move.FORT]
var requested := -1
var clock := 0.
var lengths := [0.,0.]
var aim_range := 0.
var copy := false
var arriving := false

func deploy(art: Art, level: int, players: int) -> void:
	_build_covers()
	arriving = copy
	edge_limit = 55.
	heavy = true
	footprint = 3.5
	clearance = 4.65
	crew = players
	rank = clampi(level,1,2)
	hull = (200 if copy else 460) + 60*(rank-1)
	hp = hull
	cannon = {range=RANGE,wind=1.48,duration=.24,speed=0.,rest=.98,retreat=0.,damage=18+4*rank}
	ram = {range=24.,wind=1.23,duration=1.,speed=25.,rest=1.85,retreat=10.,damage=24+5*rank}
	tractor = rig
	add_child(rig)
	rig.build(art)
	add_child(special)
	special.build(art)
	special.mount(rig)
	for i in 2:
		var gun := rig.guns[i] as MeshInstance3D
		modules.add("ОРУДИЕ  /  "+("Л" if i==0 else "П"),gun,gun.get_aabb(),40)
	for i in 2:
		modules.add("БРОНЯ  /  "+("Л" if i==0 else "П"),special.plates[i],Special.PLATE,32)
	modules.broken.connect(_lost_part)
	fuse.mount(art,self,Vector3(0,3.75,1.17),.47,false)
	for part: MeshInstance3D in rig.find_children("*","MeshInstance3D",true,false):
		if part==rig.mask or part.name=="Carrier": plating.append(part)
	for i in 2:
		var lane := art.box(self,Vector3.ZERO,Vector3.ONE,Color.WHITE)
		lane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lane.hide()
		lanes.append(lane)
		# The driver's own vehicle can obscure the ground markers.
		var guide := art.box(self,Vector3.ZERO,Vector3.ONE,Color.WHITE)
		guide.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		guide.material_override = _glow(Color("ff401abd"))
		guide.hide()
		sights.append(guide)
	_animate(0.,0.)

func intersection(a: Vector3, b: Vector3) -> Vector3:
	var start := to_local(a)
	var end := to_local(b)
	var closest := Vector3.INF
	for shape: AABB in SHAPES:
		var point: Variant = shape.intersects_segment(start,end)
		if point!=null and start.distance_squared_to(point)<start.distance_squared_to(closest):
			closest = point
	for engine in special.exposed:
		if not engine.visible: continue
		var p: Variant = Special.CORE.intersects_segment(engine.to_local(a),engine.to_local(b))
		if p==null: continue
		var local := to_local(engine.to_global(p))
		if start.distance_squared_to(local)<start.distance_squared_to(closest): closest = local
	return fuse.intersection(a,b,modules.intersection(a,b,closest if closest==Vector3.INF else to_global(closest)))

func _lost_part(index: int) -> void:
	rig.spring.y += 2.3 if index%2 else -2.3
	if index>=2:
		special.breach(index-2)
		return
	lanes[index].hide()
	sights[index].hide()
	special.beams[2*index].hide()
	special.beams[2*index+1].hide()
	cannon.damage = (9+2*rank)*modules.gun_count()
	if modules.gun_count()==0 and shooting:
		if phase==Phase.WINDUP or (phase==Phase.STRIKE and special.move!=Special.Move.FORT):
			recover()

func contact_radius(origin: Vector3) -> float:
	var axis := basis.z.dot((origin-position).normalized())
	return sqrt(lerpf(2.2*2.2,4.5*4.5,axis*axis))

func enraged() -> bool:
	return hp*2 <= hull

func advance(dt: float, target: Vector3, velocity: Vector3, pressure: float,
		car: Node3D = null, bodies: Array = []) -> bool:
	modules.tick(dt)
	fuse.advance(clock,not copy and hp*10<=hull)
	var before := position
	var yaw := rotation.y
	var cruise: float = ram.speed
	var accelerating := not shooting and phase==Phase.STRIKE and remaining>0. and dt>0.
	if accelerating:
		# Integrate the eased drive curve over this step so distance, duration
		# and the collision sweeps remain the same even on the final tick.
		var a: float = 1.-remaining/ram.duration
		var b: float = 1.-maxf(0.,remaining-dt)/ram.duration
		var blend := .68 if special.move==Special.Move.MARCH else .52
		ram.speed = cruise*lerpf(1.,(smoothstep(0.,1.,b)-smoothstep(0.,1.,a))/(b-a),blend)
	var contact := super.advance(dt,target,velocity,pressure,car,bodies)
	if accelerating: ram.speed = cruise
	if dt>0.:
		rig.suspension(dt,(position-before).dot(basis.z)/dt,angle_difference(yaw,rotation.y)/dt)
	special.step(dt,self,rig,target,phase==Phase.WINDUP,phase==Phase.STRIKE,remaining,tuning())
	return contact

func recover() -> void:
	if not shooting and phase==Phase.STRIKE and stun<=0. and special.move==Special.Move.BASIC:
		special.lay_mines(self)
	special.reset_attack()
	for gun in rig.guns: gun.rotation.x = 0.
	super.recover()

func deflect(point: Vector3, amount: int) -> int:
	# Bypass the deployed plates from the flank or by hitting the exposed crown.
	var local := to_local(point)
	if special.open_core(point): return roundi(amount*1.65)
	var panel := 1 if local.x>0. else 0
	if special.shield>.75 and special.intact[panel] and local.z>2.8 and local.y<=3.15:
		return maxi(1,roundi(amount*.35))
	return amount

func drill(index: int) -> String:
	if index>=DRILLS.size(): return "Регент  /  Выбор приёма F1–F4"
	if modules.gun_count()==0 and index in [0,3]: return "Орудия уничтожены  /  Доступны F2 и F3"
	requested = index
	return "Следующий приём  /  "+DRILLS[index]

func _choose_attack(distance: float) -> void:
	aim_range = distance
	cannon.wind = 1.03 if enraged() else 1.48
	cannon.rest = .64 if enraged() else .98
	ram.wind = .91 if enraged() else 1.23
	ram.speed = 31. if enraged() else 25.
	ram.range = ram.speed
	shooting = (not plough_next and (distance>8. or special.runs>0)) or distance>ram.range
	if modules.gun_count()==0:
		shooting = false
		ram.range = 29.
		if requested in [0,3]: requested = -1
	if requested>=0:
		special.move = MODES[requested]
		shooting = special.move in [Special.Move.CORRIDOR,Special.Move.FORT]
	else:
		special.plan(shooting)
	cannon.duration = .24
	ram.duration = 1.
	ram.damage = 24+5*rank
	match special.move:
		Special.Move.CORRIDOR:
			cannon.duration = 1.85
			cannon.wind = 1.45
		Special.Move.FORT:
			cannon.duration = 1.75
			cannon.wind = 1.62
		Special.Move.MARCH:
			ram.wind = 1.43
			ram.duration = 1.18
			ram.speed = 37.
			ram.damage = 32+4*rank

# A called guard only has 18 s. Drive out of the side gate briskly,
# brake before acquisition, then keep the usual telegraph and pursuit.
func _chase(dt: float, aim: Vector3, v: Vector3, pressure: float, d: float) -> Vector3:
	var motion := super._chase(dt,aim,v,pressure,d)
	if not arriving: return motion
	var boost := smoothstep(RANGE-3.,RANGE+4.,d)
	return motion.limit_length(4.) * (1.+4.4*boost)

func _update_lanes() -> void:
	arriving = false
	requested = -1
	special.lock(self,shooting,aim_range)
	plough_next = shooting
	if not shooting or special.move!=Special.Move.BASIC: return
	rig.focus(aim_range)
	for i in 2:
		if not rig.guns[i].visible: continue
		var start := rig.muzzle(i)
		start.y = 0.
		var dir := rig.line(i)
		var a := to_global(start)
		var b := to_global(start+dir*RANGE)
		var length := RANGE
		for box in covers:
			var hit: Variant = box.intersects_segment(a,b)
			if hit != null: length = minf(length,a.distance_to(hit))
		lengths[i] = length
		lanes[i].rotation.y = atan2(dir.x,dir.z)
		lanes[i].position = start + dir*length*.5
		lanes[i].scale.z = maxf(.01,length)
		sights[i].rotation.y = lanes[i].rotation.y
		sights[i].position = lanes[i].position+Vector3.UP*rig.muzzle(i).y
		sights[i].scale = Vector3(.026,.026,maxf(.01,length))

# Damage resolves once, even at the crossing. Test the actual muzzle lines
# and their clipped endpoints, including a driver who moved behind a wall.
func _salvo(offset: Vector3) -> bool:
	if special.move!=Special.Move.BASIC or not Ground.clear_path(position,position+offset): return false
	for i in 2:
		if not rig.guns[i].visible: continue
		var muzzle := rig.muzzle(i)
		var rel := basis.inverse()*offset-muzzle
		rel.y = 0.
		var dir := rig.line(i)
		var along := rel.dot(dir)
		if along>=0. and along<=lengths[i] and (rel-dir*along).length()<=HALF_WIDTH:
			hit_point = to_global(muzzle)
			return true
	return false

func _animate(dt: float, _distance_to_car: float) -> void:
	clock += dt
	if flash>0.:
		flash = maxf(0.,flash-dt)
		if flash==0.:
			for mesh in plating: mesh.material_overlay = null
	var armed := phase==Phase.WINDUP
	var firing := phase==Phase.STRIKE
	var charge := clampf(1.-remaining/tuning().wind,0.,1.) if armed else 0.
	var recoil := clampf(remaining/cannon.duration,0.,1.) if shooting and firing and special.move==Special.Move.BASIC else 0.
	if not shooting and armed and not warning: _warning()
	if warning:
		warning.visible = not shooting and armed
		warning.position.z = 4.4 + charge*2.
		warning.scale = Vector3(2.8,1.,1.4)
		warning.material_override = _glow(ALERT)
	var basic := special.move==Special.Move.BASIC
	for i in 2:
		var enabled := basic and shooting and rig.guns[i].visible
		sights[i].visible = enabled and armed
		var lane := lanes[i]
		lane.visible = enabled and (armed or firing)
		if not lane.visible: continue
		lane.scale.x = .18*recoil+.03 if firing else HALF_WIDTH*2.
		lane.scale.y = lane.scale.x if firing else .045
		lane.position.y = rig.muzzle(0).y if firing else .28
		lane.material_override = _glow(Color("fff3bc") if firing else Color("ff421a87"))
	var drive := 1. if firing else charge
	rig.pose(dt,clock,charge if shooting else 0.,recoil,0. if shooting else drive,enraged())

func hint() -> String:
	if stun>0.: return "Оглушён   /   Открывайте огонь"
	if phase in [Phase.WINDUP,Phase.STRIKE]:
		match special.move:
			Special.Move.CORRIDOR: return "Огненный коридор  /  Выйдите за лучи"
			Special.Move.MARCH: return "Королевский марш  /  Объезжайте огонь"
			Special.Move.FORT:
				if special.intact.has(false): return "Оборона  /  Бейте по открытому двигателю"
				return "Оборона  /  Обходите щит сбоку"
	if phase==Phase.RECOVER and special.intact.has(false):
		return "Двигатель открыт  /  Урон ×1,65"
	if phase==Phase.RECOVER and not shooting and not special.hazards.is_empty():
		return "Заграждение  /  Объезжайте отметки"
	if phase==Phase.WINDUP:
		var salvo := "Перекрёстный залп" if modules.gun_count()==2 else "Одиночный залп"
		return (salvo if shooting else "Таран отвалом")+"   /   %.1f с"%remaining
	if phase==Phase.RECOVER: return "Перезарядка   /   Цельтесь выше отвала"
	return "Уходите с линии огня" if shooting else "Уклоняйтесь от тарана"
