extends RefCounted
## Alternating banks of four, with the second pair delayed by 49 cm of travel.
## Offsets are relative to the neutral stance, but planted tips stay in world space.
const STRIDE := 5.4
const BEAT := [0., 3.19, 0., 3.19, 2.7, .49, 2.7, .49]

class Foot:
	var offset := Vector3.ZERO
	var start := Vector3.ZERO
	var lead := Vector3.ZERO
	var phase := 1.
	var duration := .45

var legs: Array[Foot] = []
var previous := Vector3.INF
var distance := 0.
var travel := Vector3.ZERO
var airborne := false
var sliding := false
var planted := 0
var heave := 0.
var pitch := 0.
var roll := 0.
var _shock := 0.
var _velocity := 0.

func _init() -> void:
	for i in 8: legs.append(Foot.new())

func tick(dt: float, point: Vector3, lift: float, dash: bool) -> void:
	var delta := Vector3.ZERO if previous==Vector3.INF else point-previous
	previous = point
	delta.y = 0.
	var step := delta.length()
	var free := (lift>0. and lift<1.) or climbing
	# Phase selection can put the chassis into a fast repositioning slide.
	dash = dash or (climbing and step>dt*4. and time<0.) or (lift==0. and step>dt*12. and step<2.)
	planted = 0
	var tilt := Vector2.ZERO
	if free or airborne or dash or sliding or step>2.:
		# Fold for the winch, or drag the blades like skates during the ram.
		# Neither motion advances the ordinary walking sequence.
		if climbing or (airborne and lift==1.):
			_contacts()
		elif not free and (airborne or (sliding and not dash)):
			planted = 255
		distance = 0.
		for foot in legs:
			foot.phase = 1.
			foot.offset = foot.offset.move_toward(Vector3.ZERO,dt*16.)
	else:
		var speed := step/maxf(dt,.001)
		for i in 8:
			var foot := legs[i]
			var edge := fposmod(BEAT[i]-distance,STRIDE)
			if edge<step and foot.phase>=1.:
				foot.start = foot.offset
				foot.lead = delta.normalized()*1.55
				foot.phase = 0.
				foot.duration = clampf(2.17/speed,.25,.5)
			if foot.phase==1.:
				foot.offset -= delta
				continue
			foot.start -= delta
			foot.phase = minf(1.,foot.phase+dt/foot.duration)
			var t := foot.phase
			# A foot finishes its arc even if the body stops during a lock.
			if step<.0001 or foot.lead.dot(delta)<0.:
				foot.lead = foot.lead.move_toward(Vector3.ZERO,dt*5.)
			foot.offset = foot.start.lerp(foot.lead,smoothstep(.04,.96,t))
			var arc := smoothstep(0.,.39,t)*(1.-smoothstep(.48,1.,t))
			foot.offset.y = arc*1.52*(1.-2.*lift)
			tilt += Vector2((1.5-i%4)*.5,signf(3.5-i))*arc
			if foot.phase==1.: planted |= 1<<i
		distance = fposmod(distance+step,STRIDE)
	airborne = free
	sliding = dash
	if step>.0001: travel = delta.normalized()
	# The suspension compresses on contact and releases under damping.
	if planted: _velocity -= 8. if planted==255 else 3.8
	var elapsed := minf(dt,.12)
	while elapsed>0.:
		var h := minf(elapsed,1./60.)
		_velocity -= (154.*_shock+13.*_velocity)*h
		_shock += _velocity*h
		elapsed -= h
	heave = _shock*(1.-2.*lift)
	var response := 1.-exp(-dt*10.)
	var load := -.087 if dash else tilt.x*.029
	pitch = lerpf(pitch,load+_shock*.046,response)
	roll = lerpf(roll,tilt.y*.021,response)

# Two pairs pull against the uprights flanking the extractor. The front
# hooks take the roof load before either of the rear pairs can let go.
const CROSSING := 2.10
const WALL_Z := -41.4
const SOCKET := [0.,0.,.79,.42]
const LATCH := [1.23,1.44,1.82,1.95]
var climbing := false
var approach := 0.
var start := Vector3.ZERO
var time := 0.
var previous_time := 0.
var twist := 0.

func begin(point: Vector3) -> void:
	start = point
	approach = clampf(Vector2(start.x,start.z-WALL_Z).length()/31.,.55,1.95)
	time = -approach
	climbing = true

func ascend(dt: float, floor_height: float, roof_height: float) -> Vector3:
	previous_time = time
	time = minf(CROSSING,time+dt)
	var t := time
	var retreat := smoothstep(-approach,0.,t)
	var p := start.lerp(Vector3(0.,floor_height,WALL_Z),retreat)
	# Compress the suspension, haul twice, then hang on the front hooks.
	var crouch := smoothstep(-.13,.27,t)-smoothstep(.48,.79,t)
	var heave_a := smoothstep(.5,.91,t)
	var heave_b := smoothstep(.97,1.39,t)
	var swing := smoothstep(1.37,1.69,t)-smoothstep(1.69,2.07,t)
	var transfer := .47*heave_a+.53*heave_b
	p.y += (roof_height-floor_height)*transfer-1.08*crouch+.64*swing
	p.z -= 1.24*(heave_a-smoothstep(1.12,1.62,t))
	twist = .42*(heave_a-smoothstep(1.,1.44,t))-.16*swing
	return p

func _contacts() -> void:
	for i in 8:
		var j := i%4
		var lag := .12 if i>=4 else 0.
		var first: float = SOCKET[j]+lag
		var last: float = LATCH[j]+lag
		if (j>=2 and previous_time<first and time>=first) or (previous_time<last and time>=last):
			planted |= 1<<i

func grip(i: int, floor_tip: Vector3, rail_tip: Vector3) -> Vector3:
	var j := i%4
	var t := time-(.12 if i>=4 else 0.)
	var side := signf(floor_tip.x)
	var p := floor_tip
	if j>=2:
		var at: float = SOCKET[j]
		var anchor := Vector3(14.*side,8.,-52.65) if j==3 else Vector3(16.74*side,13.5,-53.32)
		var extend := smoothstep(at-.41,at,t)
		p = p.lerp(anchor,extend)
		p.z += sin(PI*extend)*2.65
	var latch: float = LATCH[j]
	var swing := smoothstep(latch-(.62 if j<2 else .42),latch,t)
	p = p.lerp(rail_tip,swing)
	p.x += side*sin(swing*PI)*(2.6 if j<2 else .84)
	if j>=2: p.z += sin(swing*PI)*1.5
	return p

func bend_fraction(i: int) -> float:
	var j := i%4
	var t := time-(.12 if i>=4 else 0.)
	var latch: float = LATCH[j]
	if j<2: return smoothstep(latch-.62,latch,t)
	var at: float = SOCKET[j]
	return .39*smoothstep(at-.41,at,t)+.61*smoothstep(latch-.42,latch,t)

# Save each attachment independently. A press can interrupt the climb
# while some blades hold the wall and the others have not left the floor.
var dropping := false
var released: Array[Vector3] = []
var bends: Array[float] = []
var drop := 0.
var drop_y := 0.
var drop_angle := 0.

func let_go(from: Vector3, tips: Array[Vector3]) -> void:
	released.clear()
	bends.clear()
	for i in 8:
		# After release the hooks travel down the lane with the chassis.
		# Only the height is measured in world space.
		released.append(tips[i]+Vector3.UP*from.y)
		bends.append(bend_fraction(i) if climbing else 1.)
	drop_y = from.y
	drop_angle = twist
	drop = 0.
	climbing = false
	dropping = true

func fall(dt: float, floor_height: float, broken: bool) -> float:
	drop = minf(1.,drop+dt/(.46 if broken else .71))
	twist = drop_angle*(1.-drop)+.21*sin(PI*drop)
	dropping = drop<1.
	return lerpf(drop_y,floor_height,drop*drop)

func release(i: int) -> float:
	return smoothstep(.036*(i%4),.84+.05*(i%4),drop)
