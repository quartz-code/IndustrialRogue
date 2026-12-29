extends RefCounted
## Workshop 13. Distances along both lines run from the feed gate to the melt.
## Only the running fight advances this clock, including the floor shaders.
const LANES := [7.,-23.]
const SIGNS := [1.,-1.]
const PADS := [Vector3(-12,0,23),Vector3(12,0,-8)]
const RADIUS := 4.65
const EDGE := 26.
const HALF := 4.6
const VAT := 6.4
const SPEED := 5.2
const REPAIR := 10.
const BONUS := 2.
const FEED := -39.
const PERIOD := 69.
const COUNT := 6
const STOP := 5.
const FALL := .40

class Load:
	var lane: int
	var kind: int
	var along: float
	var across: float
	var taken := false
	var falling := 0.
	var exit_speed := 0.

	func point() -> Vector3:
		var x := EDGE+falling*exit_speed if falling>0. else along
		return Vector3(SIGNS[lane]*x,0,LANES[lane]+across)

var cargo: Array[Load] = []
var metres: Array[float] = [0.,0.]
var halted: Array[float] = [0.,0.]
var surge: Array[float] = [0.,0.]
var time := 0.
var line := -1
var molten := false
var carried := Vector3.ZERO
var nearest := 0
var to_pad := Vector3.ZERO
var range_m := INF
var working := false
var power := 0.
var spare := false
var installed := false
var night := false
var still := false
signal splash(at: Vector3)
signal pickup(at: Vector3, stored: bool)
signal online(at: Vector3)

func _init() -> void:
	for i in 2:
		for j in COUNT:
			var load := Load.new()
			load.lane = i
			load.kind = (i+j)%3
			load.along = FEED+(j+.35-i*.24)*PERIOD/COUNT
			load.across = [-2.32,1.93,-.33,2.4,-1.89,.57][(j+2*i)%COUNT]
			cargo.append(load)

static func belt_at(p: Vector3) -> int:
	for i in 2:
		if absf(p.z-LANES[i])<HALF and p.x*SIGNS[i]<EDGE and p.x*SIGNS[i]>=FEED:
			return i
	return -1

static func in_melt(p: Vector3) -> bool:
	for i in 2:
		if p.x*SIGNS[i]>=EDGE and absf(p.z-LANES[i])<VAT: return true
	return false

func speed(i: int) -> float:
	if halted[i]>0.: return 0.
	return SPEED*(1.85 if surge[i]>0. else 1.)

func strike(at: Vector3) -> void:
	var i := belt_at(at)
	if i>=0 and halted[i]<=0.: surge[i] = 2.6

func stop_near(at: Vector3) -> void:
	for i in 2:
		if absf(at.z-LANES[i])<HALF+9. and at.x*SIGNS[i]<EDGE+9.:
			halted[i] = STOP
			surge[i] = 0.

func set_phase(stage: int, restart := false) -> void:
	if not restart and night==(stage==3): return
	night = stage==3
	working = false
	power = 0.
	installed = false
	if restart:
		halted.fill(0.)
		surge.fill(0.)

func restored() -> bool:
	return night and power>=REPAIR

func advance(dt: float, driver: CharacterBody3D, holding: bool, speed_mps: float) -> void:
	time += dt
	var on := belt_at(driver.position)
	carried = Vector3.ZERO
	for i in 2:
		var step := speed(i)*dt
		metres[i] = fposmod(metres[i]+step,PERIOD)
		if i==on and step>0.:
			var before := driver.position
			driver.move_and_collide(Vector3.RIGHT*(SIGNS[i]*step))
			carried = (driver.position-before)/dt
		for load in cargo:
			if load.lane!=i: continue
			var previous := load.along
			load.along += step
			if load.along>=FEED+PERIOD:
				load.along -= PERIOD
				load.taken = false
				load.falling = 0.
			if load.taken: continue
			if load.along>=EDGE:
				# After clearing the lip a part keeps falling even if F stops the drive.
				var last := load.falling
				if previous<EDGE:
					load.exit_speed = step/dt
					load.falling = (load.along-EDGE)/load.exit_speed
				else: load.falling += dt
				if last<.21 and load.falling>=.21: splash.emit(load.point())
				continue
			if load.point().distance_squared_to(driver.position)<5.76:
				load.taken = true
				var store := not spare and not installed and not restored()
				if store: spare = true
				pickup.emit(load.point(),store)
		halted[i] = maxf(0.,halted[i]-dt)
		surge[i] = maxf(0.,surge[i]-dt)
	line = belt_at(driver.position)
	molten = in_melt(driver.position)
	nearest = 0 if driver.position.distance_squared_to(PADS[0])<driver.position.distance_squared_to(PADS[1]) else 1
	to_pad = PADS[nearest]-driver.position
	range_m = to_pad.length()
	still = absf(speed_mps)<1.25
	working = night and not restored() and holding and still and range_m<RADIUS
	if working:
		if spare:
			power += BONUS
			installed = true
			spare = false
		power = minf(REPAIR,power+dt)
		if restored():
			working = false
			online.emit(PADS[nearest])
