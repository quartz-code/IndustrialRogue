extends "res://models/thistle.gd"
## Reserved boss. All telegraphs, recoil and damage use the same simulation clock.
const Rig = preload("res://models/kuzma.gd")
const Pattern = preload("res://director/pattern.gd")
const Modules = preload("res://director/modules.gd")
const HULL := 1120
const FLOOR := 6.35
const ROOF := 11.8
const HEIGHT := Vector3.UP*FLOOR
const WIDTHS := [4.4,5.6,6.1,4.7]
const LEVEL := [1.,.75,.50,.20]
const HITBOX := AABB(Vector3(-5.65,-3.26,-5.7),Vector3(11.3,6.77,10.38))
const LOCK := AABB(Vector3(-1.3,-1.3,-1.3),Vector3.ONE*2.6)
var rig := Rig.new()
var modules := Modules.new()
var markers := Pattern.new()
var beams: Array[MeshInstance3D] = []
var dots: Array[MeshInstance3D] = []
var tracks: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var socket := Node3D.new()
var tether: MeshInstance3D
var hook: MeshInstance3D
var stage := 1
var clock := 0.
var age := 0.
var cycle := 0.
var lift := 0.
var pulse := 0.
var winding_up := false
var noise := false
var heard := Vector3.ZERO
var notice := ""
var jam := 0.
var stagger := 0.
var recoil_time := 0.
var brace := 0.
var press := 0.
var origin := Vector3.ZERO
var landing := Vector3.ZERO
var strikes := 0
var rail_hit := false
var in_zone := false
var scrape_in := 0.
var clank_in := 0.
var sweep: MeshInstance3D
signal salvo(from: Vector3, to: Vector3)
signal crash(at: Vector3, size: float)
signal footfall(at: Vector3, direction: Vector3, sliding: bool)

func deploy(art: Art, _level: int, _players: int) -> void:
	hull = HULL
	hp = HULL
	heavy = true
	rank = 3
	add_child(rig)
	rig.build(art)
	plating.append(rig.armour)
	add_child(markers)
	markers.build(art)
	markers.add_child(socket)
	socket.hide()
	art.box(socket,Vector3.ZERO,LOCK.size,Rig.DARK)
	for i in 2:
		var strip := art.box(socket,Vector3.ZERO,Vector3(.34,3.16,2.77),Color.WHITE)
		strip.rotation.z = PI*(.25+i*.5)
		strip.material_override = _glow(Rig.ICE)
		modules.add("ПУШКА  /  "+("Л" if i==0 else "П"),rig.guns[i],Rig.GUN,76)
		beams.append(markers.line(Rig.RED))
	tether = markers.line(Rig.METAL)
	sweep = markers.line(Color("ff365580"))
	hook = Rig.part(markers,Rig.claw(),"DropKnife")
	hook.material_override = rig.steel
	hook.hide()
	_select(1,Vector3(0,0,22))

func _select(next: int, target: Vector3) -> void:
	stage = next
	# Lower the body into a free lane when exiting an overhead ambush.
	landing = Pattern.flat(position)
	if next==4 and landing.distance_to(Pattern.flat(target))<17.:
		var side := 1. if landing.z>target.z else -1.
		if absf(target.z+side*22.)>39.: side = -side
		landing.z = clampf(target.z+side*22.,-39.,39.)
	age = 0.
	cycle = 0.
	pulse = 0.
	jam = 0.
	strikes = 0
	winding_up = false
	notice = ""
	heard = Pattern.flat(target)
	socket.hide()
	tether.hide()
	sweep.hide()
	hook.hide()
	for dot in dots: dot.queue_free()
	dots.clear()
	for i in 2:
		tracks[i] = heard
		beams[i].hide()
		var dot := markers.disc(Vector3.ZERO,WIDTHS[stage-1])
		dot.hide()
		dots.append(dot)
	markers.cue.emit("wall" if next==3 else "march",position,-12.)

func drill(next: int, target: Vector3) -> void:
	stagger = 0.
	recoil_time = 0.
	hp = int(HULL*LEVEL[next-1])
	_select(next,target)

func intersection(a: Vector3,b: Vector3) -> Vector3:
	var p: Variant = HITBOX.intersects_segment(rig.bridge.to_local(a),rig.bridge.to_local(b))
	var hit := Vector3.INF if p==null else rig.bridge.to_global(p)
	var bubble := Geometry3D.segment_intersects_sphere(a,b,rig.pod.global_position,3.45)
	if not bubble.is_empty() and a.distance_squared_to(bubble[0])<a.distance_squared_to(hit): hit = bubble[0]
	hit = modules.intersection(a,b,hit)
	if socket.visible:
		p = LOCK.intersects_segment(socket.to_local(a),socket.to_local(b))
		if p!=null and a.distance_squared_to(socket.to_global(p))<a.distance_squared_to(hit):
			hit = socket.to_global(p)
	return hit

func damage_at(point: Vector3, amount: int) -> int:
	if socket.visible and LOCK.grow(.01).has_point(socket.to_local(point)):
		socket.hide()
		tether.hide()
		rail_hit = true
		jam = 3.2
		markers.cue.emit("shear",point,-6.)
		return 52
	if modules.damage(point,amount): return maxi(1,roundi(amount*.62))
	if jam>0. or stagger>0.: return roundi(amount*1.55)
	if lift>.98: return maxi(1,roundi(amount*.58))
	return amount

func crush() -> void:
	# A hydraulic trip actually breaks the current aim or charge.
	_clear_marks()
	tether.hide()
	socket.hide()
	winding_up = false
	cycle = 0.
	pulse = 0.
	brace = 0.
	press = 0.
	stagger = 2.2
	recoil_time = 1.
	if lift>0.: rail_hit = true
	notice = "Приводы смяты  /  Урон ×1,55"

func push_away(_from: Vector3) -> void:
	stun = 2.

func _clear_marks() -> void:
	for i in 2:
		beams[i].hide()
		dots[i].hide()
	sweep.hide()
	hook.hide()

func _fire(i: int, player: Vector3, damage: int, radius: float) -> void:
	var p := tracks[i]
	rig.recoil[i] = 1.08
	salvo.emit(rig.muzzle(i),p)
	markers.cue.emit("salvo",rig.muzzle(i),-10.)
	crash.emit(p,radius)
	if player.distance_to(p)<=radius: markers.harm.emit(damage,p+Vector3.UP)

func _track(dt: float, p: Vector3, v: Vector3) -> void:
	var hunting := stage==3
	var delay := 1.55 if hunting else 1.13
	var duration := 1.08 if hunting else .91
	var radius: float = WIDTHS[stage-1]
	var end := delay+duration
	var before := cycle
	cycle += dt
	var blade := hunting or modules.gun_count()==0
	var count := 1 if blade else 2
	if before==0.:
		heard = p
		# The directional warning takes priority over an incidental rail contact.
		if hunting: clank_in = .22
		markers.cue.emit("claw" if hunting else "feint",position+Vector3.RIGHT*9.*(-1 if strikes%2 else 1),-8.)
	if noise and before<delay: heard = p
	if before<delay:
		tracks[0] = heard if hunting else p
		tracks[1] = p+v.limit_length(12.)*.67
		if stage==2: tracks[1] += Vector3.RIGHT*(6. if strikes%2==0 else -6.)
		tracks[1] = tracks[1].clamp(Vector3(-37.,0.,-53.),Vector3(37.,0.,53.))
	if before<delay and cycle>=delay:
		markers.cue.emit("press_lock",tracks[0],-9.)
		winding_up = true
	pulse = clampf((cycle-delay)/duration,0.,1.)
	brace = move_toward(brace,float(stage==1 and cycle>=delay and cycle<end+.32),dt*5.)
	press = pulse*(1.-smoothstep(end,end+.44,cycle))
	if hunting:
		notice = "Слышит двигатель  /  Сбросьте газ" if noise else "Накат  /  Уходите с метки"
	else:
		notice = "Двойной залп  /  Смените курс" if stage==1 else "Стреляйте по бирюзовому замку"
	in_zone = p.distance_to(tracks[0])<=radius
	if winding_up: notice = "Захват  /  Покиньте круг"
	if cycle>=end:
		notice = "Перезарядка  /  Бейте по корпусу" if stage==1 else "Броня  /  Сбейте бирюзовый замок"
	for i in 2:
		var active := i<count and (blade or rig.guns[i].visible)
		var fire_at := end+i*.33
		dots[i].visible = active and cycle<fire_at
		dots[i].position = tracks[i]+Vector3.UP*.14
		Pattern.charge(dots[i],pulse)
		if dots[i].visible:
			var start := tracks[i]+Vector3.UP*Rig.DECK if blade else rig.muzzle(i)
			markers.span(beams[i],start,dots[i].position,.065,.065)
		else: beams[i].hide()
		if active and before<fire_at and cycle>=fire_at:
			if blade:
				crash.emit(tracks[i],radius)
				markers.cue.emit("press",tracks[i],-6.)
				if p.distance_to(tracks[i])<=radius: markers.harm.emit(44,tracks[i]+Vector3.UP)
			else: _fire(i,p,33,radius)
	if blade and cycle<end+.6:
		hook.show()
		var down := smoothstep(end-.38,end,cycle)-smoothstep(end+.13,end+.6,cycle)
		Rig.segment(hook,tracks[0]+Vector3.UP*(Rig.DECK+.8),tracks[0]+Vector3.UP*lerpf(15.,.12,down))
	else: hook.hide()
	if cycle>end+.38: winding_up = false
	if cycle>end+1.23:
		cycle = 0.
		strikes += 1

func _lunge(dt: float,p: Vector3) -> void:
	var before := cycle
	cycle += dt
	if before==0.:
		origin = Pattern.flat(position)
		var ray := (p-origin).normalized()
		if ray.length_squared()<.3: ray = Vector3.BACK
		var goal := (p+ray*9.).clampf(-20.,20.)
		goal.z = clampf(p.z+ray.z*9.,-39.,39.)
		tracks[0] = goal
		tracks[1] = p
		markers.cue.emit("ram",position,-8.)
	if cycle<1.38:
		notice = "Рывок  /  Выйдите из красной полосы"
		markers.span(sweep,origin+Vector3.UP*.12,tracks[0]+Vector3.UP*.12,9.4,.08)
		press = smoothstep(0.,1.,cycle)
	elif cycle<2.1:
		if before<1.38: markers.cue.emit("dash",position,-7.)
		notice = "Рывок"
		sweep.hide()
		var here := origin.lerp(tracks[0],smoothstep(1.38,2.1,cycle))
		if Pattern.on_line(p,Pattern.flat(position),here,4.7): markers.harm.emit(38,position)
		position = here+HEIGHT
		press = .2
	else:
		if before<2.1:
			crash.emit(Pattern.flat(position),4.7)
			markers.cue.emit("land",Pattern.flat(position),-10.)
		notice = "Остывание  /  Бейте по корпусу"
		press = 0.
		if cycle>3.18: cycle = 0.

func advance(dt: float,target: Vector3,velocity: Vector3,_pressure: float,_car: Node3D=null,_bodies: Array=[]) -> bool:
	var p := Pattern.flat(target)
	var next := 4 if hp*5<=hull else (3 if hp*2<=hull else (2 if hp*4<=hull*3 else 1))
	if next!=stage: _select(next,p)
	clock += dt
	modules.tick(dt)
	flash = maxf(0.,flash-dt)
	if flash==0.: rig.armour.material_overlay = null
	stun = maxf(0.,stun-dt)
	rig.stage = stage
	recoil_time = maxf(0.,recoil_time-dt)
	rig.hit_reaction = recoil_time
	if stun>0. and stagger<=0.:
		notice = "Импульс  /  Приводы отключены"
		return false
	age += dt
	var up := stage in [2,3] and jam<=0. and stagger<=0.
	if up: position.x = move_toward(position.x,0.,dt*24.)
	var old := lift
	lift = move_toward(lift,1. if up else 0.,dt*(2.25 if jam>0. else .89))
	position.y = lerpf(FLOOR,ROOF,smoothstep(0.,1.,lift))
	if stage==4 and age<.64:
		position.z = move_toward(position.z,landing.z,dt*40.)
	if lift==0. and old>0.:
		crash.emit(Pattern.flat(position),7.)
		markers.cue.emit("land",position,-7.)
	if jam>0. or stagger>0. or lift!=old or age<.64:
		_clear_marks()
		jam = maxf(0.,jam-dt)
		winding_up = false
		brace = 0.
		press = 0.
		cycle = 0.
		tracks[0] = p
		tracks[1] = p
		notice = "Срыв с рельса  /  Урон ×1,55" if jam>0. else "Смена позиции"
		if stagger>0.:
			stagger = maxf(0.,stagger-dt)
			notice = "Приводы смяты  /  Урон ×1,55"
	elif stage==4:
		_lunge(dt,p)
	else:
		var speed := 8. if up else 4.5
		if not winding_up and brace<=0.:
			var dir := 1. if p.z>=position.z else -1.
			position.z = move_toward(position.z,clampf(p.z-21.*dir,-35.,35.),dt*speed)
		_track(dt,p,Pattern.flat(velocity))
	socket.visible = up and lift==1. and (stage==2 or cycle>2.65)
	if socket.visible:
		socket.position = Vector3(12.4*(-1. if strikes%2 else 1.),3.8,position.z)
		markers.span(tether,socket.position,socket.position+Vector3.UP*(Rig.DECK-3.8),.23,.23)
	else: tether.hide()
	# Spring over a car underneath the turntable. Contact damage follows
	# the marked track, the overhead mechanism stays clear of the camera.
	if lift==0. and stagger<=0.:
		var gap := p.distance_to(Pattern.flat(position))
		position.y += (1.-smoothstep(6.,15.,gap))*4.2
	var dash := stage==4 and cycle>=1.38 and cycle<2.1
	rig.danger = press if stage==4 else (pulse if winding_up else 0.)
	rig.pose(dt,clock,lift,press,brace,tracks,winding_up,dash)
	_contacts(dt)
	return false

func _contacts(dt: float) -> void:
	var gait := rig.gait
	clank_in = maxf(0.,clank_in-dt)
	scrape_in = maxf(0.,scrape_in-dt) if gait.sliding else 0.
	if not gait.planted and (not gait.sliding or scrape_in>0.): return
	for i in 8:
		if gait.sliding:
			# Only the outboard skates leave long cuts during the ram.
			if i%4 in [0,3]: continue
		elif not (gait.planted & (1<<i)): continue
		var point := rig.to_global(rig.feet[i])
		footfall.emit(point,gait.travel,gait.sliding)
		if not gait.sliding and gait.planted!=255 and clank_in==0.:
			markers.cue.emit("claw",point,-13.)
			clank_in = .16
	if gait.sliding: scrape_in = .064
