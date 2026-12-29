extends "res://fx.gd"
## Dedicated instance of the game's bounded MultiMesh batches. All points stay
## in world space after emission, including when the BM-09 pivots mid-combo.
const Regent = preload("res://director/regent.gd")
const Machine = preload("res://director/burmalda.gd")
const FUCHSIA := Color("ff276e")
const DUST := Color("dfab71aa")
const STEAM := Color("f5edcea5")
var debris := preload("res://director/debris.gd").new()
var _stage := 1
var shift := 2.
var coronation := -1.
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
signal cue(id: String, point: Vector3, volume: float)
signal quake(point: Vector3, amount: float)

func _ready() -> void:
	super._ready()
	add_child(debris)
	debris.bounce.connect(func(p: Vector3, speed: float):
		_burst(p,9,6.)
		_add(Kind.CLOUD,p,Vector3.UP,Vector3(2.,.8,2.),DUST,.48)
		cue.emit("scrap",p,-16.+minf(8.,speed*.42)))
	debris.smoulder.connect(func(p: Vector3):
		_add(Kind.CLOUD,p,Vector3.UP*3.4,Vector3.ONE*1.7,Color("3b3042c0"),.8)
		_burst(p,2,3.))
	var dust := ShaderMaterial.new()
	dust.shader = preload("res://assets/shaders/director_dust.gdshader")
	var sphere := _batches[Kind.CLOUD].mesh as SphereMesh
	sphere.radial_segments = 14
	sphere.rings = 9
	sphere.material = dust

func tick(dt: float, actor: Node3D, speed: float) -> void:
	debris.advance(dt)
	super.tick(dt,actor,speed)

func damage_part(part: Machine.Modules.Part, point: Vector3) -> void:
	_burst(point,8,7.)
	if part.hp>0: return
	# Shear the mount sideways, away from the newly exposed target.
	var parent := part.mount.get_parent_node_3d()
	var lateral := parent.global_basis.x.normalized()*signf(part.mount.position.x)
	var outward := part.mount.to_global(part.bounds.get_center())-parent.global_position
	outward.y = 0.
	debris.detach(part,(outward.normalized()+lateral*1.6).normalized())
	blast(point)
	quake.emit(point,.19)
	cue.emit("shear",point,-6.)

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
		if _ribbons.size()<=i: _ribbons.append(Vector3.INF)
		if not b.rig.drive.online[i]: continue
		var p := b.rig.drive.jets[i].to_global(Vector3.BACK*3.52)
		if not _ribbons[i].is_finite(): _ribbons[i] = p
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
			if not b.rig.emitters[i].visible: continue
			var p := b.rig.muzzle(i)
			_burst(p,14,13.)
			_add(Kind.CLOUD,p,Vector3.ZERO,Vector3.ONE*3.4,HOT,.19)
		_shockwave(b.lock,Machine.Quartz.RADIUS,FUCHSIA)
	elif b.airborne:
		_shockwave(b.position,8.,YELLOW)
		cue.emit("pounce",b.position,-9.)
	else:
		cue.emit("dash" if b.stage==3 else "ram",b.position,-9.)
		for s: float in [-1.,1.]:
			_burst(b.to_global(Vector3(s*5.,.47,6.2)),9,11.)

func _stop(b: Machine) -> void:
	if _air:
		if b.interrupted: return
		_shockwave(b.position,Machine.SPLASH,ORANGE)
		quake.emit(b.position,.34)
		cue.emit("land",b.position,-8.)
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
		shift = 0.
		_vents(b,true)
		cue.emit("mount",b.position,-5.)
		quake.emit(b.position,.13)
	if shift<1.12: _transform(dt,b)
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
		cue.emit("relay",point,-13.)
	_call = b.calling
	tick(dt,b,0.)

# Use the same bounded pool as BM-09. The arena advances it once per tick
# even when both machines are present. No trails connecting separate spawns.
func regent(dt: float, guard: Regent) -> void:
	if _regent_id!=guard.get_instance_id():
		_regent_id = guard.get_instance_id()
		_regent_last = guard.position
		_regent_attack = false
		coronation = -1.
		_tread_in = 0.
		if guard.copy: cue.emit("throttle",guard.position,-6.)
	if guard.enraged() and coronation<.93: _crown(dt,guard)
	var attacking := guard.phase==guard.Phase.STRIKE
	if attacking and not _regent_attack:
		if guard.shooting:
			if guard.special.move!=Regent.Special.Move.FORT:
				var corridor := guard.special.move==Regent.Special.Move.CORRIDOR
				cue.emit("corridor" if corridor else "salvo",guard.position,-14. if corridor else -9.)
			for i in 2:
				if guard.special.move==Regent.Special.Move.FORT: break
				if not guard.rig.guns[i].visible: continue
				var tip := guard.to_global(guard.rig.muzzle(i))
				_burst(tip,8,7.)
				_add(Kind.CLOUD,tip,guard.basis.z*2.,Vector3.ONE*1.35,HOT,.15)
		else:
			var march := guard.special.move==Regent.Special.Move.MARCH
			cue.emit("march" if march else "plough",guard.position,-10.)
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

# A rupture has a fast incandescent front, slower sooty lobes and hot metal
# thrown clear. All three are simulation particles in the existing batches.
func rupture(point: Vector3, radius: float, accent: Color) -> void:
	_add(Kind.CLOUD,point,Vector3.UP*radius,Vector3.ONE*radius*2.7,HOT,.32)
	_add(Kind.RING,point,Vector3.ZERO,Vector3(radius*3.,6.,radius*3.),accent,.43)
	for i in 12:
		var ray := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/12.)
		var dir := (ray+Vector3.UP*_rng.randf_range(-.24,1.73)).normalized()
		var speed := radius*_rng.randf_range(1.7,3.8)
		var base := point+dir*.19*radius
		_add(Kind.CLOUD,base,dir*speed,Vector3.ONE*radius*(1.15 if i%2 else 1.5),
			ORANGE if i%3 else YELLOW,.42+i*.021)
		_add(Kind.CLOUD,base,(dir+Vector3.UP)*speed*.42,Vector3.ONE*radius*1.53,
			Color("332837ee") if i%2 else Color("664036eb"),1.4+i*.032)
		_add(Kind.SHARD,base,dir*speed*1.62,Vector3(.1,.18,.27)*radius,accent,1.2)
		_add(Kind.STREAK,base,dir*speed*2.3,Vector3(.026,.026,1.4)*radius,
			HOT,.6,Basis.looking_at(dir))
	_burst(point,18,radius*6.)
	cue.emit("mine_blast",point,-9. if radius>3. else -14.)

func shed(part: Machine.Modules.Part, outward: Vector3) -> void:
	if not part.active(): return
	var p := part.mount.to_global(part.bounds.get_center())
	_burst(p,12,10.)
	part.paint(null)
	debris.detach(part,outward.normalized())
	part.mount.hide()
	cue.emit("shear",p,-11.)

func embers(p: Vector3, size: float) -> void:
	var drift := Vector3(_rng.randf_range(-.6,.6),2.,_rng.randf_range(-.6,.6))*size
	_add(Kind.CLOUD,p,drift,Vector3.ONE*size*1.91,Color("3a303ccc"),1.05)
	_add(Kind.CLOUD,p,drift*.7,Vector3.ONE*size,ORANGE,.33)
	_burst(p,3,size*3.)

# Stage changes play in world space alongside the normal attack telegraphs.
func _transform(dt: float, b: Machine) -> void:
	var before := shift
	shift += dt
	for i in 2:
		if b.stage==2:
			# Front then rear hydraulic locks. Only planted paws throw dust.
			var plant := .607+i*.107
			if before>=plant or shift<plant: continue
			for j in 2:
				var p := b.rig.paw(i*2+j)
				if p.y>.4: continue
				_shockwave(p,4.7,YELLOW)
				_burst(p,9,10.)
			cue.emit("land",b.position,-11.)
			quake.emit(b.position,.18)
		elif b.stage==3:
			var start := .43+i*.135
			if before>=start or shift<start or not b.rig.drive.online[i]: continue
			var jet := b.rig.drive.jets[i]
			if not jet.is_visible_in_tree(): continue
			var p := jet.global_position
			var axis := jet.global_basis.z.normalized()
			var frame := Basis(Quaternion(Vector3.UP,axis))
			for j in 2:
				_add(Kind.RING,p,axis*(10.+12.*j),Vector3(4.,3.,4.),FUCHSIA if j else HOT,.47,frame)
			_burst(p,15,12.)
			cue.emit("dash",p,-13.)
			quake.emit(b.position,.11)

func _crown(dt: float, guard: Regent) -> void:
	if coronation<0.:
		coronation = 0.
		cue.emit("mount",guard.position,-7.)
		guard.rig.spring.x -= 1.24
		quake.emit(guard.position,.12)
	var before := coronation
	coronation += dt
	for i in guard.rig.rays.size():
		var snap := .56+absf(i-3)*.089
		if before<snap and coronation>=snap:
			var tip := guard.rig.rays[i].to_global(Vector3.UP*2.35)
			_burst(tip,6,5.)
			if i==3: cue.emit("scrap",tip,-10.)
	if before<.84 and coronation>=.84:
		_shockwave(guard.position,5.5,YELLOW)
		quake.emit(guard.position,.16)

func scorch(machine: Node3D) -> ShaderMaterial:
	var ash := ShaderMaterial.new()
	ash.shader = preload("res://assets/shaders/director_wreck.gdshader")
	for mesh: MeshInstance3D in machine.find_children("*","MeshInstance3D",true,false):
		if mesh.is_visible_in_tree():
			mesh.material_overlay = null
			mesh.material_override = ash
	return ash

func clear_wreck() -> void:
	# A skipped introduction must not replay impacts in the next fight.
	for piece in debris.pieces:
		piece.hide()
		piece.queue_free()
	debris.pieces.clear()
	_store.append_array(_active)
	_active.clear()
	_remaining.assign(BUDGET)
	for batch in _batches: batch.visible_instance_count = 0

# Floor cuts spray back against the direction of travel. On the overhead rails
# the same steel chips fall into the hall. Use the existing bounded batches.
func blade_contact(point: Vector3, travel: Vector3, sliding: bool) -> void:
	var normal := Vector3.DOWN if point.y>10. else Vector3.UP
	var start := point+normal*.09
	var count := (2 if sliding else 6)+Rendering.level*2
	var speed := 19. if sliding else 11.
	var axis := travel if travel.length_squared()>.1 else Vector3.BACK
	for i in count:
		var spread := .52 if sliding else 1.94
		var ray := -axis.rotated(Vector3.UP,_rng.randf_range(-spread,spread))
		var dir := (ray+normal*_rng.randf_range(.13,.94)).normalized()
		var tint := Color("78dfff") if i%3==0 else Color("f0ffff")
		var length := _rng.randf_range(.48,1.93) if sliding else _rng.randf_range(.37,1.12)
		_add(Kind.STREAK,start+dir*length*.35,dir*speed*_rng.randf_range(.56,1.),
			Vector3(.069,.069,length),tint,_rng.randf_range(.17,.39),Basis.looking_at(dir))
	_add(Kind.CLOUD,start,normal*.76,Vector3(1.09,.43,1.09),Color("adf9ffce"),.14)
	if sliding:
		_add(Kind.TRACK,start-axis*1.35,Vector3.ZERO,Vector3(.107,.023,3.8),
			Color("6edaffb2"),.53,Basis.looking_at(axis))
