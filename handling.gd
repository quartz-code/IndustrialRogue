extends RefCounted

const EYE := Vector3(0, 1.65, -.48)
const BRAKE := 38.0
const SPIN_AT_REST := 1.52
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
		rate = 6.5
	elif target * speed < 0:
		rate = 26.0*braking
	elif target < 0:
		rate = acceleration*(2./3.)
	speed = move_toward(speed, maxf(target, -.56 * top_speed), rate * delta)
	steer = move_toward(steer, clampf(turn, -1.0, 1.0), delta * (9.0 if turn else 12.0))

	# Pivot even when pinned against a wall. Grip tightens under braking.
	var yaw := lerpf(SPIN_AT_REST, 2.64, smoothstep(0, 6, absf(speed)))
	yaw -= .049 * maxf(0.0, absf(speed) - 6.0)
	actor.rotate_y(steer * yaw * delta * sqrt(grip) * handling)
	var right := actor.basis.x
	var forward := -actor.basis.z
	var side_speed := actor.velocity.dot(right) * exp(-delta * (17.0 if brake else 9.0*grip))
	actor.velocity = (forward * speed + right * side_speed).limit_length(absf(speed))
	var incoming := actor.velocity
	actor.move_and_slide()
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
