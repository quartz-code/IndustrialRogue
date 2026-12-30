extends "res://fx.gd"
## Dedicated instance of the game's bounded MultiMesh batches. All points stay
## in world space after emission, including when the BM-09 pivots mid-combo.
const Kuzina = preload("res://director/kuzina.gd")
const Shustrik = preload("res://director/shustrik.gd")
const Regent = preload("res://director/regent.gd")
const Machine = preload("res://director/burmalda.gd")
const FUCHSIA := Color("ff276e")
const DUST := Color("dfab71aa")
const STEAM := Color("f5edcea5")
var _stage := 1
var _striking := false
var _air := false
var _beam := false
var _call := false
var _emit_in := 0.
var _vent_in := 0.
var _pulse_in := 0.
var _previous := Vector3.INF
var _ribbons: Array[Vector3] = []
var _regent_id := 0
var _regent_last := Vector3.ZERO
var _regent_attack := false
var _tread_in := 0.
var _running := false
var _cells := 2
signal cue(id: String, point: Vector3, volume: float)
signal quake(point: Vector3, amount: float)

func _ready() -> void:
	super._ready()
	var dust := ShaderMaterial.new()
	dust.shader = preload("res://assets/shaders/director_dust.gdshader")
	var sphere := _batches[Kind.CLOUD].mesh as SphereMesh
	sphere.radial_segments = 14
	sphere.rings = 9
	sphere.material = dust

# The player's tyre skidmarks are managed by its own batch.
func _wheels(_dt: float, _actor: Node3D, _speed: float) -> void:
	pass

func _shockwave(p: Vector3, radius: float, accent: Color) -> void:
	var center := p+Vector3.UP*.24
	for i in 2:
		_add(Kind.RING,center+Vector3.UP*i*.19,Vector3.ZERO,Vector3(radius,5.-i,radius),
			accent if i==0 else HOT,.34+i*.15)
	var count := 12+Rendering.level*5
	for i in count:
		var axis := Vector3.FORWARD.rotated(Vector3.UP,TAU*i/count)
		var drift := axis*radius*_rng.randf_range(.8,1.35)
		_add(Kind.CLOUD,center+axis*radius*.4,drift+Vector3.UP*2.,Vector3(3.1,2.1,3.1),DUST,.65)
		_add(Kind.SHARD,center+axis*radius*.47,drift*.51+Vector3.UP*_rng.randf_range(3.,10.),
			Vector3(.26,.39,.57),Color("513e33"),.87)

func _stream(from: Vector3, to: Vector3, width: float, color: Color, life: float) -> void:
	var axis := to-from
	var length := axis.length()
	if length<.03 or length>5.: return
	var up := Vector3.RIGHT if absf(axis.y)>.96*length else Vector3.UP
	_add(Kind.TRACK,(from+to)*.5,Vector3.ZERO,Vector3(width,width,length+.055),
		color,life,Basis.looking_at(axis,up))

func _speed_lines(b: Machine) -> void:
	for i in 2:
		var p := b.rig.drive.jets[i].to_global(Vector3.BACK*3.52)
		if _ribbons.size()<=i:
			_ribbons.append(p)
		_stream(_ribbons[i],p,.75,FUCHSIA,.4)
		_stream(_ribbons[i]+Vector3.UP*.71,p+Vector3.UP*.71,.18,HOT,.32)
		_ribbons[i] = p

func _scrape(b: Machine, dash: bool) -> void:
	for s: float in [-1.,1.]:
		var edge := b.to_global(Vector3(s*(7.21 if dash else 4.71),.35,-8.07))
		var drift := b.basis*Vector3(s*_rng.randf_range(3.,7.),_rng.randf_range(1.7,5.2),12.)
		_add(Kind.CLOUD,edge,drift,Vector3(3.35,2.4,5.1),DUST,.58)
		for j in 3:
			var dir := drift+Vector3.UP*_rng.randf_range(0.,6.)+b.basis.x*_rng.randf_range(-6.,6.)
			_add(Kind.STREAK,edge,dir,Vector3(.115,.115,2.76),HOT if j else ORANGE,
				_rng.randf_range(.21,.41),Basis.looking_at(dir))
		if _previous.is_finite():
			var offset := b.basis.x*s*5.+Vector3.UP*.064
			_stream(_previous+offset,b.position+offset,.36 if dash else .94,
				Color("ff603897") if dash else Color("36212a9b"),.69 if dash else 1.65)
	_previous = b.position

func _vents(b: Machine, strong: bool) -> void:
	for s: float in [-1.,1.]:
		var p := b.rig.drive.to_global(Vector3(s*5.,8.8,4.52))
		var drift := b.basis*Vector3(s*_rng.randf_range(1.,4.),_rng.randf_range(5.,9.),4.)
		_add(Kind.CLOUD,p,drift,Vector3(1.,1.,1.43)*(3.45 if strong else 2.79),
			STEAM if strong else Color("4938499b"),.72)
		if strong: _burst(p,5,7.)

func _launch(b: Machine) -> void:
	if b.shooting:
		for i in 2:
			var p := b.rig.muzzle(i)
			_burst(p,14,13.)
			_add(Kind.CLOUD,p,Vector3.ZERO,Vector3.ONE*3.4,HOT,.19)
		_shockwave(b.lock,Machine.Quartz.RADIUS,FUCHSIA)
	elif b.airborne:
		_shockwave(b.position,8.,YELLOW)
		cue.emit("lift_up",b.position,-7.)
	else:
		cue.emit("throttle",b.position,-6.)
		for s: float in [-1.,1.]:
			_burst(b.to_global(Vector3(s*5.,.47,6.2)),9,11.)

func _stop(b: Machine) -> void:
	if _air:
		if b.interrupted: return
		_shockwave(b.position,Machine.SPLASH,ORANGE)
		quake.emit(b.position,.34)
		cue.emit("detonate",b.position,-5.)
	elif _stage!=2:
		var edge := b.to_global(Vector3(0,.27,-8.14))
		_burst(edge,22,15.)
		if b.connected or b.combo==0:
			_shockwave(edge,6.2,FUCHSIA if _stage==3 else YELLOW)
			quake.emit(edge,.2)
			cue.emit("crash",edge,-8.)

func arrive(dt: float, b: Machine, time: float) -> void:
	_vent_in -= dt
	_emit_in -= dt
	if time < 5.7 and _vent_in<=0.:
		_vents(b,time>4.65)
		_vent_in = .11
	if time > .55 and time < 5.4 and _emit_in<=0.:
		for s: float in [-1.,1.]:
			var tread := b.to_global(Vector3(s*5.,.22,7.4))
			var drift := b.basis*Vector3(2.4*s,1.3,3.)
			_add(Kind.CLOUD,tread,drift,Vector3(3.2,1.6,3.8),DUST,.91)
		_emit_in = .08
	if time>=4.65 and time-dt<4.65:
		cue.emit("brake",b.position,-9.)
	tick(dt,b,0.)

func update_machine(dt: float, b: Machine) -> void:
	var striking := b.phase==Machine.Phase.STRIKE
	if b.stage!=_stage:
		_vents(b,true)
		_shockwave(Vector3(b.position.x,0,b.position.z),8.8,FUCHSIA if b.stage==3 else YELLOW)
		cue.emit("mount",b.position,-5.)
		quake.emit(b.position,.13)
	if striking and not _striking:
		_launch(b)
		_previous = b.position
		_ribbons.clear()
		_air = b.airborne
		_beam = b.shooting
	elif not striking and _striking and not _beam and b.stage==_stage and not b.calling:
		_stop(b)
	_striking = striking
	_stage = b.stage
	_emit_in -= dt
	_vent_in -= dt
	_pulse_in -= dt
	if striking and not b.shooting and not b.airborne:
		if b.stage==3: _speed_lines(b)
		if _emit_in<=0.:
			_emit_in = .045
			_scrape(b,b.stage==3)
	if b.overheated or (striking and not b.shooting):
		if _vent_in<=0.:
			_vent_in = .12 if b.overheated else .045
			_vents(b,b.overheated)
	if b.calling and (not _call or _pulse_in<=0.):
		_pulse_in = .54
		var point := b.relay.global_position
		_add(Kind.RING,point,Vector3.UP*10.,Vector3(4.,4.,4.),FUCHSIA,.53)
		cue.emit("selector",point,-9.)
	_call = b.calling
	tick(dt,b,0.)

# Use the same bounded pool as BM-09. The arena advances it once per tick
# even when both machines are present. No trails connecting separate spawns.
func regent(dt: float, guard: Regent) -> void:
	if _regent_id!=guard.get_instance_id():
		_regent_id = guard.get_instance_id()
		_regent_last = guard.position
		_regent_attack = false
		_tread_in = 0.
		if guard.copy: cue.emit("throttle",guard.position,-6.)
	var attacking := guard.phase==guard.Phase.STRIKE
	if attacking and not _regent_attack:
		if guard.shooting:
			for i in 2:
				var tip := guard.to_global(guard.rig.muzzle(i))
				_burst(tip,8,7.)
				_add(Kind.CLOUD,tip,guard.basis.z*2.,Vector3.ONE*1.35,HOT,.15)
		else: cue.emit("throttle",guard.position,-8.)
	elif _regent_attack and not attacking and not guard.shooting:
		var blade := guard.to_global(Vector3(0,.35,4.42))
		_burst(blade,14,9.)
		quake.emit(blade,.13)
		cue.emit("brake",blade,-7.)
	_regent_attack = attacking
	_tread_in -= dt
	if _tread_in>0.: return
	_tread_in = .055
	var travel := _regent_last.distance_to(guard.position)
	if travel>.2 and travel<3.:
		for side: float in [-1.,1.]:
			var offset := guard.basis*Vector3(1.63*side,.091,-2.62)
			var p := guard.position+offset
			_stream(_regent_last+offset,p,.55,Color("2d2429a8"),1.8)
			var drift := guard.basis*Vector3(side*1.45,1.8,-3.6)
			_add(Kind.CLOUD,p,drift,Vector3(1.3,1.05,2.1),DUST,.65)
			if attacking:
				_burst(guard.to_global(Vector3(1.79*side,.19,4.25)),2,6.)
	_regent_last = guard.position

func kuzina(dt: float, cat: Kuzina) -> void:
	if _stage!=cat.stage:
		_stage = cat.stage
		cue.emit("lift_up",cat.position,-6.)
		quake.emit(cat.position,.17)
	_emit_in -= dt
	if _emit_in<=0. and cat.rig.rpm>.3:
		_emit_in = .095
		for rotor in cat.rig.rotors:
			var p := rotor.global_position
			p.y = .14
			var wind := Vector3.RIGHT.rotated(Vector3.UP,_rng.randf_range(0.,TAU))
			var i := cat.rig.rotors.find(rotor)
			if not cat.rig.alive(cat.Part.PORT+i):
				_add(Kind.CLOUD,rotor.global_position,Vector3.UP*4.,Vector3.ONE*2.7,Color("28232bdd"),.96)
				_burst(rotor.global_position,4,5.)
			else:
				var lifting := cat.takeoff>0. and absf(p.x)<16.
				var tint := Color("acd9eeb8") if lifting else DUST
				_add(Kind.CLOUD,p+wind,wind*3.,Vector3(2.6,.64,2.6),tint,.45)
				if lifting:
					for j in 6:
						var spray := wind.rotated(Vector3.UP,j*TAU/6.)
						_add(Kind.CLOUD,p+spray*2.,spray*9.+Vector3.UP,Vector3(1.7,.67,1.7),tint,.44)
				var tip := cat.rig.blades[4*i].to_global(Vector3.BACK*5.)
				_add(Kind.CLOUD,tip,wind,Vector3(1.4,.15,1.4),STEAM,.14)
	if cat.special.move==cat.Move.LAND and cat.altitude<.95:
		_tread_in -= dt
		if _tread_in<=0.:
			_tread_in = .09
			_burst(cat.rig.wheels[1 if cat.bank>0. else 4].global_position-Vector3.UP,7,9.)
	tick(dt,cat,0.)

func taxi(dt: float, cat: Kuzina, travel: float) -> void:
	_tread_in -= dt
	if travel>.035 and _tread_in<=0.:
		_tread_in = .06
		for side: float in [-1.,1.]:
			var p := cat.position+Vector3(side*3.39,.19,-3.22)
			_add(Kind.CLOUD,p,Vector3(side*2.,.88,-4.),Vector3(1.52,.62,2.76),Color("b8daed88"),.55)
	tick(dt,cat,0.)

func reset_trail() -> void:
	_previous = Vector3.INF
	_ribbons.clear()
	_running = false
	_tread_in = 0.

func shustrik(dt: float, cat: Shustrik) -> void:
	if _previous.is_finite() and dt>0.:
		var speed := _previous.distance_to(cat.position)/dt
		if not _running and speed>23.:
			_running = true
			cue.emit("throttle",cat.position,-11.)
		elif _running and speed<9.:
			_running = false
			cue.emit("brake",cat.position,-13.)
		if cat.charge>_cells: cue.emit("selector",cat.position,-14.)
		_cells = cat.charge
		_tread_in -= dt
		if _tread_in<=0.:
			_tread_in = .05
			for i in 2:
				# Store rear tyre contact points, not just the axle centre. The
				# inner and outer tracks have different radii in a drift.
				var p := cat.rig.wheels[1+2*i].global_position
				p.y = .056
				if _ribbons.size()<=i: _ribbons.append(p)
				if speed>7.:
					_stream(_ribbons[i],p,.45,Color("28232baa"),1.93)
					var drift := cat.basis*Vector3(1.69*(2*i-1),1.1,-2.16)
					_add(Kind.CLOUD,p,drift,Vector3(.91,.67,1.56),DUST,.48)
				_ribbons[i] = p
	_previous = cat.position
	tick(dt,cat,0.)
