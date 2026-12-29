extends Node3D
## Local +Z faces the player. Paired struts carry the recoil, never the gait.
const Art = preload("res://art.gd")
const MeshBatch = preload("res://models/mesh_builder.gd")
const Bot = preload("res://models/bots.gd")
const Pilot = preload("res://models/kuzma_pilot.gd")
const DARK := Color("101524")
const PLATE := Color("314465")
const BLUE := Color("526c94")
const METAL := Color("99b8cf")
const EDGE := Color("d2eefc")
const ICE := Color("63ead3")
const RED := Color("ff3451")
const SIDES := [-1.,1.]
const DECK := 19.
const GUN := AABB(Vector3(-.84,-.86,-1.1),Vector3(1.68,1.72,6.1))
var pilot := Pilot.new()
var pod := Node3D.new()
var bridge := Node3D.new()
var armour: MeshInstance3D
var spool: MeshInstance3D
var upper: Array[MeshInstance3D] = []
var shins: Array[MeshInstance3D] = []
var anchors: Array[MeshInstance3D] = []
var guns: Array[MeshInstance3D] = []
var lamps: Array[MeshInstance3D] = []
var feet: Array[Vector3] = []
var recoil := [0.,0.]
var heading := 0.
var walk := 0.
var last := Vector3.INF

static func part(parent: Node3D, mesh: Mesh, label: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.name = label
	parent.add_child(m)
	return m

static func segment(m: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var axis := b-a
	if axis.length_squared()<.0001: return
	var side := Vector3.UP.cross(axis).normalized()
	if side.length_squared()<.1: side = Vector3.RIGHT
	m.transform = Transform3D(Basis(side,axis.normalized().cross(side),axis),a)

static func collar(b: MeshBatch, p: Vector3, radius: float, depth: float, color: Color) -> void:
	for i in 16:
		var a := i*TAU/16.
		var at := p+Vector3(sin(a),cos(a),0)*radius
		b.plate(at,Vector3(radius*.393,.21,depth),color,.04,Vector3(0,0,-a))
		if i%2==0:
			b.rod(at,at+Vector3.BACK*(depth*.5+.04),.064,METAL,6)

func cockpit(art: Art) -> void:
	bridge.add_child(pod)
	pod.position = Vector3(0,1.24,2.38)
	var seat := MeshBatch.new()
	seat.rod(Vector3.FORWARD*2.,Vector3.FORWARD*.8,1.85,DARK,24,2.21)
	collar(seat,Vector3.FORWARD*.6,2.22,1.,PLATE)
	collar(seat,Vector3.BACK*.14,2.14,.36,BLUE)
	seat.plate(Vector3(0,-1.85,.56),Vector3(3.38,.83,2.5),DARK,.31)
	for s: float in SIDES:
		seat.rod(Vector3(.8*s,-1.8,1.31),Vector3(.68*s,-1.31,1.02),.085,METAL)
		seat.plate(Vector3(s*1.74,-1.52,.46),Vector3(.51,1.39,1.03),BLUE,.19,Vector3(0,0,-s*.57))
	part(pod,seat.bake(),"Gimbal")
	pod.add_child(pilot)
	pilot.rotation.y = PI
	pilot.scale = Vector3.ONE*.76
	pilot.position = Vector3(0,.41,-.04)-pilot.basis*Pilot.ORIGIN
	pilot.build(art)
	var dome := SphereMesh.new()
	dome.radius = 2.12
	dome.height = 4.24
	var glass := part(pod,dome,"Canopy")
	var shader := Shader.new()
	shader.code = """shader_type spatial;
render_mode unshaded, depth_draw_never;
void fragment() {
	float rim = pow(1.-abs(dot(NORMAL,VIEW)),3.);
	float gleam = smoothstep(.96,.99,dot(NORMAL,normalize(vec3(-.58,.74,.36))));
	ALBEDO = vec3(.38,.86,1.) + gleam * .55;
	ALPHA = .025+.42*rim+.51*gleam;
}"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	glass.material_override = mat
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func build(art: Art) -> void:
	add_child(bridge)
	var b := MeshBatch.new()
	b.plate(Vector3(0,-.34,-.53),Vector3(6.6,2.85,7.23),DARK,.95)
	b.plate(Vector3(0,-.08,-1.37),Vector3(6.93,2.25,6.81),PLATE,.88)
	b.plate(Vector3(0,1.06,-1.76),Vector3(5.68,1.1,5.08),BLUE,.49)
	b.plate(Vector3(0,-1.47,2.82),Vector3(3.52,1.72,1.15),PLATE,.38)
	b.plate(Vector3(0,-1.45,3.39),Vector3(2.1,1.21,.12),DARK)
	b.plate(Vector3(0,-2.16,.22),Vector3(3.96,.72,4.92),DARK,.28)
	for i in 5: b.plate(Vector3(0,-2.53,1.6-i*.73),Vector3(2.13,.09,.19),BLUE)
	for s: float in SIDES:
		b.plate(Vector3(s*3.,.31,.27),Vector3(1.72,2.66,4.96),DARK,.56)
		b.plate(Vector3(s*2.85,1.61,.12),Vector3(1.41,.63,4.63),BLUE,.26,Vector3(0,0,-s*.26))
		for i in 7:
			b.plate(Vector3(s*2.94,1.94,-1.7+i*.41),Vector3(.75,.11,.21),DARK,.04,Vector3(0,0,-s*.26))
		b.rod(Vector3(s*2.,.28,.6),Vector3(s*4.68,.28,.6),.61,METAL)
		b.plate(Vector3(s*1.96,2.24,-1.),Vector3(.64,2.17,3.9),PLATE,.27,Vector3(.45,0,0))
		for i in 3:
			b.plate(Vector3(s*(1.3+.16*i),-1.42,3.38),Vector3(.09,.49,.09),METAL,.02,Vector3(0,0,-.32))
	armour = part(bridge,b.bake(),"Chassis")
	var sign := art.sign3(bridge,Vector3(0,-1.48,3.49),"13",EDGE,.019)
	sign.outline_size = 8
	b = MeshBatch.new()
	for i in 13:
		var x := -.26*6.+.26*i
		b.rod(Vector3(x,0,0),Vector3(x+.25,0,0),1.16 if i in [0,12] else .95,BLUE if i in [0,12] else DARK,20)
		b.rod(Vector3(x,0,0),Vector3(x+.05,0,0),.99,METAL,20)
	spool = part(bridge,b.bake(),"Winch")
	spool.position = Vector3(-.13,2.68,-1.19)
	cockpit(art)
	var weapon := autocannon()
	var thigh := linkage()
	var blade := claw()
	for s: float in SIDES:
		var gun := part(bridge,weapon,"Autocannon")
		guns.append(gun)
		var lens := art.drum(gun,Vector3(0,0,4.99),.405,.08,DARK)
		lens.rotation.x = PI*.5
		lamps.append(lens)
		b = MeshBatch.new()
		b.rod(Vector3.ZERO,Vector3.BACK*.87,.26,METAL)
		b.rod(Vector3.BACK*.84,Vector3.BACK,.46,BLUE,5,.02)
		anchors.append(part(self,b.bake(),"Spade"))
		for i in 4:
			upper.append(part(self,thigh,"Hydraulic"))
			shins.append(part(self,blade,"Talon"))
			feet.append(Vector3.ZERO)

static func autocannon() -> ArrayMesh:
	var b := MeshBatch.new()
	b.plate(Vector3(0,0,.51),Vector3(1.62,1.78,3.36),DARK,.35)
	b.plate(Vector3(0,.32,.5),Vector3(1.8,1.32,2.84),BLUE,.31)
	b.rod(Vector3.BACK,Vector3.BACK*4.94,.61,DARK,12)
	for i in 6:
		b.rod(Vector3.BACK*(1.87+i*.31),Vector3.BACK*(2.08+i*.31),.69,PLATE,12)
	for side: float in SIDES:
		b.plate(Vector3(side*.58,0,2.84),Vector3(.17,.34,2.66),METAL)
		b.plate(Vector3(0,side*.62,2.84),Vector3(.47,.18,2.66),BLUE)
	for i in 3:
		b.rod(Vector3.BACK*(3.92+i*.39),Vector3.BACK*(4.21+i*.39),.89,BLUE if i==1 else PLATE,8)
	b.rod(Vector3.BACK*4.95,Vector3.BACK*4.97,.65,DARK,12)
	return b.bake()

static func linkage() -> ArrayMesh:
	var b := MeshBatch.new()
	b.rod(Vector3.ZERO,Vector3.BACK,.33,DARK,10)
	for s: float in SIDES:
		b.rod(Vector3(s*.36,0,0),Vector3(s*.36,0,.51),.26,PLATE)
		b.rod(Vector3(s*.36,0,.51),Vector3(s*.36,0,1.),.147,METAL)
		b.rod(Vector3(s*.36,0,.45),Vector3(s*.36,0,.51),.28,ICE)
	b.plate(Vector3(0,.34,.28),Vector3(1.16,.45,.52),BLUE,.11)
	b.plate(Vector3(0,.56,.27),Vector3(.64,.07,.29),PLATE)
	return b.bake()

static func claw() -> ArrayMesh:
	var b := MeshBatch.new()
	b.rod(Vector3.LEFT*.94,Vector3.RIGHT*.94,.47,DARK,12)
	for s: float in SIDES:
		b.rod(Vector3(s*.88,0,0),Vector3(s*1.04,0,0),.34,METAL,12)
		b.rod(Vector3(s*1.04,0,0),Vector3(s*1.08,0,0),.21,PLATE,10)
	for n in b.verts.size(): b.verts[n].z /= 9.
	var previous: Array[Vector3] = []
	for i in 17:
		var t := i/16.
		var h := sin(t*PI)*.99
		var r := pow(1.-t,.73)*(.87+.25*sin(PI*t))
		var p := Vector3(0,h,t)
		var ring: Array[Vector3] = [p+Vector3.RIGHT*r*.78,p+Vector3.UP*r,p+Vector3.LEFT*r*.78,p-Vector3.UP*r]
		if i>0:
			for j in 4:
				var k := (j+1)%4
				var tint := [BLUE,PLATE,METAL,EDGE][j] as Color
				if i<8 and i%3==1: tint = DARK
				b.quad(previous[j],previous[k],ring[k],ring[j],tint)
		previous = ring
	b.plate(Vector3(0,.52,.109),Vector3(1.44,.63,.24),PLATE,.105,Vector3(-.29,0,0))
	b.plate(Vector3(0,.89,.147),Vector3(.88,.16,.09),BLUE,.04)
	return b.bake()

func muzzle(i: int) -> Vector3:
	return guns[i].to_global(Vector3.BACK*5.06)

func pose(dt: float, clock: float, lift: float, coil: float, brace: float, aims: Array[Vector3], charged: bool) -> void:
	var direction := to_local(aims[0])
	var yaw := atan2(direction.x,direction.z)
	heading = rotate_toward(heading,yaw,dt*3.4)
	bridge.rotation.y = heading
	bridge.position.y = .12*sin(clock*2.7)-coil*1.14
	pilot.watch(clock,wrapf(yaw-heading,-PI,PI),coil)
	spool.rotation.x = lift*TAU*1.8
	for i in 2:
		var s: float = SIDES[i]
		var gun := guns[i]
		recoil[i] = move_toward(recoil[i],0.,dt*2.8)
		gun.position = Vector3(s*4.25,.34,.63)
		var d := bridge.to_local(aims[i])-gun.position
		gun.rotation = Vector3(-atan2(d.y,Vector2(d.x,d.z).length()),clampf(atan2(d.x,d.z),-.62,.62),0.)
		gun.position -= gun.basis.z*recoil[i]
		lamps[i].material_override = Bot._glow(RED if charged or recoil[i]>.25 else Color("481d39"))
		var hinge := bridge.transform*Vector3(2.2*s,-.6,-2.14)
		var point := bridge.transform*Vector3(5.1*s,-global_position.y-bridge.position.y,-6.8)
		segment(anchors[i],hinge,hinge.lerp(point,.22+.78*brace))
	var delta_z := 0. if last==Vector3.INF else global_position.z-last.z
	last = global_position
	walk += absf(delta_z)/4.2
	for i in 8:
		var s: float = SIDES[i/4]
		var j := i%4
		var cycle := fposmod(walk+.5*((i/4+j)%2),1.)
		var swing := smoothstep(.5,1.,cycle)
		var stride := (swing-cycle+.25)*4.2*signf(delta_z)
		var arch := maxf(0.,-sin(cycle*TAU))*minf(1.,absf(delta_z)/maxf(.001,dt))
		var hip := Vector3(s*2.56,bridge.position.y-.59,(1.5-j)*1.59)
		var x := 7.3 if j in [0,3] else 11.6
		var floor_point := Vector3(s*x,-global_position.y+arch,(1.5-j)*5.92+stride)
		var roof := Vector3(s*x,DECK-global_position.y-arch,(1.5-j)*5.92+stride)
		var foot := floor_point.lerp(roof,lift)
		foot.x += s*2.1*sin(PI*lift)
		feet[i] = foot
		# Two-link IK. Rotate the bend around the hip-to-tip axis as the hooks flip.
		var axis := (foot-hip).normalized()
		var bend := axis.cross(Vector3.UP).cross(axis).normalized().rotated(axis,PI*lift*s)
		var reach := hip.distance_to(foot)
		var along := (reach*reach+5.9*5.9-9.*9.)/(2.*reach)
		var knee := hip+axis*along+bend*sqrt(maxf(.01,5.9*5.9-along*along))
		segment(upper[i],hip,knee)
		segment(shins[i],knee,foot)
