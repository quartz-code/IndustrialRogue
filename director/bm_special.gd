extends "res://director/pattern.gd"
const Rig = preload("res://models/burmalda_rig.gd")
enum Move { NONE, CLAWS, LIVES, TAIL }
const TAIL_RADIUS := 19.
const CLAW_WIDTH := 2.45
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
				var orb := art.drum(self,Vector3.ZERO,.59,1.44,Color.WHITE)
				orb.material_override = Bot._glow(HOT)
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
		Move.CLAWS:
			for i in 3:
				var age := elapsed-1.26-absf(i-1)*(.46 if i==0 else .92)
				var a := starts[i]
				var b := ends[i]
				if age<0.: continue
				marks[i].hide()
				if not spent[i]:
					spent[i] = true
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
		var tip := rig.muzzle(i%2)
		if age<0.:
			orb.visible = age>-.85
			orb.position = tip+ends[i]*(-age*3.)+Vector3.UP*(i%3)
			orb.scale = Vector3.ONE*maxf(.05,smoothstep(-.85,0.,age))
			continue
		if not starts[i].is_finite(): starts[i] = tip
		var a := starts[i]
		var dir := ends[i]
		var desired := flat(a).direction_to(target)
		if age<2.1 and not desired.is_zero_approx():
			dir = dir.rotated(Vector3.UP,clampf(dir.signed_angle_to(desired,Vector3.UP),-dt*1.04,dt*1.04))
		var b := a+dir*dt*22.
		b.y = lerpf(tip.y,1.25,smoothstep(0.,.42,age))
		orb.visible = true
		orb.position = b
		orb.basis = Basis(Quaternion(Vector3.UP,dir))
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
