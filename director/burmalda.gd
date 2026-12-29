extends "res://models/bots.gd"

const Rig = preload("res://models/burmalda_rig.gd")
const Court = preload("res://models/director_yard.gd")
const Quartz = preload("res://models/quartz.gd")
const Modules = preload("res://director/modules.gd")
var modules := Modules.new()
var fuse := preload("res://director/fuse.gd").new()
const Special = preload("res://director/bm_special.gd")
var special := Special.new()
var pending := false
var requested := Special.Move.NONE
const DRILLS := ["Лазерные когти","Девять жизней","Удар хвостом","Приказ директора","Кошачье безумие"]
var sequence := 0
const HULL := 1080
const VOLLEY_DAMAGE := 18
const BEAM_TIME := .24
const FEINT_TIME := .46
var feint := false
signal fired(point: Vector3)
var quartz := Quartz.new()
var volley_due := true
var shooting := false
var lock := Vector3.ZERO
var charge_time := 0.
var _yaw_start := 0.
var _yaw_end := 0.
var _call_turn := 0.
var _call_locked := false
const RELAY := AABB(Vector3(-1.35, 2.45, -9.25), Vector3(2.7, 2.1, 1.1))
const BODY := AABB(Vector3(-5.9, .35, -8.05), Vector3(11.8, 8.6, 15.3))
const GEAR := [0., 26., 0., 42.]
# Half width and forward reach include the car, so the centre of a car on
# the edge of the painted lane is the last point that can take damage.
const HALF_LANE := 8.25
const NOSE := 10.75
const SPLASH := 12.
const CLEARANCE := 10.1
var overheated := false
var airborne := false
var interrupted := false
var rig := Rig.new()
var stage := 1
var clock := 0.
var hot := false
var calling := false
var relay: MeshInstance3D
var lane: MeshInstance3D
var landing: MeshInstance3D
var start := Vector3.ZERO
var goal := Vector3.ZERO
var duration := 0.
var combo := 0
var connected := false
var hint := ""

func deploy(art: Art) -> void:
	hp = HULL
	heavy = true
	footprint = 7.
	add_child(rig)
	rig.build(art)
	for i in 2:
		var gun := rig.emitters[i]
		modules.add("Е-40  /  "+("Л" if i==0 else "П"),gun,gun.get_aabb(),72)
	for i in 2:
		modules.add("УСКОРИТЕЛЬ  /  "+("Л" if i==0 else "П"),rig.drive.pods[i],
			AABB(Vector3(-1.44,3.8,-2.95),Vector3(2.88,2.88,6.11)),48)
	modules.broken.connect(_lost_part)
	fuse.mount(art,self,Vector3(-2.35,6.12,-8.51),1.08,true)
	add_child(special)
	special.build(art)
	add_child(quartz)
	quartz.build()
	relay = art.box(self, RELAY.get_center(), RELAY.size, Color.WHITE)
	relay.material_override = _glow(Color("ff3181"))
	relay.hide()
	lane = art.box(self, Vector3.ZERO, Vector3.ONE, Color.WHITE)
	landing = art.drum(self, Vector3.ZERO, SPLASH, .08, Color.WHITE)
	(landing.mesh as CylinderMesh).radial_segments = 64
	for mark: MeshInstance3D in [lane,landing]:
		mark.top_level = true
		var material := ShaderMaterial.new()
		material.shader = preload("res://assets/shaders/director_danger.gdshader")
		material.set_shader_parameter("jump",mark==landing)
		material.set_shader_parameter("extent",SPLASH)
		mark.material_override = material
		mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mark.hide()
	_rest(.7)

func aim_point() -> Vector3:
	return to_global(RELAY.get_center()) if calling else position + Vector3.UP * 4.5

func intersection(a: Vector3, b: Vector3) -> Vector3:
	var first := to_local(a)
	var last := to_local(b)
	var p: Variant = BODY.intersects_segment(first, last)
	if calling:
		var r: Variant = RELAY.intersects_segment(first, last)
		if r != null and (p == null or first.distance_squared_to(r) < first.distance_squared_to(p)): p = r
	return fuse.intersection(a,b,modules.intersection(a,b,Vector3.INF if p == null else to_global(p)))

func _lost_part(index: int) -> void:
	rig.stagger(index)
	if index>=2:
		rig.drive.online[index-2] = false
		return
	quartz.disable(index)
	if modules.gun_count()==0 and shooting:
		_rest(1.35)
		hint = "Е-40 отключены  /  Огонь по корпусу"

func _dash_limit() -> float:
	return 37.-9.*rig.drive.online.count(false)

func hit_relay(p: Vector3) -> bool:
	return calling and RELAY.grow(.03).has_point(to_local(p))

func impact() -> void:
	flash = .09
	rig.get_node("Chassis").material_overlay = _glow(Color("fff3bb66"))

func push_away(_from: Vector3) -> void:
	if special.move!=Special.Move.NONE and special.elapsed<1. and special.flight<=0.:
		special.cancel()
		_rest(1.7)
		hint = "Атака сорвана"
	elif phase == Phase.WINDUP and not calling:
		_rest(1.7)
		hint = "Атака сорвана"

func tuning() -> Dictionary:
	if shooting: return {damage = VOLLEY_DAMAGE*modules.gun_count()/2}
	return {damage = [0, 20, 24, 14][stage]}

func damage_multiplier() -> float:
	if overheated: return 1.5
	if stage==3 and phase!=Phase.RECOVER and not shooting and not airborne: return .5
	return 1.

func _rest(seconds: float) -> void:
	pending = false
	feint = false
	overheated = false
	airborne = false
	phase = Phase.RECOVER
	remaining = seconds
	lane.hide()
	landing.hide()
	shooting = false
	quartz.hide()
	position.y = 0.
	hint = ""

func change(next: int, signal_open: bool) -> void:
	if next != stage or signal_open != calling:
		special.cancel()
		if stage!=next: sequence = 0
		combo = 0
		if airborne:
			# Changing stage cancels the impact, never the trajectory over a bunker.
			interrupted = true
			landing.hide()
			hint = ""
		else:
			_rest(1.1)
		pending = next==stage and calling and not signal_open
		# Each transformation starts with its signature movement.
		if stage != next: volley_due = false
		stage = next
		calling = signal_open
		_call_locked = false
		relay.visible = calling

# Conservative turning radius, including the corners of the ram.
static func fits(p: Vector3) -> bool:
	if maxf(absf(p.x), absf(p.z)) > 60. - CLEARANCE: return false
	if p.y > Court.COVER.y + .1: return true
	var dx := maxf(absf(absf(p.x)-25.)-Court.COVER.x*.5,0.)
	var dz := maxf(absf(absf(p.z)-25.)-Court.COVER.z*.5,0.)
	return dx*dx + dz*dz >= CLEARANCE*CLEARANCE

static func _arc(a: Vector3, b: Vector3, t: float) -> Vector3:
	return a.lerp(b,t) + Vector3.UP * (40.*t*(1.-t))

func _route(dir: Vector3, reach: float, jump: bool) -> Vector3:
	var count := ceili(reach * 2.)
	# A high jump may cross a bunker only if the ascent and descent clear it.
	if jump and count > 0:
		var end := start + dir*reach
		# At 15% and 85% of the arc the chassis is 5.1 m above ground.
		# Test both low segments flat, including their exact inner endpoints.
		var steps := ceili(count*.15)
		var clear := true
		for i in steps+1:
			var t := .15*i/steps
			if not fits(start.lerp(end,t)) or not fits(end.lerp(start,t)):
				clear = false
				break
		if clear: return end
	var result := start
	for i in range(1, count+1):
		var p := start + dir*minf(i*.5,reach)
		if not fits(p): break
		result = p
	return result

func _detour(dir: Vector3, target: Vector3) -> Vector3:
	# Pick a visible tangent to the obstruction. Back out if the player is
	# already at the blade, giving them room before the next telegraph.
	var best := -INF
	var result := start
	for i in 16:
		var candidate := _route(dir.rotated(Vector3.UP,i*TAU/16.), 21., false)
		var length := start.distance_to(candidate)
		if length < 5.: continue
		var gap := candidate.distance_to(target)
		var score := length + (gap if start.distance_to(target) < NOSE+1. else -gap)
		if score > best:
			best = score
			result = candidate
	return result

# Alternate ranged fire and movement. A missed opportunity never stalls the boss.
func _lock_volley(target: Vector3) -> bool:
	if modules.gun_count()==0 or not volley_due or combo > 0: return false
	var aim := target-position
	aim.y = 0.
	if aim.length() < 29. or aim.length() > 80.: return false
	if not Court.clear_path(position,target): return false
	var right := aim.normalized().cross(Vector3.UP)
	for i in 2:
		var side := 1. if i else -1.
		if rig.emitters[i].visible and not Court.clear_path(position+right*6.12*side,target): return false
	_face(aim)
	lock = position + aim + Vector3.UP*.18
	volley_due = false
	overheated = false
	shooting = true
	phase = Phase.WINDUP
	charge_time = [0.,1.65,1.45,1.25][stage]
	remaining = charge_time
	hint = "Е-40  •  Уйдите из прицела"
	winding.emit(lock,false)
	return true

func _volley(target: Vector3) -> bool:
	var release := phase == Phase.WINDUP and remaining <= 0.
	if release:
		phase = Phase.STRIKE
		remaining = BEAM_TIME
		hint = "Е-40  •  Двойной залп" if modules.gun_count()==2 else "Е-40  •  Одиночный выстрел"
	elif remaining <= 0.:
		_rest(1.35)
		# Open with claws at long range, where the plough cannot yet reach.
		pending = stage==1 and sequence==0 and position.distance_to(target)>45.
		overheated = true
		hint = "Перегрев  •  Огонь по корпусу"
		return false
	if phase != Phase.STRIKE:
		hint = "Е-40  •  Уйдите из прицела    %.1f с" % remaining
	# Both beams share one impact. Only the leading edge can deal damage.
	if not release: return false
	fired.emit(lock)
	var offset := target-lock
	offset.y = 0.
	if offset.length() > Quartz.RADIUS: return false
	if not Court.clear_path(position,target) or not Court.clear_path(lock,target): return false
	hit_point = target + target.direction_to(position)*1.6 + Vector3.UP
	return true

func _face(dir: Vector3) -> void:
	_yaw_start = rotation.y
	_yaw_end = atan2(-dir.x,-dir.z)

func _swivel(fraction: float) -> void:
	rotation.y = lerp_angle(_yaw_start,_yaw_end,smoothstep(0.,1.,fraction))

func _prepare(target: Vector3, velocity: Vector3) -> void:
	overheated = false
	interrupted = false
	start = position
	var jump := stage == 2
	var aim := target
	if jump and hot:
		aim += velocity.limit_length(15.)*.62
	elif not jump and start.distance_to(target)>NOSE+1.:
		# Intercept lateral motion. Never shorten a ram when the driver reverses.
		var lateral := start.direction_to(target).cross(Vector3.UP).normalized()
		var lead: float = .69 if stage==1 else [.0,.78,.42][combo]
		var offset := lateral*clampf(velocity.dot(lateral),-15.,15.)*lead
		if Court.clear_path(target,target+offset): aim += offset
	aim.y = 0.
	var dir := start.direction_to(aim)
	if dir.is_zero_approx(): dir = -basis.z
	# Aim to land one chassis length short. A stationary driver takes the
	# announced shockwave at the front of the machine, never under its centre.
	var reach := clampf(start.distance_to(aim) + (-NOSE if jump else 8.), 0., [0.,65.,56.,_dash_limit()][stage])
	goal = _route(dir,reach,jump)
	if goal.distance_to(start) < 4. or target.distance_to(start) < NOSE+1.:
		goal = _detour(dir,target)
	if stage==3: goal = start.move_toward(goal,_dash_limit())
	dir = start.direction_to(goal)
	_face(dir)
	var length := goal.distance_to(start)
	duration = .97 if jump else maxf(.18,length/float(GEAR[stage]))
	charge_time = [0.,1.35,1.3,.73][stage]
	remaining = charge_time
	phase = Phase.WINDUP
	connected = false
	if jump:
		landing.global_position = goal + Vector3.UP*.2
		landing.show()
		hint = "Прыжок  •  Тепловой захват" if hot else "Прыжок  •  Уйдите из круга"
	else:
		lane.global_position = start.lerp(goal,.5)+dir*(NOSE*.5)+Vector3.UP*.2
		lane.rotation.y = _yaw_end
		lane.scale = Vector3(HALF_LANE*2.,.07,length+NOSE)
		lane.material_override.set_shader_parameter("dash",stage==3)
		lane.material_override.set_shader_parameter("extent",length+NOSE)
		lane.show()
		hint = "Таран  •  Уходите вбок" if stage == 1 else "Броня 50%%  •  Рывок %d / 3"%(combo+1)
	winding.emit(position,true)

# A driver can also approach during recovery or drive into the landing zone.
# Use the shortest free exit, checking the car's own collider against the yard.
func _separate_driver(car: Node3D) -> void:
	if not car or position.y > 1.8: return
	var p := to_local(car.position)
	if absf(p.x) >= HALF_LANE or absf(p.z) >= NOSE: return
	var correction := Vector3.ZERO
	var best := INF
	for side: float in [-1.,1.]:
		for delta: Vector3 in [Vector3(side*(HALF_LANE+.01)-p.x,0,0), Vector3(0,0,side*(NOSE+.01)-p.z)]:
			if delta.length_squared() >= best: continue
			var motion := basis * delta
			if car is CharacterBody3D and car.test_move(car.global_transform,motion): continue
			correction = motion
			best = delta.length_squared()
	car.position += correction

func _ram(before: Vector3, target: Vector3, velocity: Vector3, dt: float) -> bool:
	# Sweep relative motion, including a car crossing the path in a single step.
	var a := basis.inverse()*(target-velocity*dt-before)
	var b := basis.inverse()*(target-position)
	var front := AABB(Vector3(-HALF_LANE,-2.,-NOSE),Vector3(HALF_LANE*2.,4.,NOSE))
	var entry: Variant = front.intersects_segment(a,b)
	if entry == null: return false
	var t := a.distance_to(entry) / maxf(.00001,a.distance_to(b))
	position = before.lerp(position,clampf(t,0.,1.))
	return true

func advance(dt: float, target: Vector3, velocity: Vector3, _pressure: float, car: Node3D=null, _bodies: Array=[]) -> bool:
	clock += dt
	modules.tick(dt)
	fuse.advance(clock,hp*10<=HULL)
	var hit := _simulate(dt,target,velocity,car)
	var moving := phase==Phase.STRIKE and not shooting
	var load_up := 1.-remaining/charge_time if phase==Phase.WINDUP else 0.
	if feint: load_up = .78*sin(PI*clampf(remaining/FEINT_TIME,0.,1.))
	var flight := clampf(1.-remaining/duration,0.,1.) if airborne else special.flight
	if flight>0.: moving = true
	rig.pose(stage,1. if moving else 0.,clock,maxf(load_up,special.brace),flight,overheated)
	if special.move==Special.Move.TAIL:
		rig.drive.sweep(special.brace)
	elif special.move==Special.Move.CLAWS or special.move==Special.Move.LIVES:
		rig.aim_guns(special.aim,special.brace,0.)
	if lane.visible: lane.material_override.set_shader_parameter("charge",load_up)
	if landing.visible: landing.material_override.set_shader_parameter("charge",.58*load_up if not airborne else .58+.42*flight)
	if shooting:
		var burst := phase == Phase.STRIKE
		var charge := 1. if burst else load_up
		var kick := .93*sin(PI*pow(remaining/BEAM_TIME,2.)) if burst else 0.
		rig.aim_guns(lock,smoothstep(.38,.57,charge),kick)
		quartz.display(rig,lock,charge,burst)
	return hit

func drill(index: int) -> String:
	var kind := index+1 as Special.Move
	if kind in [Special.Move.CLAWS,Special.Move.LIVES] and modules.gun_count()==0:
		return "Е-40 уничтожены  /  Выберите другой приём"
	if kind==Special.Move.TAIL and stage<2: return "Хвост раскроется во второй фазе"
	if kind==Special.Move.FRENZY and stage<3: return "Прыжки от стен доступны в третьей фазе"
	requested = kind
	return "Следующий приём  /  "+DRILLS[index]

func _special(target: Vector3) -> void:
	pending = false
	var kind := Special.Move.CLAWS
	if stage==3:
		kind = Special.Move.FRENZY if sequence%2==0 else Special.Move.LIVES
	elif sequence%3==1:
		kind = Special.Move.ORDER
	elif stage==2:
		kind = Special.Move.TAIL if position.distance_to(target)<Special.TAIL_RADIUS and sequence%2==0 else Special.Move.LIVES
	if requested!=Special.Move.NONE:
		kind = requested
		requested = Special.Move.NONE
	else:
		if kind==Special.Move.CLAWS and not Court.clear_path(position,target): kind = Special.Move.LIVES
		sequence += 1
	if modules.gun_count()==0 and kind in [Special.Move.CLAWS,Special.Move.LIVES]:
		kind = Special.Move.TAIL if stage>=2 and position.distance_to(target)<Special.TAIL_RADIUS else Special.Move.ORDER
	overheated = false
	special.begin(kind,position,target)
	hint = special.hint
	winding.emit(position,true)

func _simulate(dt: float, target: Vector3, velocity: Vector3, car: Node3D) -> bool:
	if flash > 0.:
		flash = maxf(0.,flash-dt)
		if flash == 0.: rig.get_node("Chassis").material_overlay = null
	if phase != Phase.STRIKE or shooting:
		_separate_driver(car)
		if calling:
			if not _call_locked:
				_face(target-position)
				_call_locked = true
				_call_turn = 0.
			_call_turn += dt
			_swivel(_call_turn/.46)
			return false
	if special.move!=Special.Move.NONE:
		special.step(dt,target,self,rig)
		hint = special.hint
		if special.move==Special.Move.NONE:
			_rest(.65)
			_separate_driver(car)
		return false
	remaining -= dt
	if phase == Phase.WINDUP:
		_swivel((1.-remaining/charge_time)/.52)
	if shooting: return _volley(target)
	if phase == Phase.RECOVER:
		if remaining <= 0.:
			if (pending or requested!=Special.Move.NONE) and combo==0:
				_special(target)
			elif stage==3 and combo==1 and not feint:
				# The shoulders load and release once BEFORE the real lane locks.
				feint = true
				special.cue.emit("feint",position,-9.)
				remaining = FEINT_TIME
				hint = "Ложный замах  •  Дождитесь стрелок"
				winding.emit(position,false)
			else:
				feint = false
				if not _lock_volley(target): _prepare(target,velocity)
			_separate_driver(car)
		return false
	if phase == Phase.WINDUP:
		if remaining<=0.:
			phase = Phase.STRIKE
			remaining = duration
			airborne = stage == 2
			lane.hide()
		return false
	var t := clampf(1.-remaining/duration,0.,1.)
	var hit := false
	if airborne:
		position = _arc(start,goal,t)
		if t < 1.: return false
		if interrupted:
			_rest(1.1)
			_separate_driver(car)
			return false
		hit = target.distance_to(goal)<=SPLASH
	else:
		var before := position
		# Accelerate under load and brake on a miss. Sweep the entire travelled segment.
		var eased := smoothstep(0.,1.,t)
		position = start.lerp(goal,lerpf(t,eased,.78 if stage==3 else .57))
		hit = _ram(before,target,velocity,dt)
		if hit: remaining = 0.
	_separate_driver(car)
	if hit:
		connected = true
		hit_point = target + Vector3.UP
	if remaining <= 0.:
		rig.compress()
		combo += 1
		if stage == 3 and combo < 3: _rest(.2)
		else:
			combo = 0
			volley_due = true
			_rest(2.6 if stage==3 else 1.95)
			pending = true
			overheated = true
			hint = "Перегрев  •  Огонь по корпусу"
	return hit
