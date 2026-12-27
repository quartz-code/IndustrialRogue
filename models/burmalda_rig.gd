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
const FUR := Color("686369")

var _art: Art
var _hull: MeshInstance3D
var _head: MeshInstance3D
var _eyes: MeshInstance3D
var _blade: MeshInstance3D
var _tail: MeshInstance3D
var _wheels: Array[MeshInstance3D] = []
var _upper: Array[MeshInstance3D] = []
var _lower: Array[MeshInstance3D] = []
var _feet: Array[MeshInstance3D] = []
var _covers: Array[MeshInstance3D] = []
var _last := -1.0
var _hunt := 0.0
var _spin := 0.0
var _stride := 0.0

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
	_tail = _part(_hull, _stinger(), "Tail")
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
		var rack := Vector3(s*4.8,5.25,-3.3)
		b.plate(Vector3(s*4.06,3.54,-2.16),Vector3(1.69,2.16,2.67),STEEL,.22)
		b.plate(rack,Vector3(3.2,2.62,5.6),TYRE,.44)
		b.plate(rack+Vector3.FORWARD*2.55,Vector3(3.16,2.58,.75),GOLD,.25)
		b.plate(rack+Vector3.FORWARD*2.9,Vector3(2.8,2.16,.25),INK,.1)
		for x in [-1,0,1]:
			for y in [-.5,.5]:
				var p := rack+Vector3(x*.89,y,-3)
				b.rod(p,p+Vector3.FORWARD*.32,.37,PINK,10,.26)
		var stack := Vector3(s*3.35,2.6,3)
		b.rod(stack,stack+Vector3.UP*4.7,.55,TYRE,10)
		b.rod(stack,stack+Vector3.UP*3.2,.72,STEEL,10)
		b.rod(stack+Vector3.UP*4.6,stack+Vector3(0,4.98,1),.59,INK,10)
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
	# Armoured circular window and recessed seat.
	var centre := Vector3(0,4.73,-4.63)
	b.rod(centre+Vector3.BACK*3.5,centre,3.98,TYRE,24)
	b.rod(centre,centre+Vector3.FORWARD*.28,3.86,GOLD,24)
	b.rod(centre,centre+Vector3.FORWARD*.32,3.55,INK,24)
	b.plate(centre+Vector3.FORWARD*.53,Vector3(4.5,4.72,.44),Color("8b254e"),.18)
	b.plate(centre+Vector3.FORWARD*.75,Vector3(4.13,4.38,.35),TYRE,.16)
	return b.bake()

func _plough() -> ArrayMesh:
	var b := Builder.new()
	b.plate(Vector3.ZERO,Vector3(10.3,3.3,.77),GOLD,.18)
	for i in range(-2,3):
		b.plate(Vector3(i*1.91,0,-.39),Vector3(.91,3.3,.07),INK,.02,Vector3(0,0,-.43))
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

func _stinger() -> ArrayMesh:
	var b := Builder.new()
	var prev := Vector3.ZERO
	for i in 12:
		var angle := .24*i+.16
		var p := prev+Vector3(.46,sin(angle),cos(angle))*1.11
		b.rod(prev,p,.69,TYRE,8)
		b.rod(prev,prev.lerp(p,.24),.76,GOLD,8)
		prev = p
	for s: float in [-1.,1.]:
		var prong := prev+Vector3(.54*s,.3,-1.2)
		b.rod(prev,prong,.45,STEEL,7,.33)
		b.rod(prong,prong+Vector3(0,-.28,-1),.33,PINK,7,.04)
	return b.bake()

# Low-poly ellipsoids share a single draw call per moving part of the pilot.
func _oval(b: Builder, p: Vector3, r: Vector3, color: Color, n := 12) -> void:
	var rings := int(n/2)
	for j in rings:
		var low := PI*(float(j)/rings-.5)
		var high := low+PI/rings
		var a := Vector3.RIGHT
		for i in n:
			var t := TAU*(i+1)/n
			var c := Vector3(cos(t),0,sin(t))
			b.quad(p+r*(a*cos(low)+Vector3.UP*sin(low)),p+r*(a*cos(high)+Vector3.UP*sin(high)),
				p+r*(c*cos(high)+Vector3.UP*sin(high)),p+r*(c*cos(low)+Vector3.UP*sin(low)), color)
			a = c

func _pilot() -> void:
	var b := Builder.new()
	_oval(b,Vector3(0,3.54,-6),Vector3(1.38,1.58,1.01),FUR)
	b.rod(Vector3(0,3.69,-6),Vector3(0,4.07,-6),1.25,PINK,16)
	_oval(b,Vector3(0,3.77,-7.21),Vector3(.28,.29,.12),GOLD)
	for s: float in [-1.,1.]:
		_oval(b,Vector3(s*.97,2.52,-6.99),Vector3(.52,.38,.56),Color.WHITE)
		for j in [-1,0,1]:
			_oval(b,Vector3(s*.97+j*.24,2.43,-7.42),Vector3(.16,.19,.16),PALE,8)
	_part(_hull,b.bake(),"Pilot")
	b = Builder.new()
	_oval(b,Vector3.ZERO,Vector3(1.57,1.27,1.22),FUR,20)
	for s: float in [-1.,1.]:
		var apex := Vector3(s*1.52,1.95,-.22)
		var a := Vector3(s*.35,.88,-.65)
		var c := Vector3(s*1.45,.29,-.48)
		var rear := Vector3(s*.99,.69,.65)
		b.face(a,apex,c,FUR)
		b.face(a,c,apex,FUR)
		b.face(rear,apex,a,FUR)
		b.face(rear,a,apex,FUR)
		b.face(rear,c,apex,FUR)
		b.face(rear,apex,c,FUR)
		var inner := apex.lerp((a+c)*.5,.24)+Vector3.FORWARD*.05
		var base := a.lerp(c,.24)+Vector3.FORWARD*.06
		var edge := a.lerp(c,.85)+Vector3.FORWARD*.06
		b.face(base,inner,edge,Color("d38186"))
		b.face(base,edge,inner,Color("d38186"))
		_oval(b,Vector3(s*.33,-.46,-1.03),Vector3(.45,.32,.28),Color("bab2a6"))
		for j in 3:
			b.rod(Vector3(s*.63,-.43-j*.07,-1.14),Vector3(s*1.91,-.33-j*.23,-1.11),.021,PALE,4,.008)
		b.rod(Vector3(s*.34,1.15,-.45),Vector3(s*.22,.67,-1.05),.11,Color("474245"),5,.018)
	_oval(b,Vector3(0,-.32,-1.34),Vector3(.22,.15,.13),INK)
	_head = _part(_hull,b.bake(),"Burmalda")
	_head.position = Vector3(0,5.08,-6.25)
	b = Builder.new()
	for s: float in [-1.,1.]:
		var eye := Vector3(s*.68,0,-1.05)
		_oval(b,eye,Vector3(.395,.432,.205),Color("c49b58"))
		_oval(b,eye+Vector3.FORWARD*.096,Vector3(.317,.375,.145),Color("131217"))
		_oval(b,eye+Vector3(.105,.18,-.21),Vector3.ONE*.102,Color.WHITE,8)
	_eyes = _part(_head,b.bake(),"Eyes")
	_eyes.position.y = .055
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
	_hull.add_child(dome)
	var serial := _art.sign3(_hull,Vector3(0,.92,-7.79),"БМ  /  09",INK,.020)
	serial.rotation.y = PI
	serial.outline_size = 0

func _span(link: Node3D, a: Vector3, b: Vector3) -> void:
	var axis := b-a
	link.position = a
	link.basis = Basis(Quaternion(Vector3.UP,axis.normalized())).scaled_local(Vector3(1,axis.length(),1))

func pose(stage: int, gait: float, time: float) -> void:
	var dt := clampf(time-_last,0.,.1)
	var target := 1. if stage >= 2 else 0.
	_hunt = target if _last < 0. else move_toward(_hunt,target,dt*1.65)
	_last = time
	var t := smoothstep(0.,1.,_hunt)
	_stride += dt*lerpf(3.,9. if stage == 3 else 6.,gait)
	var pulse := _stride
	for i in _covers.size():
		_covers[i].visible = stage >= i+2
	var bounce := sin(time*2.7)*.07+gait*t*cos(pulse*2.)*.17
	_hull.position.y = 7.24+bounce+t*.45
	_head.rotation = Vector3(-.25+sin(time*2.)*.045,.17*sin(time*1.42),.095*sin(time*1.85))
	_eyes.scale.y = maxf(.08,smoothstep(0.,.13,absf(fposmod(time,3.7)-3.4)))
	_blade.position = Vector3(0,-5.27+t*2.55,-7.64+t*2.57)
	_blade.scale = Vector3(1.-t*.35,1.-t*.82,1.)
	_blade.rotation.x = .37+.65*t
	_tail.position = Vector3(0,-.9,5.9)
	_tail.visible = t>.01
	_tail.scale = Vector3.ONE*maxf(t,.01)
	_tail.rotation = Vector3(-.05,.17*sin(time*2.),-.1+.09*sin(time*1.63))
	_spin = fmod(_spin-dt*gait*6.*(1.-t), TAU)
	for i in 8:
		var side := 1. if i%2 else -1.
		var z := float(i>>1)*4.08-6.12
		var wheel := _wheels[i]
		wheel.position = Vector3(side*(4.97+t*.82),lerpf(2.,_hull.position.y+1.91,t),z)
		wheel.basis = Basis(Vector3.RIGHT,_spin)*Basis(Vector3.UP,PI if side < 0. else 0.)
	for i in 4:
		var side := 1. if i%2 else -1.
		var front := i<2
		var end := -1. if front else 1.
		var step := pulse+PI if i in [0,3] else pulse
		var root := _hull.position+Vector3(side*4.86,.8,4.35*end)
		var foot := Vector3(side*6.66,maxf(sin(step),0.)*gait*1.26,end*7.66+cos(step)*gait*1.6)
		var folded := Vector3(side*7.26,3.88+sin(time*2.+side)*.27,-8.25) if front else Vector3(side*3.1,4.8,4.5)
		foot = folded.lerp(foot,t)
		var joint := root.lerp(foot+Vector3.UP, .48)+Vector3(side*.65,.22,end*1.69)
		if front: joint.z += 2.9*t
		joint.x += side*.28*t
		_feet[i].position = foot
		_feet[i].rotation.y = -side*.11
		_span(_upper[i],root,joint)
		_span(_lower[i],joint,foot+Vector3.UP*1.65)
