extends RefCounted

const Parts = preload("res://parts.gd")
const ZENIT := preload("res://chassis.gd").ZENIT
const FRAME_HP := 25
const SCANNER_RANGE := 4.
const COST := [35.,25.]
const BURST := [6.,8.]
const COOLDOWN := [17.,12.]
const RESTART := 20.
const FIELD_RANGE := 6.
const BOOST_INPUT := .75
const AMBIENT := 20.
const LIMIT := 120.
const HYSTERESIS := 3.
const EMERGENCY_HEAT := .2
const EMERGENCY_COOLING := 4.
const MAX_STEP := 1./60.
enum Phase { NORMAL, WARM, HOT, CRITICAL, EMERGENCY }
const THRESHOLD := [AMBIENT,70.,85.,100.,LIMIT]
const OUTPUT := [1.,1.,.85,.70,.40]

# A fresh snapshot, with full throttle figures for the workshop. No per-frame
# bonuses are written back to equipment or to this snapshot.
static func calculate(config:Dictionary, owned:Array, chassis:Dictionary=ZENIT) -> Dictionary:
	var mass := maxf(1.,chassis.mass)
	var hull:int = chassis.hull + (FRAME_HP if owned[3] else 0)
	var radius:int = chassis.radius
	var motor := {}
	var battery := {}
	var radiator := {}
	var grip := 0
	var boost_speed := 0.
	var boost_accel := 0.
	var boost_heat := 0.
	var turbo_draw := 0.
	var field_draw := 0.
	var gun_draw:=0.
	var gun_heat:=0.
	var mitigation := 0.
	for serial:int in config.values():
		if serial<0: continue
		var part := Parts.spec(serial)
		mass += maxf(0.,part.mass)
		hull += part.get("hp",0)
		radius += part.get("collection",0)
		match part.kind:
			"gun":
				var rate:float
				if serial in Parts.MORTARS:
					var count:=mini(part.magazine,part.volley)
					rate=count/(part.prepare+(count-1)*part.gap+part.eject+part.reload)
				else: rate=1./part.period
				gun_draw+=part.energy*rate
				gun_heat+=part.thermal*rate
				if part.has("secondary"):
					gun_draw+=part.secondary.energy/part.secondary.period
					gun_heat+=part.secondary.thermal/part.secondary.period
			"control":
				gun_draw+=part.energy
				gun_heat+=part.thermal
			"motor": motor=part
			"cell": battery=part
			"cooler": radiator=part
			"wheel": grip+=part.grip
			"aux":
				if part.has("boost_speed"):
					boost_speed+=part.boost_speed
					boost_accel+=part.boost_accel
					boost_heat+=part.boost_heat
					turbo_draw+=part.drain
				if part.has("mitigation"):
					mitigation=maxf(mitigation,part.mitigation)
					field_draw+=part.drain
	var k := maxf(1.,chassis.reference_mass)/mass
	var roll := pow(k,.35)
	var speed:float=motor.get("speed",0)*roll
	var accel:float=motor.get("accel",0)*k
	var power:float=motor.get("power",0)
	var heat:float=motor.get("heat",0)
	var factor:float=battery.get("factor",0.)
	var boost:=not motor.is_empty() and not battery.is_empty() and turbo_draw>0
	return {
		gun_draw=gun_draw,gun_heat=gun_heat,mass=mass,power=power,specific=power*1000./mass,
		speed=speed+(boost_speed*roll if boost else 0.),accel=accel+(boost_accel*k if boost else 0.),
		cruise=speed,base_accel=accel,handling=sqrt(k)*chassis.get("handling",1.),braking=roll,grip=grip,
		hull=hull,radius=radius,reach=chassis.reach+(SCANNER_RANGE if owned[4] else 0.),
		capacity=battery.get("capacity",0),regen=battery.get("regen",0),
		shield=COOLDOWN[0]*factor,wave=COOLDOWN[1]*factor,
		interval=radiator.get("interval",0.),cooling=radiator.get("cooling",0.),
		heat=heat,max_heat=heat+(boost_heat if boost else 0.),turbo_draw=turbo_draw if boost else 0.,
		field_draw=field_draw,mitigation=mitigation}

signal notice(text:String)
var spec:Dictionary
var energy:float
var temperature:=AMBIENT
var phase:=Phase.NORMAL
var depleted:=false
var turbo:=false
var field:=false
var throttle:=0.
var velocity:=0.
var warning_delay:=0.

func _init(snapshot:Dictionary) -> void:
	spec=snapshot
	energy=spec.capacity

func speed_limit() -> float:
	return (spec.speed if turbo else spec.cruise)*OUTPUT[phase]

func acceleration() -> float:
	return (spec.accel if turbo else spec.base_accel)*OUTPUT[phase]

func control(gas:float, brake:bool, speed:float) -> void:
	throttle=0. if brake else clampf(gas,-1.,1.)
	velocity=absf(speed)
	_update_modules()

func _update_modules() -> void:
	if energy<=.000001:
		energy=0.
		depleted=true
	elif energy>=RESTART-.000001:
		depleted=false
	var was_boosting:=turbo
	turbo=not depleted and phase<Phase.CRITICAL and spec.turbo_draw>0 and throttle>=BOOST_INPUT
	if depleted:
		field=false
		if was_boosting: notice.emit("Турбина недоступна   /   Нет энергии")

func spend(id:int) -> bool:
	if energy+.000001<COST[id]:
		if warning_delay<=0:
			notice.emit("Недостаточно энергии")
			warning_delay=1.5
		return false
	energy=maxf(0.,energy-COST[id])
	if id==0: field=false
	_thermal_step(BURST[id])
	return true

func _thermal_step(change:float) -> void:
	temperature=clampf(temperature+change,AMBIENT,LIMIT)
	var old:=phase
	if temperature>=LIMIT-.000001:
		temperature=LIMIT
		phase=Phase.EMERGENCY
	elif phase==Phase.EMERGENCY:
		if temperature<=THRESHOLD[Phase.HOT]+.000001:
			phase=Phase.HOT
	else:
		while phase<Phase.CRITICAL and temperature>=THRESHOLD[phase+1]-.000001:
			phase+=1
		while phase>Phase.NORMAL and temperature<=THRESHOLD[phase]-HYSTERESIS:
			phase-=1
	_update_modules()
	if phase>old:
		match phase:
			Phase.WARM: notice.emit("Температура растёт")
			Phase.HOT: notice.emit("Двигатель перегревается")
			Phase.CRITICAL: notice.emit("Турбина недоступна" if spec.turbo_draw else "Критический нагрев")
			Phase.EMERGENCY: notice.emit("Аварийное охлаждение")

# Bound the step so a large delta cannot skip a power cut or heat threshold.
func advance(delta:float, nearby:bool, protected_by_q:bool) -> void:
	_update_modules()
	warning_delay=maxf(0.,warning_delay-delta)
	while delta>1e-9:
		var dt:=minf(delta,MAX_STEP)
		delta-=dt
		field=nearby and not protected_by_q and not depleted and spec.field_draw>0
		var draw:float=(spec.turbo_draw if turbo else 0.)+(spec.field_draw if field else 0.)
		energy=clampf(energy+(spec.regen-draw)*dt,0.,spec.capacity)
		var load:=absf(throttle)*(.65+.35*smoothstep(0.,maxf(.1,speed_limit()*.8),velocity))
		var net:float=spec.heat*load-spec.cooling
		if turbo: net+=spec.max_heat-spec.heat
		if phase==Phase.EMERGENCY:
			net=minf(-EMERGENCY_COOLING,spec.heat*load*EMERGENCY_HEAT-spec.cooling)
		_thermal_step(net*dt)

func weapon_load(draw:float,heat:float) -> bool:
	if draw>0 and (depleted or energy<draw): return false
	energy=maxf(0.,energy-draw)
	_thermal_step(heat)
	return true
