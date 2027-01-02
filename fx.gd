extends Node3D
## Short-lived arena effects. Simulation is driven only by the active game state.

const Rendering = preload("res://rendering.gd")
const YELLOW := Color("ffce55")
const HOT := Color("fff3c1")
const ORANGE := Color("f46529")
const SHIELD := Color("66dacc")
enum Kind { STREAK, CLOUD, SHARD, TRACK, RING, TRACE }
const BUDGET := [96,72,48,184,5,32]

class Particle:
	var kind: int
	var point: Vector3
	var velocity: Vector3
	var frame: Basis
	var size: Vector3
	var color: Color
	var life: float
	var age := 0.0

var _batches: Array[MultiMesh] = []
var _active: Array[Particle] = []
var _store: Array[Particle] = []
var _remaining: Array[int] = []
var _rng := RandomNumberGenerator.new()
var _last_axle := Vector3.ZERO
var _direction := Vector3.ZERO
var _dust_time := 0.0
var _shield := 0.0

func _ready() -> void:
	_rng.seed = 7139
	_remaining.assign(BUDGET)
	var sphere := SphereMesh.new()
	sphere.radial_segments = 8
	sphere.rings = 4
	var shard := PrismMesh.new()
	shard.size = Vector3.ONE
	var hoop := TorusMesh.new()
	hoop.rings = 48
	hoop.ring_segments = 5
	hoop.inner_radius = .975
	hoop.outer_radius = 1.025
	for k in BUDGET.size():
		var mesh: PrimitiveMesh = [BoxMesh.new(),sphere,shard,BoxMesh.new(),hoop,BoxMesh.new()][k]
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		if k in [Kind.TRACK,Kind.CLOUD,Kind.RING,Kind.TRACE]:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mesh.material = mat
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = BUDGET[k]
		mm.visible_instance_count = 0
		_batches.append(mm)
		var view := MultiMeshInstance3D.new()
		view.multimesh = mm
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(view)

func _add(k: int, point: Vector3, velocity: Vector3, size: Vector3, tint: Color,
		duration: float, frame := Basis.IDENTITY) -> void:
	if _remaining[k]<=0:
		return
	var p: Particle = _store.pop_back() if not _store.is_empty() else Particle.new()
	p.kind = k
	p.point = point
	p.velocity = velocity
	p.size = size
	p.frame = frame
	p.color = tint
	p.life = duration
	p.age = 0
	_active.append(p)
	peak_effects=maxi(peak_effects,_active.size())
	_remaining[k] -= 1

func _burst(center: Vector3, count: int, speed: float) -> void:
	for i in count:
		var theta := TAU*(i+_rng.randf())/count
		var aim := Vector3(cos(theta),_rng.randf_range(-.37,1.3),sin(theta)).normalized()
		var launch := aim*_rng.randf_range(.43,1.0)*speed
		_add(Kind.STREAK,center+aim*.18,launch,Vector3(.048,.048,.53),
			HOT if i%2 else YELLOW,_rng.randf_range(.14,.28),Basis.looking_at(aim))

func collision(point:Vector3) -> void:
	_burst(point,8+Rendering.level*2,7.)
	_add(Kind.CLOUD,point,Vector3.UP*.65,Vector3.ONE*.95,HOT,.12)
	_add(Kind.RING,point,Vector3.ZERO,Vector3.ONE*1.25,ORANGE,.19)

func blast(pos: Vector3) -> void:
	var center := pos + Vector3.UP
	var count := 4 + Rendering.level*2
	_burst(center,count*2,8.5)
	for i in count:
		var dir := Vector3(_rng.randf_range(-1,1),_rng.randf_range(.4,1.15),_rng.randf_range(-1,1))
		_add(Kind.SHARD,center,dir*4.4,Vector3(.21,.12,.28),Color("403b39") if i%2 else ORANGE,
			_rng.randf_range(.38,.72),Basis.from_euler(dir))
		_add(Kind.CLOUD,center+dir*.22,dir*1.7,Vector3.ONE*_rng.randf_range(.95,1.65),
			Color("433e48") if i%2 else Color("85746c"),_rng.randf_range(.54,.91))
	for i in 4:
		_add(Kind.CLOUD,center+Vector3.RIGHT.rotated(Vector3.UP,i*PI*.5)*.37,
			Vector3.UP*1.4,Vector3.ONE*(1.9-i*.24),ORANGE if i%2 else HOT,.205)
	_add(Kind.RING,pos+Vector3.UP*.13,Vector3.ZERO,Vector3(2.4,1.8,2.4),YELLOW,.31)

func gunfire(a:Vector3,b:Vector3,kind:int) -> void:
	var ray:=b-a
	if ray.length_squared()<.001: return
	var dir:=ray.normalized()
	var frame:=Basis.looking_at(dir)
	var radius:float=[.22,.55,.44,.38][kind]
	_add(Kind.CLOUD,a+dir*.14,dir*2.,Vector3(radius,radius,radius*1.65),HOT,.075,frame)
	_burst(a,3+kind,3.)
	if kind!=0:
		_add(Kind.CLOUD,a+dir*.24,Vector3.UP*.8+dir*1.4,Vector3.ONE*radius*1.8,Color("96877780"),.27)
	if kind==3:
		launch_rocket(a,b)
		return
	var count:=6 if kind==2 else 1
	for j in count:
		var path:=ray
		if j>0:
			var theta:=TAU*j/5.+_rng.randf_range(-.25,.25)
			path+=frame*Vector3(cos(theta),sin(theta),0)*ray.length()*_rng.randf_range(.065,.16)
		var width:float=[.039,.078,.026][kind]
		var life:float=[.065,.105,.076][kind]
		var segment:=Basis.looking_at(path.normalized())
		_add(Kind.TRACE,a+path*.5,Vector3.ZERO,Vector3(width,width,path.length()),HOT,life,segment)
		_add(Kind.TRACE,a+path*.5,Vector3.ZERO,Vector3(width*2.7,width*2.7,path.length()),Color("ff942c88"),life*.85,segment)

func strike(origin: Vector3, end: Vector3) -> void:
	var delta := end-origin
	if delta.length_squared()<.02:
		return
	var d := delta.normalized()
	var center := (origin+end)*.5+Vector3.UP
	var frame := Basis.looking_at(d)
	_add(Kind.TRACE,center,Vector3.ZERO,Vector3(.036,.036,delta.length()),HOT,.126,frame)
	_add(Kind.TRACE,center,Vector3.ZERO,Vector3(.096,.096,delta.length()),Color(1,.46,.12,.42),.095,frame)
	_burst(end+Vector3.UP,4+Rendering.level,4.7)

func ability(id: int, pos: Vector3, local:=true) -> void:
	if id==0:
		if local: _shield = 3.0
		_add(Kind.RING,pos+Vector3.UP*.22,Vector3.UP*.58,Vector3(3.2,2,3.2),SHIELD,.36)
	else:
		for i in 2:
			_add(Kind.RING,pos+Vector3.UP*(.15+.46*i),Vector3.ZERO,
				Vector3(13.0-i*2.0,3.4,13.0),HOT if i==0 else YELLOW,.42)
		for j in 18:
			var dir := Vector3.RIGHT.rotated(Vector3.UP,TAU*j/18.0)
			_add(Kind.CLOUD,pos+dir*1.82+Vector3.UP*.27,dir*17,
				Vector3(1.94,.97,1.94),Color("d8af7da3"),.51)

const Yard=preload("res://models/scrapyard.gd")

func _wheels(delta: float, actor: Node3D, speed: float) -> void:
	var axle := actor.global_position + actor.global_basis.z*1.1
	var yard:=actor.get_parent().has_meta("scrapyard")
	axle.y = Yard.height(axle.x,axle.z)+.036 if yard else .036
	var right := actor.global_basis.x
	if _direction.is_zero_approx() or _last_axle.distance_to(axle)>2.0:
		_last_axle = axle
		_direction = right
	if _last_axle.distance_to(axle)>.59:
		for side: int in [-1,1]:
			var a := _last_axle + _direction*(side*1.09)
			var b := axle + right*(side*1.09)
			if yard:
				a=Yard.on_ground(a,.036)
				b=Yard.on_ground(b,.036)
			if a.distance_squared_to(b)>.0001:
				_add(Kind.TRACK,(a+b)*.5,Vector3.ZERO,Vector3(.387,.002,b.distance_to(a)+.045),
					Color("371f154e"),2.4,Basis.looking_at(b-a))
		_last_axle = axle
		_direction = right
	_dust_time -= delta
	if absf(speed)>4 and _dust_time<=0:
		_dust_time = .132 - Rendering.level*.031
		for side: int in [-1,1]:
			var start := axle+right*(1.09*side)
			if yard: start=Yard.on_ground(start,.038)
			var drift := actor.global_basis.z*speed*.185+Vector3.UP*.86+right*side*.769
			_add(Kind.CLOUD,start,drift,Vector3.ONE*_rng.randf_range(.86,1.44),Color("eac28c6b"),.64)

func tick(delta: float, actor: Node3D, speed: float) -> void:
	trail(delta)
	if _active.is_empty() and _shield<=0.0 and absf(speed)<.1:
		return
	_wheels(delta,actor,speed)
	_shield = maxf(0,_shield-delta)
	var counts: Array[int] = [0,0,0,0,0,0]
	for i in range(_active.size()-1,-1,-1):
		var p := _active[i]
		var k := p.kind
		p.age += delta
		if p.age>=p.life:
			_active[i] = _active.back()
			_active.pop_back()
			_store.append(p)
			_remaining[k] += 1
			continue
		var t := p.age/p.life
		p.point += p.velocity*delta
		var tint := p.color
		var scale_factor := p.size
		match k:
			Kind.TRACE:
				# Retract the tail towards the recorded endpoint without overshooting.
				p.point-=p.frame.z*p.size.z*.5*delta/p.life
				scale_factor.z*=1.-t
				tint.a *= 1.-t*t
			Kind.TRACK:
				tint.a *= 1.-t
			Kind.CLOUD:
				tint.a *= 1.-t*t
				scale_factor *= .29+1.04*sqrt(t)
			Kind.RING:
				scale_factor *= Vector3(t,1,t)
				tint.a *= 1.-t*t
			Kind.STREAK:
				scale_factor *= 1.-t
				p.velocity.y -= delta*8
			Kind.SHARD:
				p.velocity.y -= delta*22
				p.frame = p.frame.rotated(Vector3.RIGHT,delta*8)
				scale_factor *= 1.-t*t
				if p.point.y<.08:
					p.point.y = .08
					p.velocity.y *= -.33
		var batch := _batches[k]
		batch.set_instance_transform(counts[k],Transform3D(p.frame.scaled_local(scale_factor),p.point))
		batch.set_instance_color(counts[k],tint)
		counts[k] += 1
	if _shield>0 and counts[Kind.RING]<BUDGET[Kind.RING]:
		var radius := 3.2+.07*sin(_shield*10)
		var ring := _batches[Kind.RING]
		var index := counts[Kind.RING]
		var pos := actor.global_position+Vector3.UP*(.48+.38*sin(_shield*5))
		ring.set_instance_transform(index,Transform3D(Basis.from_scale(Vector3(radius,3,radius)),pos))
		ring.set_instance_color(index,Color(SHIELD,minf(_shield,.72)))
		counts[Kind.RING] += 1
	for k in counts.size():
		_batches[k].visible_instance_count = counts[k]

var peak_effects:=0
var flames:Array[Dictionary]=[]
func launch_rocket(a:Vector3,b:Vector3) -> void:
	if flames.size()<12: flames.append({pos=a,end=b})

func trail(dt:float) -> void:
	for m in flames.duplicate():
		m.pos=m.pos.move_toward(m.end,dt*34.)
		_add(Kind.CLOUD,m.pos,Vector3.UP*.3,Vector3.ONE*.45,Color("71645db9"),.39)
		_add(Kind.CLOUD,m.pos,Vector3.ZERO,Vector3.ONE*.32,ORANGE,.11)
		_add(Kind.STREAK,m.pos,Vector3.ZERO,Vector3.ONE*.22,HOT,.055)
		if m.pos==m.end: flames.erase(m)

func module_launch(a:Vector3,b:Vector3,clip:String) -> void:
	if a.is_equal_approx(b): return
	var dir:=a.direction_to(b)
	var radius:=.82 if clip=="shell100" else (.46 if clip=="atgm" else .28)
	_add(Kind.CLOUD,a+dir*.2,dir*2.,Vector3(radius,radius,radius*1.7),HOT,.095,Basis.looking_at(dir))
	_burst(a,roundi(radius*15.),4.)
	_add(Kind.CLOUD,a,Vector3.UP*.9-dir*.4,Vector3.ONE*radius*1.6,Color("89776992"),.38)
	if clip=="atgm":
		_add(Kind.CLOUD,a-dir*.18,-dir*3.,Vector3.ONE*.83,ORANGE,.18)

# Draw at simulated / replicated positions instead of predicting a straight
# line. The plume is cosmetic and never supplies a hit to the simulation.
func projectiles(rounds:Array[Dictionary]) -> void:
	for m in rounds:
		var kind:int=m.get("kind",0)
		if kind==0: continue
		var dir:Vector3=m.dir
		if dir.is_zero_approx(): continue
		var tip:Vector3=m.pos
		var size:=Vector3(.115,.115,.39) if kind==1 else Vector3(.135,.135,.18)
		if kind==Mortar.SHELL:
			size=Vector3(.25,.25,.58)
			_add(Kind.CLOUD,tip-dir*.24,Vector3.UP*.35,Vector3.ONE*.39,Color("eac690af"),.38)
		if kind==3:
			size=Vector3(.155,.155,.62)
			_add(Kind.CLOUD,tip-dir*.39,Vector3.UP*.45,Vector3.ONE*.45,Color("928a81ba"),.30)
			_add(Kind.CLOUD,tip-dir*.32,Vector3.ZERO,Vector3.ONE*.38,ORANGE,.10)
		_add(Kind.STREAK,tip,dir*.4,size,HOT if kind!=2 else YELLOW,.068,Basis.looking_at(dir,Vector3.RIGHT if absf(dir.y)>.99 else Vector3.UP))

# Ground ribbons follow the same terrain triangles as the vehicle.
const Mortar=preload("res://mortar.gd")
func mortar_markers(body:Node3D,m:Mortar,yard:bool,local:bool) -> void:
	var ready:=SHIELD if local else YELLOW
	_area(body,"AimArea",m.aiming,m.cursor,m.spec.blast,ready if m.valid else Color("fe5345"),yard,not m.valid)
	var danger:=m.phase in [Mortar.Phase.PREPARE,Mortar.Phase.SALVO] or m.warning>0.
	var pulse:=.73+.26*cos(m.warning*17.)
	_area(body,"ImpactArea",danger,m.destination,m.spec.blast,Color(1.,.28,.085,pulse),yard,false)

func _area(body:Node3D,id:String,show_area:bool,point:Vector3,radius:float,tint:Color,yard:bool,dashed:bool) -> void:
	var marker:=body.get_node_or_null(id) as MeshInstance3D
	if not show_area:
		if marker: marker.hide()
		return
	if not marker:
		marker=MeshInstance3D.new()
		marker.name=id
		marker.mesh=ImmediateMesh.new()
		marker.top_level=true
		marker.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat:=StandardMaterial3D.new()
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		mat.vertex_color_use_as_albedo=true
		marker.material_override=mat
		body.add_child(marker)
	marker.show()
	marker.material_override.albedo_color=tint
	if marker.get_meta("point",Vector3.INF)==point and marker.get_meta("dashed",false)==dashed: return
	marker.set_meta("point",point)
	marker.set_meta("dashed",dashed)
	marker.global_position=point
	var mesh:=marker.mesh as ImmediateMesh
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 64:
		var a:=Vector3.RIGHT.rotated(Vector3.UP,TAU*i/64.)
		var b:=Vector3.RIGHT.rotated(Vector3.UP,TAU*(i+1)/64.)
		if not dashed or i%4<2:
			var width:=.52 if i%16 in [0,15] else .15
			mesh.surface_set_color(Color.WHITE)
			for offset:Vector3 in [a*radius,b*radius,b*(radius-width),a*radius,b*(radius-width),a*(radius-width)]:
				mesh.surface_add_vertex(_ground(point,offset,yard))
		mesh.surface_set_color(Color(1.,1.,1.,.13))
		for offset:Vector3 in [Vector3.ZERO,a*radius,b*radius]:
			mesh.surface_add_vertex(_ground(point,offset,yard))
	mesh.surface_end()

static func _ground(point:Vector3,offset:Vector3,yard:bool) -> Vector3:
	if yard: offset.y=Yard.height(point.x+offset.x,point.z+offset.z)-point.y
	return offset+Vector3.UP*.13
