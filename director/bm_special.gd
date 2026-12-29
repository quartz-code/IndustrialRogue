extends "res://director/pattern.gd"
const Rig = preload("res://models/burmalda_rig.gd")
enum Move { NONE, CLAWS, LIVES, TAIL, ORDER, FRENZY }
const TAIL_RADIUS := 19.
const CLAW_WIDTH := 2.45
var flight := -1.
var leg := 0
var takeoff_yaw := 0.
var move := Move.NONE
var elapsed := 0.
var hint := ""
var marks: Array[MeshInstance3D] = []
var beams: Array[MeshInstance3D] = []
var starts: Array[Vector3] = []
var ends: Array[Vector3] = []
var spent: Array[bool] = []
var aim := Vector3.ZERO
var brace := 0.
var origin := Vector3.ZERO

func cancel() -> void:
	flight = -1.
	move = Move.NONE
	hint = ""
	brace = 0.
	clear_parts()
	marks.clear()
	beams.clear()
	starts.clear()
	ends.clear()
	spent.clear()

func begin(kind: Move, point: Vector3, target: Vector3) -> void:
	cancel()
	move = kind
	elapsed = 0.
	origin = flat(point)
	aim = flat(target)
	var forward := origin.direction_to(aim)
	var side := forward.cross(Vector3.UP)
	match move:
		Move.ORDER:
			hint = "Приказ директора  /  Три пресса"
		Move.FRENZY:
			leg = 0
			_wall(origin)
		Move.CLAWS:
			hint = "Лазерные когти  /  Выйдите из полос"
			for i in 3:
				var lane := aim+side*(i-1)*6.5
				# Parallel cuts, centre first, then left and right.
				var a := origin+side*(i-1)*6.5+forward*6.
				var b := clip(a,lane+forward*14.)
				starts.append(a)
				ends.append(b)
				spent.append(false)
				var mark := line(Color("ff286652"))
				var y := Vector3.UP*.22
				span(mark,a+y,b+y,2.*CLAW_WIDTH,.05)
				marks.append(mark)
				beams.append(line(HOT))
				beams.append(line(PINK))
		Move.LIVES:
			hint = "Девять жизней  /  За укрытие"
			for i in 9:
				var orb := projectile(true)
				orb.hide()
				marks.append(orb)
				beams.append(line(PINK))
				starts.append(Vector3.INF)
				ends.append(forward.rotated(Vector3.UP,(i-4)*.21))
				spent.append(false)
		Move.TAIL:
			hint = "Удар хвостом  /  Отойдите от машины"
			marks.append(disc(origin,TAIL_RADIUS))
			for i in 10: beams.append(line(HOT if i<2 else Color("ff286690")))

func step(dt: float, target: Vector3, body: Node3D, rig: Rig) -> void:
	var previous := elapsed
	elapsed += dt
	target = flat(target)
	var done := false
	brace = smoothstep(0.,.85,elapsed)
	match move:
		Move.ORDER:
			done = elapsed>2.75
		Move.FRENZY:
			if previous==0.: takeoff_yaw = body.rotation.y
			done = _bounce(body,target,rig)
		Move.CLAWS:
			for i in 3:
				if not rig.emitters[i%2].visible:
					marks[i].hide()
					beams[i*2].hide()
					beams[i*2+1].hide()
					continue
				var age := elapsed-1.26-absf(i-1)*(.46 if i==0 else .92)
				var a := starts[i]
				var b := ends[i]
				if age<0.: continue
				marks[i].hide()
				if not spent[i]:
					spent[i] = true
					rig.discharge(i%2,1.42)
					cue.emit("claw",rig.muzzle(i%2),-10.)
					if on_line(target,a,b,CLAW_WIDTH): harm.emit(14,a)
					impact.emit(a.lerp(b,.68),2.)
				var foot := Vector3.UP*.36
				span(beams[i*2],a+foot,b+foot,.26,.54)
				span(beams[i*2+1],rig.muzzle(i%2),a.lerp(b,clampf(age/.23,0.,1.)),.24,.24)
				beams[i*2].visible = age<.26
				beams[i*2+1].visible = age<.26
			done = elapsed>2.48
		Move.LIVES:
			brace = 1.-smoothstep(1.9,2.4,elapsed)
			_orbs(dt,target,rig)
			done = spent.all(func(x: bool): return x)
		Move.TAIL:
			charge(marks[0],elapsed/1.35)
			if previous<1.17 and elapsed>=1.17: cue.emit("tail",origin,-8.)
			if previous<1.35 and elapsed>=1.35:
				impact.emit(origin,TAIL_RADIUS)
				if target.distance_to(origin)<=TAIL_RADIUS and Ground.clear_path(origin,target):
					harm.emit(23,origin)
			brace = 1.-smoothstep(1.3,1.94,elapsed)
			var spin := smoothstep(1.17,1.94,elapsed)
			body.rotation.y += TAU*(spin-smoothstep(1.17,1.94,previous))
			for i in beams.size():
				var a := TAU*spin-i*.154
				var p := origin+Vector3.UP*1.1
				var end := clip(origin,origin+body.basis.z.rotated(Vector3.UP,-i*.154)*TAIL_RADIUS)
				span(beams[i],p,end+Vector3.UP*1.1,.38,.53)
				beams[i].visible = spin>0. and spin<1. and a>0.
			done = elapsed>=1.94
	if done: cancel()

# Launch in a fan. Guidance expires before the end of the flight.
func _orbs(dt: float, target: Vector3, rig: Rig) -> void:
	for i in 9:
		if spent[i]: continue
		var age := elapsed-1.05-.115*i
		var orb := marks[i]
		if not starts[i].is_finite() and not rig.emitters[i%2].visible:
			orb.hide()
			spent[i] = true
			continue
		var tip := rig.muzzle(i%2)
		if age<0.:
			orb.visible = age>-.85
			orb.position = tip+ends[i]*(-age*3.)+Vector3.UP*(i%3)
			orb.scale = Vector3.ONE*maxf(.05,smoothstep(-.85,0.,age))
			continue
		if not starts[i].is_finite():
			starts[i] = tip
			rig.discharge(i%2,.89)
			cue.emit("orb",tip,-15.)
		var a := starts[i]
		var dir := ends[i]
		var desired := flat(a).direction_to(target)
		if age<2.1 and not desired.is_zero_approx():
			dir = dir.rotated(Vector3.UP,clampf(dir.signed_angle_to(desired,Vector3.UP),-dt*1.04,dt*1.04))
		var b := a+dir*dt*22.
		b.y = lerpf(tip.y,1.25,smoothstep(0.,.42,age))
		orb.visible = true
		orb.position = b
		orb.basis = Basis(Quaternion(Vector3.UP,(b-a).normalized())) if b!=a else orb.basis
		span(beams[i],b,b-dir*3.1,.32,.32)
		starts[i] = b
		ends[i] = dir
		var blocked := not Ground.clear_path(a,b)
		var hit := not blocked and b.y<3. and on_line(target,flat(a),flat(b),1.85)
		if hit or blocked or age>=4. or maxf(absf(b.x),absf(b.z))>60.:
			spent[i] = true
			orb.hide()
			beams[i].hide()
			if hit: harm.emit(9,a)
			if hit or blocked: impact.emit(flat(b),1.65)

# Keep the middle of the arc high enough to pass over every bunker.
# Both wall pads are inside the chassis turning envelope.
func _wall(point: Vector3) -> void:
	origin = point
	elapsed = 0.
	flight = -1.
	var side := 1. if point.x<=0. else -1.
	aim = Vector3(side*49.,0.,clampf(point.z,-36.,36.))
	hint = "Кошачье безумие  /  Стена %d из 2"%(leg+1)
	if leg==2:
		aim = ends[0]
		hint = "Кошачье безумие  /  Уйдите из круга"
	if not marks.is_empty(): marks.pop_back().queue_free()
	marks.append(disc(aim,12.))

func _bounce(body: Node3D, target: Vector3, rig: Rig) -> bool:
	var delay := .94 if leg!=1 else .48
	var duration := maxf(.9,origin.distance_to(aim)/64.)
	var t := clampf((elapsed-delay)/duration,0.,1.)
	brace = smoothstep(0.,delay,elapsed)*(1.-smoothstep(0.,.18,t))
	if t>0. and flight<=0.: cue.emit("wall",origin,-8.)
	flight = t
	charge(marks[0],elapsed/(delay+duration))
	var dir := origin.direction_to(aim)
	if not dir.is_zero_approx():
		body.rotation.y = lerp_angle(takeoff_yaw,atan2(-dir.x,-dir.z),smoothstep(0.,delay,elapsed))
	body.position = origin.lerp(aim,smoothstep(.15,.85,t))+Vector3.UP*44.*t*(1.-t)
	if t<1.: return false
	rig.compress()
	cue.emit("land",aim,-10.)
	impact.emit(aim,12.)
	if target.distance_to(aim)<=12. and Ground.clear_path(aim,target): harm.emit(22,aim)
	leg += 1
	if leg==3: return true
	if leg==2:
		# Search safe landing centres around the locked driver. The footprint
		# predicate is shared with the regular pounce.
		var landing := Vector3.ZERO
		var best := INF
		for i in 24:
			for d: float in [10.8,7.,4.,14.,18.,22.]:
				var p := target+Vector3.BACK.rotated(Vector3.UP,TAU*i/24.)*d
				var cost := absf(d-10.8)+p.distance_to(aim)*.002
				if cost<best and body.fits(p) and Ground.clear_path(p,target):
					best = cost
					landing = p
		ends.append(landing)
	_wall(aim)
	return false
