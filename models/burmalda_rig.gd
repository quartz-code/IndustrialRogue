extends Node3D
## БМ-09. Все размеры в метрах. Нос направлен по −Z, опорная плоскость Y = 0.

const Builder = preload("res://models/mesh_builder.gd")
const Art = preload("res://art.gd")
const GOLD := Color("f4a62a")
const ORANGE := Color("d86428")
const INK := Color("151923")
const TYRE := Color("252932")
const STEEL := Color("697580")
const PALE := Color("f4e7c5")
const PINK := Color("ff2382")
const Hardware = preload("res://models/bm09.glb")

# Bore centre and tip in the local coordinates used by tools/blender/director.py.
const BORE := Vector3(0,.628,0)
const MUZZLE := Vector3(0,.628,-1.589)
const GUN_SCALE := 3.7
var _art: Art
var _hull: MeshInstance3D
var cabin: MeshInstance3D
var _kitten := preload("res://models/burmalda_pilot.gd").new()
var emitters: Array[MeshInstance3D] = []
var _blade: MeshInstance3D
var drive := preload("res://models/bm09_overdrive.gd").new()
var _wheels: Array[MeshInstance3D] = []
var _upper: Array[MeshInstance3D] = []
var _lower: Array[MeshInstance3D] = []
var _feet: Array[MeshInstance3D] = []
var _covers: Array[MeshInstance3D] = []
var _last := -1.0
var _hunt := 0.0
var _spin := 0.0
var _stride := 0.0
var _rage := 0.
var _shock := 0.
var _brace := 0.
var _thrust := 0.
var _last_position := Vector3.INF
var _yaw := 0.
var _twist := 0.
var _wheel_turn := 0.
var _stroke := 0.
var _heat := 0.
var _kick := Vector2.ZERO
var _roll := 0.
var _roll_speed := 0.

func discharge(i: int, strength: float) -> void:
	_kick[i] = strength
	_roll_speed += strength*(.91 if i else -.91)

func stagger(index: int) -> void:
	_roll_speed += 2.4 if index%2 else -2.4

func _part(parent: Node3D, mesh: ArrayMesh, label: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.name = label
	parent.add_child(node)
	_art.surface(node, Color.WHITE, "crawler")
	return node

func build(art: Art) -> void:
	if _hull: return
	_art = art
	_hull = _part(self, _body(), "Chassis")
	_blade = _part(_hull, _plough(), "Blade")
	_hull.add_child(drive)
	drive.build(art)
	cabin = _part(_hull,_cab(), "Capsule")
	_pilot()
	var cover := Builder.new()
	cover.plate(Vector3.ZERO,Vector3(2.07,1.58,.18),TYRE,.08)
	for i in [-1,0,1]:
		cover.plate(Vector3(0,.39*i,-.11),Vector3(1.74,.22,.11),STEEL,.045)
	var lid := cover.bake()
	for i in 2:
		var shutter := _part(_hull,lid,"Shutter%d" % i)
		shutter.position = Vector3(2.35 if i else -2.35,-.84,-7.95)
		_covers.append(shutter)
	var wheel := _wheel()
	var paw := _paw()
	var arm := _piston(true)
	var leg := _piston(false)
	for i in 8:
		_wheels.append(_part(self, wheel, "Wheel%d" % i))
	for i in 4:
		_upper.append(_part(self, arm, "Arm%d" % i))
		_lower.append(_part(self, leg, "Rod%d" % i))
		_feet.append(_part(self, paw, "Paw%d" % i))
	pose(1, 0., 0.)
	_last = -1.

func _body() -> ArrayMesh:
	var b := Builder.new()
	b.plate(Vector3(0,-1.1,0), Vector3(9.2,4.5,14), INK,.66)
	b.plate(Vector3(0,1.1,.4), Vector3(10,2.4,11.8), TYRE,.56)
	b.plate(Vector3(0,1.4,.4), Vector3(10.5,.32,11), PINK,.09)
	b.plate(Vector3(0,2.2,1.6), Vector3(10,1.2,9), GOLD,.32)
	b.plate(Vector3(0,1,-6.8), Vector3(8.6,1.4,1.7), STEEL,.22)
	b.plate(Vector3(0,.92,-7.55), Vector3(7.6,1.32,.42), PALE,.13)
	b.plate(Vector3(0,2,-6.45), Vector3(6.7,.74,1.74), INK,.18)
	for s: float in [-1.,1.]:
		for i in 2:
			b.rod(Vector3(s*(3.28-i*.38),.92,-7.76),Vector3(s*(3.28-i*.38),.92,-7.87),.12,STEEL,6)
	for i in [-1,0,1]:
		var p := Vector3(i*2.35,-.84,-7.2)
		b.plate(p,Vector3(2.26,1.88,.75),STEEL,.13)
		b.plate(p+Vector3.FORWARD*.35,Vector3(2,1.54,.35),INK,.1)
		for j in [-1,0,1]:
			b.plate(p+Vector3(.55*j,0,-.55),Vector3(.39,1.12,.28),PINK,.12)
		b.plate(Vector3(i*1.1,2.12,-7.32),Vector3(.8,.33,.13),GOLD)
	for s: float in [-1.,1.]:
		# Recessed guards, lift rails and grouped vents.
		b.plate(Vector3(s*5.12,.16,0),Vector3(1.65,1.82,10.48),TYRE,.22)
		for j in 3:
			var vent := Vector3(s*5.96,.21,j*3.48-3.46)
			b.plate(vent,Vector3(.32,1.33,3.19),GOLD,.11)
			for k in [-1,0,1]:
				b.plate(vent+Vector3(s*.15,0,k*.73),Vector3(.15,.83,.3),INK,.05,Vector3(.29,0,0))
		for z in [-1.6,1.1,3.8,5.7]:
			var rail := Vector3(s*4.72,2.77,z)
			b.rod(rail,rail+Vector3.UP*.94,.096,GOLD,6)
		b.rod(Vector3(s*4.72,3.71,-1.6),Vector3(s*4.72,3.71,5.7),.12,GOLD,6)
		b.plate(Vector3(s*4.8,-1.15,.4),Vector3(2.3,1.2,13),ORANGE,.26)
		b.plate(Vector3(s*4.8,-1.9,.4),Vector3(2.54,.48,13.2),TYRE,.14)
		b.plate(Vector3(s*2.65,-2.83,-7.1),Vector3(2.65,1.24,.84),GOLD,.21)
		for j in [-1,0,1]:
			b.plate(Vector3(s*2.65+j*.76,-2.8,-7.53),Vector3(.67,.6,.23),Color.WHITE,.05)
		# Braced shoulder mount and geared swivel for the E-40.
		var axis := Vector3(s*6.12,3.54,-4.7)
		b.plate(Vector3(s*4.95,2.21,-3.95),Vector3(4.86,1.77,5.17),INK,.39)
		b.plate(Vector3(s*5.42,2.87,-4.72),Vector3(4.7,.9,4.59),GOLD,.29)
		b.rod(axis-Vector3.UP*.31,axis+Vector3.UP*.36,1.8,TYRE,16)
		b.rod(axis+Vector3.UP*.28,axis+Vector3.UP*.48,1.54,STEEL,16)
		for j in 5:
			b.plate(Vector3(s*(4.4+j*.61),2.89,-7.02),Vector3(.31,.54,.11),INK,.03,Vector3(0,0,s*.37))
		for z in [-6.,-3.6]:
			b.rod(Vector3(s*4.45,.65,z),Vector3(s*7.32,2.81,z),.37,STEEL,8)
		b.plate(Vector3(s*4.2,-.25,7),Vector3(1.7,1.32,.47),ORANGE,.18)
		b.plate(Vector3(s*4.2,-.25,7.3),Vector3(1.54,1.14,.28),INK,.09)
		for j in [-1,1]:
			b.plate(Vector3(s*3.2+j*.35,-.25,7.47),Vector3(.48,.88,.17),Color("e84c42"),.065)
		b.plate(Vector3(s*3.02,1.96,6.65),Vector3(3.22,.81,1.32),GOLD,.14)
		b.plate(Vector3(s*3.02,1.96,7.32),Vector3(2.88,.59,.22),TYRE,.07)
		for j in [-1,0,1]:
			b.plate(Vector3(s*3.02+j*.88,1.96,7.45),Vector3(.44,.55,.09),GOLD,.024,Vector3(0,0,.4))
		for i in 6:
			b.plate(Vector3(s*2.6,-2.3+i*.3,7.17),Vector3(2.3,.14,.18),STEEL,.04)
	for i in [-1,0,1]:
		b.plate(Vector3(i*2.35,-.85,7.06),Vector3(2.23,1.95,.49),STEEL,.14)
		b.plate(Vector3(i*2.35,-.85,7.31),Vector3(2,1.66,.35),INK,.08)
		for j in [-1,0,1]:
			b.plate(Vector3(i*2.35,-.85+j*.43,7.57),Vector3(1.7,.22,.21),STEEL,.06)
	return b.bake()

const CAB_CENTER := Vector3(0,4.73,-4.63)

func _cab() -> ArrayMesh:
	var b := Builder.new()
	# Armoured circular window and recessed seat.
	var centre := CAB_CENTER
	b.rod(centre+Vector3.BACK*3.5,centre,3.98,TYRE,24)
	b.rod(centre,centre+Vector3.FORWARD*.28,3.86,GOLD,24)
	b.rod(centre,centre+Vector3.FORWARD*.32,3.55,INK,24)
	for i in 24:
		var a := TAU*i/24.
		var dir := Vector3(sin(a),cos(a),0)
		var rim := centre+dir*3.79+Vector3.FORWARD*.43
		b.plate(rim,Vector3(.88,.42,.41),GOLD if i%3 else STEEL,.08,Vector3(0,0,-a))
		b.rod(rim,rim+Vector3.FORWARD*.27,.112,INK,6)
		if i in [0,1,23]:
			b.plate(rim+dir*.48,Vector3(.6,1.62 if i==0 else 1.1,.52),GOLD,.16,Vector3(0,0,-a))
			b.plate(rim+dir*.49+Vector3.FORWARD*.27,Vector3(.27,.64,.1),PINK,.04,Vector3(0,0,-a))
	b.plate(centre+Vector3.FORWARD*.53,Vector3(4.5,4.72,.44),Color("8b254e"),.18)
	b.plate(centre+Vector3.FORWARD*.75,Vector3(4.13,4.38,.35),TYRE,.16)
	return b.bake()

func _plough() -> ArrayMesh:
	var b := Builder.new()
	b.plate(Vector3.ZERO,Vector3(10.3,3.3,.77),GOLD,.18)
	for i in range(-2,3):
		b.plate(Vector3(i*1.91,0,-.39),Vector3(.91,3.3,.07),INK,.02,Vector3(0,0,-.43))
	b.plate(Vector3(0,1.58,-.21),Vector3(10.57,.34,.86),TYRE,.1)
	for side: float in [-1.,1.]:
		b.plate(Vector3(side*5.02,0,-.29),Vector3(.56,3.53,.91),STEEL,.1)
		for j in [-1,0,1]:
			var pos := Vector3(side*5.02,j*1.14,-.72)
			b.rod(pos,pos+Vector3.FORWARD*.11,.15,INK,6)
		b.plate(Vector3(side*.93,.06,-.49),Vector3(2.83,.48,.17),STEEL,.06,Vector3(0,0,side*.54))
	b.rod(Vector3(0,0,-.4),Vector3(0,0,-.72),1.15,INK,6)
	for side: float in [-1.,1.]:
		b.plate(Vector3(side*.3,.06,-.78),Vector3(.34,1.39,.21),GOLD,.045,Vector3(0,0,-side*.49))
	b.plate(Vector3(0,-1.49,-.25),Vector3(10.6,.53,.88),STEEL,.09)
	for i in range(-3,4):
		b.plate(Vector3(i*1.59,-1.31,-.67),Vector3(.62,.97,.29),PALE,.06)
	return b.bake()

func _wheel() -> ArrayMesh:
	var b := Builder.new()
	b.rod(Vector3.LEFT*1.05,Vector3.RIGHT*1.05,1.82,INK,20)
	for i in 16:
		var angle := TAU*i/16.
		b.plate(Vector3(0,cos(angle),sin(angle))*1.82,Vector3(2.21,.34,.64),TYRE,.08,Vector3(angle,0,0))
	b.rod(Vector3.RIGHT,Vector3.RIGHT*1.15,1.16,GOLD,16)
	b.rod(Vector3.RIGHT*1.14,Vector3.RIGHT*1.2,.87,TYRE,12)
	for i in 8:
		var edge := Vector3(0,cos(i*PI/4.),sin(i*PI/4.))
		b.rod(edge*.74+Vector3.RIGHT*1.19,edge*.74+Vector3.RIGHT*1.31,.09,PALE,6)
	b.rod(Vector3.RIGHT*1.19,Vector3.RIGHT*1.34,.6,ORANGE,8)
	return b.bake()

func _piston(upper: bool) -> ArrayMesh:
	var b := Builder.new()
	b.rod(Vector3.ZERO,Vector3.UP,.61,STEEL,10)
	b.rod(Vector3.ZERO,Vector3.UP*.43,.89,TYRE,8)
	b.rod(Vector3.UP*.38,Vector3.UP*.51,.96,GOLD,8)
	if upper:
		b.plate(Vector3.UP*.25,Vector3(2.16,.48,2.22),GOLD,.2)
		b.plate(Vector3(0,.25,-1.08),Vector3(1.17,.37,.25),ORANGE,.08)
	else:
		b.rod(Vector3.UP*.74,Vector3.UP*.99,.88,GOLD,8)
	return b.bake()

func _paw() -> ArrayMesh:
	var b := Builder.new()
	b.plate(Vector3(0,.35,-.26),Vector3(2.62,.7,2.7),INK,.17)
	b.plate(Vector3(0,1.13,0),Vector3(2.89,1.44,2.4),TYRE,.34)
	b.plate(Vector3(0,1.76,.18),Vector3(2.63,.65,1.87),GOLD,.24)
	for i in [-1,0,1]:
		var joint := Vector3(i*.93,1.18,-.9)
		var knuckle := joint+Vector3(i*.09,-.36,-1.1)
		b.rod(joint,knuckle,.5,STEEL,7,.4)
		b.rod(knuckle,knuckle+Vector3(0,-.79,-.67),.4,PALE,7,.06)
	return b.bake()

func _pilot() -> void:
	cabin.add_child(_kitten)
	_kitten.build(_art)
	var parts := Hardware.instantiate()
	var stacks := parts.get_node("Stacks") as MeshInstance3D
	var gun := parts.get_node("Quartz") as MeshInstance3D
	for part in [gun,stacks]:
		for i in part.mesh.get_surface_count():
			part.mesh.surface_get_material(i).vertex_color_use_as_albedo = true
		part.owner = null
		parts.remove_child(part)
		_hull.add_child(part)
	parts.free()
	stacks.scale = Vector3(2.82,2.93,2.52)
	stacks.position = Vector3(0,-2.53,-2.3)
	var second := gun.duplicate() as MeshInstance3D
	_hull.add_child(second)
	emitters.assign([gun,second])
	for i in 2:
		emitters[i].position = Vector3(6.12 if i else -6.12,4.03,-4.7)
		emitters[i].scale = Vector3.ONE*GUN_SCALE
	# The convex shield frames a magnified view of the pilot.
	var dome := MeshInstance3D.new()
	dome.name = "Canopy"
	var sphere := SphereMesh.new()
	sphere.radial_segments = 32
	sphere.rings = 16
	dome.mesh = sphere
	dome.scale = Vector3.ONE*7.23
	dome.position = Vector3(0,4.73,-4.88)
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glass := ShaderMaterial.new()
	glass.shader = Shader.new()
	glass.shader.code = """
shader_type spatial;
render_mode unshaded, shadows_disabled;
void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.8);
	float glint = smoothstep(0.94, 0.99, dot(NORMAL, normalize(vec3(0.7,0.66,0.6))));
	ALBEDO = mix(vec3(0.45,0.63,0.76), vec3(1.0),glint);
	ALPHA = 0.06 + 0.6 * edge + 0.42 * glint;
}
"""
	dome.material_override = glass
	cabin.add_child(dome)
	var serial := _art.sign3(_hull,Vector3(0,.92,-7.79),"БМ  /  09",INK,.020)
	serial.rotation.y = PI
	serial.outline_size = 0

func muzzle(index: int) -> Vector3:
	return emitters[index].to_global(MUZZLE)

# Called once after pose. Turn both cradles about their bore, not the mesh base.
func aim_guns(point: Vector3, weight: float, recoil: float) -> void:
	var local := _hull.to_local(point)
	for i in 2:
		var gun := emitters[i]
		var pivot := gun.transform * BORE
		var aim := Basis.looking_at(local-pivot)
		gun.basis = gun.basis.orthonormalized().slerp(aim,weight).scaled(Vector3.ONE*GUN_SCALE)
		gun.position = pivot - gun.basis * BORE + gun.basis.z.normalized() * (recoil+_kick[i])

func _span(link: Node3D, a: Vector3, b: Vector3) -> void:
	var axis := b-a
	link.position = a
	link.basis = Basis(Quaternion(Vector3.UP,axis.normalized())).scaled_local(Vector3(1,axis.length(),1))

func compress() -> void:
	_shock = 1.

func pose(stage: int, gait: float, time: float, charge := 0., flight := -1., hot := false) -> void:
	var dt := clampf(time-_last,0.,.1) if _last>=0. else 0.
	_last = time
	_kick *= exp(-dt*11.)
	# Damped roll about the longitudinal axis. Mount impulses and unequal
	# thrust move the chassis without changing the predicted attack lane.
	var bias := .093*(int(drive.online[0])-int(drive.online[1]))*_thrust
	_roll_speed += (bias-_roll)*147.*dt
	_roll_speed *= exp(-dt*8.)
	_roll = clampf(_roll+_roll_speed*dt,-.19,.19)
	var distance := 0.
	var yaw := global_rotation.y
	var delta_yaw := 0.
	if _last_position.is_finite() and dt > 0.:
		distance = clampf((_last_position-global_position).dot(global_basis.z),-65.*dt,65.*dt)
		delta_yaw = angle_difference(_yaw,yaw)
	_last_position = global_position
	_yaw = yaw
	_twist = lerpf(_twist,clampf(delta_yaw/maxf(.001,dt*5.),-1.,1.),1.-exp(-dt*13.))
	_hunt = move_toward(_hunt,1. if stage>=2 else 0.,dt*1.12)
	_rage = move_toward(_rage,1. if stage==3 else 0.,dt*1.26)
	_brace = move_toward(_brace,charge,dt*6.8)
	_thrust = move_toward(_thrust,gait,dt*10.)
	_heat = move_toward(_heat,1. if hot else 0.,dt*5.)
	_shock = maxf(0.,_shock-dt*1.93)
	var rebound := sin((1.-_shock)*TAU)*_shock
	var hunt := smoothstep(.12,1.,_hunt)
	var rage := smoothstep(0.,1.,_rage)
	var leap := sin(PI*maxf(0.,flight))
	var brace := smoothstep(.04,1.,_brace)
	var reach := sin(PI*clampf((flight-.42)/.58,0.,1.))
	# Rotate tyres by distance, including opposing wheel travel in a pivot.
	_spin = fmod(_spin-distance*(1.-hunt)/1.98,TAU)
	_wheel_turn = fmod(_wheel_turn-delta_yaw*2.52*(1.-hunt),TAU)
	_stride = fposmod(_stride+(absf(distance)+absf(delta_yaw)*6.66)/12.6,1.)
	_stroke = move_toward(_stroke,clampf((absf(distance)+absf(delta_yaw)*6.66)/maxf(.001,dt*18.),0.,1.),dt*10.)
	var gallop := sin(_stride*TAU)*rage*_stroke
	# Load the rear springs, release into the leap, then damp the landing.
	var sink := lerpf(.29,1.95, hunt)*brace + lerpf(.46,1.68,hunt)*rebound
	var unfurl := sin(PI*_hunt)
	var spool := sin(PI*_rage)
	var rise := 1.15*unfurl + .36*gallop + .25*leap-.97*spool
	_hull.position = Vector3(0,7.24+.95*hunt-.74*rage+rise-sink+.075*sin(time*2.7),.56*brace-.44*_thrust)
	_hull.rotation = Vector3(-.053*brace-.084*rage-.097*rebound+.24*leap-.28*reach+.057*gallop,
		-.085*_twist,.117*_twist+.036*gallop+_roll)
	_hull.rotation.x += .157*unfurl-.135*spool
	_hull.rotation.z += .092*spool*sin(_rage*TAU)
	_kitten.pose(time,stage,_thrust)
	_kitten.rotation.x = -.019*brace+.024*rebound
	_kitten.rotation.z = -.026*_twist-.42*_roll
	for i in 2:
		var cover := _covers[i]
		var close := (hunt if i==0 else rage)*(1.-_heat)
		cover.visible = close>.001
		cover.position.y = .79-1.63*close
		cover.rotation.x = -(1.-close)*1.32
		var gun := emitters[i]
		var side := 1. if i else -1.
		gun.position = Vector3(6.12*side,4.03+.36*hunt,-4.7)
		gun.rotation = Vector3(-.11-.08*hunt+.18*rage+.17*leap+.11*brace+sin(time*2.+i)*.024,
			side*(.065+hunt*.1+.18*rage),side*(.21*rage+.12*brace))
	var fold := smoothstep(0.,.62,_hunt)
	_blade.position = Vector3(0,-4.78-.05*brace+fold*2.11,-7.64+fold*2.75)
	_blade.rotation.x = .55-.42*brace+fold*1.01
	drive.pose(time,smoothstep(.04,.97,_hunt),rage,brace,_thrust,_twist)
	for i in 8:
		var side := 1. if i%2 else -1.
		var axle := i>>1
		var lift := smoothstep(.24+axle*.084,.74+axle*.084,_hunt)
		var z := float(axle)*4.08-6.12
		var wheel := _wheels[i]
		wheel.position = Vector3(side*(4.97+lift*.82+sin(PI*lift)*1.72),lerpf(2.,_hull.position.y+1.91,lift),z)
		var swivel := -.31*_twist*signf(z)*(1.-lift)
		wheel.basis = Basis(Vector3.UP,swivel)*Basis(Vector3.RIGHT,_spin+side*_wheel_turn)*Basis(Vector3.UP,PI if side < 0. else 0.)
	for i in 4:
		_leg(i,time,brace,leap,reach,rage)

func paw(i: int) -> Vector3:
	return _feet[i].global_position

func _leg(i: int, time: float, brace: float, leap: float, reach: float, rage: float) -> void:
	var side := 1. if i%2 else -1.
	var front := i<2
	var end := -1. if front else 1.
	var root := _hull.transform*Vector3(side*4.86,.8,4.35*end)
	var deploy := smoothstep(.02 if front else .17,.68 if front else .8,_hunt)
	var folded := Vector3(side*7.26,3.88+sin(time*2.+side)*.27+brace*.7,-8.25-brace*.81) if front else Vector3(side*3.1,4.8,4.5)
	# Opposite feet have a half-cycle offset. The planted half travels back
	# exactly as fast as the chassis moves forward, then the toes clear the road.
	var cycle := fposmod(_stride+(.5 if i in [0,3] else 0.),1.)
	var swing := sin(PI*clampf((cycle-.5)*2.,0.,1.))
	var stride := _stroke*(1.-leap)*rage
	var slide := (.25-absf(cycle-.5))*12.6
	var spread := sin(PI*deploy)*1.96+rage*.76+brace*.52
	var foot := Vector3(side*(6.66+spread),swing*2.3*stride,end*(7.66+brace*.76)+stride*slide)
	foot.y += leap*(3.28 if front else 2.26)
	foot.z += (leap*2.78-reach*3.23) if front else leap*2.31
	foot = folded.lerp(foot,deploy)
	var joint := root.lerp(foot+Vector3.UP,.48)
	joint += Vector3(side*(1.14+brace*.76+leap*.66),.48+brace*.48,end*(2.22+brace*.84))
	if front: joint.z += 3.78*deploy
	_feet[i].position = foot
	_feet[i].rotation = Vector3(-.43*leap+.38*reach+.25*swing*stride,-side*(.11+.12*brace),0.)
	_span(_upper[i],root,joint)
	_span(_lower[i],joint,_feet[i].transform*(Vector3.UP*1.65))

func wreck(stage: int, clock: float, elapsed: float, collapse: float) -> void:
	pose(stage,0.,clock)
	_kitten.eject(elapsed)
	_hull.material_overlay = null
	if collapse<=0.: return
	# The actuators buckle, while the feet stay on the ground.
	_hull.position.y -= (2.96 if stage>1 else 1.92)*collapse
	_hull.rotation += Vector3(-.14,.08,.17)*collapse
	_blade.rotation.x += .44*collapse
	drive.rotation.x = .87*collapse
	drive.rotation.z = .78*collapse
	_hull.rotation.z += .14*collapse
	_hull.rotation.y += .16*collapse
	for i in 4: _leg(i,clock,0.,0.,0.,_rage)
