extends "res://director/pattern.gd"
## Short-lived contacts are part of the same ray test as the buggy. No extra
## bots, rewards, physics timers or damage ticks from a lingering visual arc.
const Road = preload("res://director/shustrik_path.gd")
const Rig = preload("res://models/shustrik_rig.gd")
const Effects = preload("res://director/shustrik_fx.gd")
const Move = Road.Move
const NAMES := ["","Срез","Двойной шаг","Разворот на 180°","Замыкание","Стрелка","Рогатка","Отбой","Росчерк"]
const DODGE := ["","Меняйте курс","Ждите второго рывка","Смените полосу","Сбейте любой штырь",
	"Уходите от дуги","Сбейте опору","Бейте по накопителю","Сбейте второй штырь"]
const COST := [0,0,1,1,1,1,1,2,2]
const PIN := AABB(Vector3(-.75,0,-.75),Vector3(1.5,2.5,1.5))
const PIN_HP := 12
const TIP := Vector3.UP*1.63
const SIGHT := 1.08
const ARC_RADIUS := 2.
const FLASH := .21
const KICK := 1.38
const SWEEP_LOCK := 1.81
signal launched(point: Vector3)
var route := Road.new()
var effects := Effects.new()
var move := Move.NONE
var elapsed := 0.
var hint := ""
var gun := 0
var pin_hp := PackedInt32Array([0,0])
var locked := false
var sight_at := INF
var struck := false
var slipping := false
var aim := Vector3.ZERO
var start := Vector3.ZERO
var end := Vector3.ZERO
var fire_at := 0.
var drift := Vector3.ZERO
var slide_time := 0.
var _spent := 0
var _traces := [Vector3.ZERO,Vector3.ZERO]
var _tips := [Vector3.ZERO,Vector3.ZERO]
var _light := [0.,0.]

func build(source: Art) -> void:
	super.build(source)
	add_child(effects)
	effects.build(source)

func cancel() -> void:
	move = Move.NONE
	pin_hp.fill(0)
	_light.fill(0.)
	hint = ""
	locked = false
	sight_at = INF
	struck = false
	slipping = false
	drift = Vector3.ZERO
	effects.reset()

func begin(barrel: int) -> void:
	cancel()
	move = route.kind
	gun = barrel
	elapsed = 0.
	_spent = 0
	hint = NAMES[move]+"   /   "+DODGE[move]
	fire_at = route.end_time+SIGHT
	match move:
		Move.FENCE,Move.SWEEP,Move.RECOIL: fire_at = route.end_time
		Move.TURN: fire_at = 1.28+SIGHT
		Move.SLING,Move.BOLT: fire_at += .4

func primed() -> int:
	if move==Move.NONE or slipping or struck: return -1
	if move==Move.RECOIL: return 2 if elapsed<KICK else -1
	if move==Move.STEP and elapsed<.5: return 1
	if move in [Move.BOLT,Move.FENCE]: return 2 if elapsed<Road.SECOND else gun
	return gun

func pin_hit(a: Vector3, b: Vector3, closest: Vector3) -> Vector3:
	for i in 2:
		if pin_hp[i]<=0: continue
		var point := route.pins[i]
		var hit: Variant = PIN.intersects_segment(a-point,b-point)
		if hit!=null and a.distance_squared_to(point+hit)<a.distance_squared_to(closest):
			closest = point+hit
	return closest

func hit_index(point: Vector3) -> int:
	for i in 2:
		if pin_hp[i]>0 and PIN.grow(.025).has_point(point-route.pins[i]): return i
	return -1

func break_pin(i: int, amount: int) -> void:
	pin_hp[i] = maxi(0,pin_hp[i]-amount)
	if pin_hp[i]>0: return
	effects.hide_pin(i)
	impact.emit(route.pins[i]+TIP,1.65)
	if move in [Move.FENCE,Move.SWEEP]:
		cancel()
		return
	if i==route.pivot_at(elapsed): _lose_grip(elapsed)
	else: hint = "Штырь сбит   /   Следите за заносом"

func _lose_grip(t: float) -> void:
	slipping = true
	locked = false
	slide_time = 0.
	var speed := route.at(t).distance_to(route.at(t-.02))/.02
	drift = route.at(t-.02).direction_to(route.at(t))*minf(speed,Road.MAX_SPEED)
	hint = "Срыв поворота   /   Бейте в борт"
	pin_hp.fill(0)

func goal(dt: float, point: Vector3) -> Vector3:
	effects.reset()
	elapsed += dt
	var pivot := route.pivot_at(elapsed)
	if pivot>=0 and pin_hp[pivot]==0 and not slipping: _lose_grip(elapsed-dt)
	if slipping:
		slide_time += dt
		drift = drift.move_toward(Vector3.ZERO,dt*68.)
		return point+drift*dt
	return route.at(elapsed)

func heading(point: Vector3, target: Vector3, velocity: Vector3) -> Vector3:
	if slipping: return drift.normalized()
	if move==Move.RECOIL: return -route.axis
	if move==Move.SWEEP and elapsed>.4: return -route.axis
	if move==Move.TURN and elapsed<1.2:
		# Swing the tail out while still passing, finish the turn in reverse.
		return route.axis.rotated(Vector3.UP,PI*smoothstep(.59,1.19,elapsed))
	if move in [Move.SLING,Move.BOLT] and elapsed<route.end_time-.16:
		var forward := route.tangent(elapsed+.07)
		if not forward.is_zero_approx(): return forward
	if not locked:
		aim = target+flat(velocity).limit_length(16.)*(.25 if move==Move.CUT else .08)
		if elapsed>=fire_at-SIGHT and move not in [Move.FENCE,Move.SWEEP]:
			locked = true
			hint = NAMES[move]+"   /   Сойдите с линии"
	return point.direction_to(aim)

func _launch(rig: Rig, i: int, to: Vector3) -> void:
	var muzzle := rig.muzzle(i)
	rig.strokes[i] = .14
	_traces[i] = muzzle
	_tips[i] = to
	_light[i] = elapsed+.12
	launched.emit(muzzle)

func _anchors(rig: Rig) -> void:
	for i in route.pins.size():
		var p := route.pins[i]
		if elapsed>=(Road.FIRST if i==0 else Road.SECOND) and not (_spent & (1<<i)):
			_spent |= 1<<i
			var barrel := i if route.pins.size()==2 else gun
			if not Ground.clear_path(rig.muzzle(barrel),p):
				cancel()
				return
			pin_hp[i] = PIN_HP
			_launch(rig,barrel,p+TIP)
		if pin_hp[i]>0:
			var lit := move!=Move.BOLT or (i==0)==(elapsed<route.first_exit)
			effects.pin(i,p,lit,elapsed)
	var pivot := route.pivot_at(elapsed)
	if pivot>=0 and pin_hp[pivot]>0:
		if not Ground.clear_path(rig.global_position,route.pins[pivot]):
			_lose_grip(elapsed)
			return
		effects.tether(route.pins[pivot]+TIP,rig.global_position+TIP,elapsed)
	# Once a pivot has been passed it can no longer be broken for a free stun.
	if move==Move.BOLT and elapsed>=route.first_exit: pin_hp[0] = 0
	if move in [Move.SLING,Move.BOLT] and elapsed>=route.end_time: pin_hp.fill(0)

func _discharge(target: Vector3, rig: Rig) -> void:
	var fence := move==Move.FENCE
	if pin_hp[0]<=0 or (fence and pin_hp[1]<=0): return
	var lock_at := Road.SECOND if fence else SWEEP_LOCK
	if not locked:
		start = route.pins[0]
		var endpoint := route.pins[1] if fence else flat(rig.hardpoints[Rig.Part.BATTERY].global_position)
		end = clip(start,endpoint)
		if elapsed>=lock_at: locked = true
	if not struck and elapsed>=fire_at:
		struck = true
		if on_line(target,start,end,ARC_RADIUS): harm.emit(38,start)
		impact.emit((start+end)*.5,3.8)
	var progress := (elapsed-lock_at)/(fire_at-lock_at)
	effects.danger(start+TIP,end+TIP,progress,struck,elapsed)

func _rail(target: Vector3, rig: Rig) -> void:
	if not locked or struck: return
	start = flat(rig.muzzle(gun))
	var ray := start.direction_to(aim)
	# If the driver has already slipped behind the muzzle, never shoot back
	# through the cockpit. A lost line costs the whole salvo.
	if ray.dot(-rig.global_basis.z)<.7 or aim.distance_to(start)<1.:
		sight_at = INF
		return
	end = clip(start,start+ray*46.)
	if elapsed<fire_at:
		sight_at = minf(elapsed,sight_at)
		effects.sight(rig.muzzle(gun),end+Vector3.UP*1.05,1.-(fire_at-elapsed)/SIGHT)
		return
	struck = true
	if elapsed-sight_at<.93: return
	_launch(rig,gun,end+Vector3.UP*1.05)
	if on_line(target,start,end,1.62): harm.emit(37,start)

func _recoil(rig: Rig) -> void:
	if elapsed<KICK or struck: return
	struck = true
	for i in 2:
		var muzzle := rig.muzzle(i)
		var point := route.barrier(flat(muzzle),-route.axis)+Vector3.UP*muzzle.y
		_launch(rig,i,point)
		impact.emit(point,2.95)

func resolve(target: Vector3, rig: Rig, speed: Vector3) -> bool:
	if speed.length_squared()>16.*16.:
		for i in 2:
			var back := rig.to_global(Vector3(-1.6 if i==0 else 1.6,.62,2.22))
			effects.trail(i,back,back-speed*.11)
	if slipping: return slide_time>=.74
	_anchors(rig)
	if move==Move.NONE: return true
	match move:
		Move.FENCE,Move.SWEEP: _discharge(target,rig)
		Move.RECOIL: _recoil(rig)
		_: _rail(target,rig)
	for i in 2:
		if _light[i]>elapsed: effects.shot(i,_traces[i],_tips[i])
	return elapsed>=fire_at+FLASH
