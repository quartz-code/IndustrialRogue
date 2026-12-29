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
	var free := lift>0. and lift<1.
	# Phase selection can put the chassis into a fast repositioning slide.
	dash = dash or (lift==0. and step>dt*12. and step<2.)
	planted = 0
	var tilt := Vector2.ZERO
	if free or airborne or dash or sliding or step>2.:
		# Fold for the winch, or drag the blades like skates during the ram.
		# Neither motion advances the ordinary walking sequence.
		if not free and (airborne or (sliding and not dash)):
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
