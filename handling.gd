extends RefCounted

const Yard=preload("res://models/scrapyard.gd")
const EYE := Vector3(0, 1.65, -.48)
const BRAKE := 38.0
const BASE := 2.25 # distance between Zenit axles
var slide:=0.
var eye:=EYE
var speed := 0.0
var steer := 0.0
var bump := 0.0
var _pitch := 0.0
var _roll := 0.0
var _rumble := 0.0
var _kick := 0.0
var _phase := 0.0

func reset(actor: CharacterBody3D) -> void:
	actor.velocity = Vector3.ZERO
	speed = 0.0
	slide=0.
	steer = 0.0
	bump = 0.0
	_pitch = 0.0
	_roll = 0.0
	_rumble = 0.0
	_kick = 0.0
	_phase = 0.0

func step(delta: float, actor: CharacterBody3D, throttle: float, turn: float, brake: bool, top_speed: float, acceleration:=15., grip:=1., handling:=1., braking:=1.) -> float:
	var previous := speed
	var target := 0.0 if brake else clampf(throttle, -1.0, 1.0) * top_speed
	var rate := acceleration
	if brake:
		rate = BRAKE*braking
	elif is_zero_approx(target):
		rate = 2.2 + absf(speed)*.09
	elif target * speed < 0:
		target=0.
		rate = 22.0*braking
	elif target < 0:
		rate = acceleration*(2./3.)
	speed = move_toward(speed, maxf(target, -.56 * top_speed), rate * delta)
	var v:=absf(speed)
	var limit:=.61/(1.+.006*v*v)
	steer=move_toward(steer,clampf(turn,-1.,1.)*limit/.4,delta*(5.2 if turn else 7.))
	slide=move_toward(slide,1. if brake and v>3. else 0.,delta*(8. if brake else 3.))
	var yaw:=speed*tan(clampf(steer*.4,-limit,limit))/BASE
	actor.rotate_y(clampf(yaw*sqrt(grip)*handling*(1.+slide*.28),-2.15,2.15)*delta)
	var right := actor.basis.x
	var forward := -actor.basis.z
	var side_speed:=actor.velocity.dot(right)*exp(-delta*grip*lerpf(11.,1.4,slide))
	actor.velocity = (forward * speed + right * side_speed).limit_length(v)
	var incoming := actor.velocity
	actor.move_and_slide()
	if actor.get_parent().has_meta("scrapyard"):
		actor.position=Yard.on_ground(actor.position)
	bump = 0.0
	for index in actor.get_slide_collision_count():
		var normal := actor.get_slide_collision(index).get_normal()
		bump = maxf(bump, -incoming.dot(normal))
	if bump > .01:
		speed = actor.velocity.dot(forward)
		if bump > 3.0:
			shock(bump / 24.0)
	var accel := (speed - previous) / maxf(delta, .001)
	_pitch = lerpf(_pitch, clampf(accel * .00094, -.034, .021), 1.0 - exp(-delta * 9.0))
	_roll = lerpf(_roll, -steer * speed * .0024, 1.0 - exp(-delta * 7.0))
	return speed

func shock(strength := 1.0) -> void:
	_kick = maxf(_kick, clampf(strength, 0, 1))

func view(delta: float, camera: Camera3D, intensity: float) -> void:
	_phase += delta * (32.0 + absf(speed) * 1.89)
	_rumble = lerpf(_rumble, .00098 + absf(speed) * .00013, 1.0 - exp(-delta * 5.0))
	var vibration := _rumble * sin(_phase) + .019 * _kick * sin(_phase * 1.32)
	camera.position = eye + Vector3(-_roll, vibration, _pitch) * intensity
	camera.rotation = Vector3(_pitch + vibration * .7, _roll * .24, _roll + _kick * .009 * sin(_phase)) * intensity
	_kick = move_toward(_kick, 0.0, delta * 4.8)
