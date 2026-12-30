extends RefCounted
## Simulated independently of the camera. The switch is a hard cut for
## hydraulics and trolley motors, but cannot stop a load already in free fall.
const Plant = preload("res://director/foundry.gd")
const CENTRES := [Vector3(0,0,-9),Vector3(0,0,32)]
const DIE := 5.2
const DROP := 4.2
const CRANE := 2
const HOME := -28.
const TRAVEL := 12.8
const DESCENT := .73
const RESET := 11.
const HIT_TIME := .86
const AUTO := 1.95
const REMOTE := 1.26
const RELEASE := 1.66
const LABELS := ["ПРЕСС 01","ПРЕСС 02","КРАН"]
const DAMAGE := [125,125,94]
const DRIVER := [46,46,36]
const RADII := [DIE,DIE,DROP]
var zones := PackedVector4Array()
var power := true
var x := HOME
var cargo := Vector3.ZERO
var loaded := true
var shatter := 3.
var ride := 0.
var origin := 0.
var timer: Array[float] = [0.,0.,0.]
var delay: Array[float] = [0.,0.,0.]
var cooldown: Array[float] = [0.,0.,0.]
var contact: Array[float] = [.1,.1,1.5]
var crossed: Array[bool] = [false,false]
var target := -1
var danger := -1
signal warning(index: int, centre: Vector3)
signal dropped(centre: Vector3)
signal hit(index: int, centre: Vector3, on_player: bool, on_boss: bool)

func _init() -> void:
	zones.resize(3)
	reset(true)

func reset(online: bool) -> void:
	power = online
	timer.fill(0.)
	cooldown.fill(0.)
	crossed.fill(false)
	contact.fill(.1)
	contact[CRANE] = 1.5
	target = -1
	danger = -1
	ride = 0.
	x = HOME
	origin = HOME
	loaded = true
	shatter = 3.
	cargo = Vector3(x,TRAVEL,Plant.LANES[0])
	_paint()

func point(i: int) -> Vector3:
	return Vector3(x,0,Plant.LANES[0]) if i==CRANE else CENTRES[i]

func covers(i: int, at: Vector3, extra := 0.) -> bool:
	var d := point(i)-at
	if i==CRANE: return d.x*d.x+d.z*d.z<=pow(DROP+extra,2.)
	return maxf(absf(d.x),absf(d.z))<=DIE+extra

func ready(i: int) -> bool:
	return power and timer[i]<=0. and cooldown[i]<=0.

func _arm(i: int, seconds: float) -> void:
	delay[i] = seconds
	timer[i] = seconds
	if i==CRANE: origin = x
	warning.emit(i,point(i))

# The commander sees the same target as the driver's G prompt. A remote
# strike locks the footprint, never the moving opponent.
func order() -> bool:
	if target<0 or not ready(target) or timer.max()>0.: return false
	_arm(target,RELEASE if target==CRANE else REMOTE)
	target = -1
	return true

func blocked(at: Vector3) -> String:
	if not power: return "Нет питания   /   Восстановите свет"
	if timer.max()>0.: return "Механизм уже запущен"
	for i in 3:
		if cooldown[i]>0. and covers(i,at,2.6):
			return "%s   /   Готовность через %d с"%[LABELS[i],ceili(cooldown[i])]
	return "Заманите Кузьму под пресс или груз"

func shell(at: Vector3) -> void:
	for i in 2:
		if ready(i) and covers(i,at): _arm(i,AUTO)

func progress(i: int) -> float:
	if timer[i]<=0.: return 0.
	return maxf(.001,1.-timer[i]/delay[i])

func height(i: int) -> float:
	if timer[i]>0.:
		var close := 1.-smoothstep(0.,.39,timer[i])
		return lerpf(15.-1.4*progress(i),contact[i],close*close)
	if cooldown[i]>0.:
		return lerpf(contact[i],15.,smoothstep(.13,HIT_TIME,RESET-cooldown[i]))
	return 15.

func _paint() -> void:
	for i in 3:
		var p := point(i)
		var pulse := progress(i)
		if cooldown[i]>0.:
			var elapsed := RESET-cooldown[i]
			pulse = 1.+elapsed/HIT_TIME if elapsed<HIT_TIME else -1.
		if not power and timer[i]<=0.: pulse = -2.
		zones[i] = Vector4(p.x,p.z,RADII[i],pulse)

func _trolley(dt: float) -> void:
	var y := TRAVEL
	if timer[CRANE]>0.:
		if timer[CRANE]<=DESCENT:
			if loaded: dropped.emit(point(CRANE))
			loaded = false
			y = lerpf(TRAVEL,contact[CRANE],pow(1.-timer[CRANE]/DESCENT,2.))
	elif cooldown[CRANE]>0.:
		var age := RESET-cooldown[CRANE]
		# Return the empty magnet, pick up a second bundle behind the gate.
		x = lerpf(origin,HOME,smoothstep(.86,6.,age))
		loaded = age>=6.
		y = -2. if not loaded else lerpf(1.5,TRAVEL,smoothstep(6.,9.,age))
		ride = maxf(0.,age-9.)
		if age>9.: x = HOME*cos(ride*.47)
	elif power:
		ride += dt
		x = HOME*cos(ride*.47)
		loaded = true
	cargo = Vector3(origin if not loaded else x,y,Plant.LANES[0])

func advance(dt: float, driver: Vector3, boss: Vector3, online: bool) -> void:
	power = online
	shatter = minf(shatter+dt,3.)
	danger = -1
	target = -1
	for i in 3:
		if not power and (i!=CRANE or loaded or cooldown[i]>0.):
			# The spring return is mechanical. Do not leave a shoe down in the dark.
			if i!=CRANE and cooldown[i]>RESET-HIT_TIME:
				cooldown[i] = maxf(0.,cooldown[i]-dt)
			timer[i] = 0.
			continue
		cooldown[i] = maxf(0.,cooldown[i]-dt)
		if timer[i]>0.:
			var under := covers(i,driver)
			var caught := covers(i,boss,2.6)
			if i==CRANE:
				contact[i] = minf(TRAVEL-.4,boss.y+4.2) if caught else (3.4 if under else 1.5)
			else:
				contact[i] = minf(13.5,boss.y+2.6) if caught else (2.1 if under else .1)
			timer[i] = maxf(0.,timer[i]-dt)
			if timer[i]<=0.:
				cooldown[i] = RESET
				if i==CRANE: shatter = 0.
				hit.emit(i,point(i),under,caught)
		if i<2:
			var inside := covers(i,driver)
			if inside and not crossed[i] and ready(i): _arm(i,AUTO)
			crossed[i] = inside
	if power or shatter==0. or timer[CRANE]>0.: _trolley(dt)
	for i in 3:
		if timer[i]>0. and covers(i,driver): danger = i
		if target<0 and ready(i) and covers(i,boss,2.6): target = i
	_paint()
