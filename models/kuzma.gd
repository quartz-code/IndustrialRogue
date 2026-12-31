extends Node3D
## Local +Z faces the player. Paired struts carry the recoil, never the gait.
const Art = preload("res://art.gd")
const MeshBatch = preload("res://models/mesh_builder.gd")
const Bot = preload("res://models/bots.gd")
const Armour = preload("res://models/kuzma_armour.gd")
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
const GUN := AABB(Vector3(-1.78,-1.76,-2.99),Vector3(3.56,3.54,12.76))
const MUZZLE := 9.88
var steel := ShaderMaterial.new()
var pilot := Pilot.new()
var pod := Node3D.new()
var bridge := Node3D.new()
var armour: MeshInstance3D
var spool: MeshInstance3D
var upper: Array[MeshInstance3D] = []
var shins: Array[MeshInstance3D] = []
var anchors: Array[MeshInstance3D] = []
var guns: Array[MeshInstance3D] = []
var slides: Array[MeshInstance3D] = []
var deployment := 0.
var lamps: Array[MeshInstance3D] = []
var pins: Array[MeshInstance3D] = []
var feet: Array[Vector3] = []
var recoil: Array[float] = [0.,0.]
var stage := 1
var danger := 0.
var hit_reaction := 0.
var radiators: Array[MeshInstance3D] = []
var vents: Array[MeshInstance3D] = []
var bores: Array[MeshInstance3D] = []
var opening := 0.
var heading := 0.
var gait := preload("res://models/kuzma_gait.gd").new()
var barrels: Array[MeshInstance3D] = []
var rods: Array[MeshInstance3D] = []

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
	pod.position = Vector3(0,1.54,5.25)
	pod.scale = Vector3.ONE*1.52
	var seat := Armour.new()
	seat.ring(Vector3(0,0,-.46),2.29,.49,1.48,PLATE,16)
	seat.ring(Vector3(0,0,.24),2.31,.45,.28,DARK,16)
	seat.ring(Vector3(0,0,.4),2.31,.28,.16,BLUE,16)
	seat.ring(Vector3(0,0,.43),2.11,.079,.13,METAL,16)
	for i in 16:
		var a := TAU*i/16.
		seat.rivet(Vector3(2.31*sin(a),2.31*cos(a),.47),.061)
	seat.rod(Vector3.FORWARD*2.,Vector3.FORWARD*.8,1.85,DARK,24,2.21)
	collar(seat,Vector3.FORWARD*.6,2.22,1.,PLATE)
	collar(seat,Vector3.BACK*.14,2.14,.36,BLUE)
	seat.plate(Vector3(0,-1.85,.56),Vector3(3.38,.83,2.5),DARK,.31)
	for s: float in SIDES:
		var lever := MeshBatch.new()
		var grip := Pilot.handle(s)
		lever.rod(Vector3.LEFT*.19,Vector3.RIGHT*.19,.16,BLUE,10)
		lever.rod(Vector3.ZERO,grip,.094,METAL)
		lever.rod(grip+Vector3.LEFT*.23,grip+Vector3.RIGHT*.23,.14,ICE,12)
		var stick := part(pod,lever.bake(),"Control")
		stick.position = Vector3(s*.78,-1.6,1.21)
		stick.material_override = steel
		pilot.controls.append(stick)
		seat.plate(Vector3(s*1.74,-1.52,.46),Vector3(.51,1.39,1.03),BLUE,.19,Vector3(0,0,-s*.57))
	seat.plate(Vector3(0,-1.59,.38),Vector3(2.62,.63,1.56),DARK,.19)
	seat.plate(Vector3(0,-1.54,1.14),Vector3(.88,.52,.33),PLATE,.12)
	for i in 5:
		var light := art.box(pod,Vector3((i-2)*.14,-1.53,1.314),Vector3(.069,.14,.035),ICE)
		light.material_override = Bot._glow(ICE)
	for side: float in SIDES:
		for i in 3:
			var a := .64+i*.18
			var light := art.box(pod,Vector3(side*2.29*sin(a),2.29*cos(a),.554),Vector3(.24,.079,.065),ICE)
			light.rotation.z = -side*a
			light.material_override = Bot._glow(ICE)
	part(pod,seat.bake(),"Gimbal").material_override = steel
	pod.add_child(pilot)
	pilot.rotation.y = PI
	pilot.scale = Vector3.ONE*.68
	pilot.position = Vector3(0,.49,.25)-pilot.basis*Pilot.ORIGIN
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
	steel.shader = preload("res://assets/shaders/kuzma_steel.gdshader")
	steel.set_shader_parameter("grit",Art.grit)
	steel.set_shader_parameter("detail",Art.Rendering.level)
	add_child(bridge)
	armour = part(bridge,Armour.new().chassis(),"Chassis")
	var sign := art.sign3(bridge,Vector3(0,-2.29,6.75),"13",EDGE,.029)
	sign.outline_size = 8
	for s: float in SIDES:
		for i in 3:
			var lamp := art.box(bridge,Vector3(s*4.85,-.45-i*.2,5.2),Vector3(.73,.097,.14),ICE)
			lamp.material_override = Bot._glow(ICE)
	var b := MeshBatch.new()
	for i in 13:
		var x := -.26*6.+.26*i
		b.rod(Vector3(x,0,0),Vector3(x+.25,0,0),1.16 if i in [0,12] else .95,BLUE if i in [0,12] else DARK,20)
		b.rod(Vector3(x,0,0),Vector3(x+.05,0,0),.99,METAL,20)
	spool = part(bridge,b.bake(),"Winch")
	spool.position = Vector3(-.21,5.64,.42)
	spool.scale = Vector3(1.83,1.8,1.8)
	cockpit(art)
	var weapon := Armour.new().siege_gun()
	var slide := Armour.new().gun_slide()
	var thigh := linkage()
	var blade := claw()
	var barrel := Armour.new().ram_barrel()
	var rod := Armour.new().ram_rod()
	var grille := Armour.new().radiator_glow()
	for s: float in SIDES:
		var fin := part(bridge,Armour.new().radiator(s),"HeatExchanger")
		fin.position = Vector3(4.86*s,4.27,-1.94)
		fin.material_override = steel
		radiators.append(fin)
		var vent := part(fin,grille,"RadiatorSlots")
		vent.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vents.append(vent)
		var journal := part(bridge,slide,"GunSlide")
		journal.material_override = steel
		journal.rotation.y = s*PI*.5
		slides.append(journal)
		var gun := part(bridge,weapon,"Autocannon")
		guns.append(gun)
		var lens := art.drum(gun,Vector3(0,0,8.16),1.085,.06,DARK)
		var core := art.drum(gun,Vector3(0,0,8.27),.57,.14,DARK)
		core.rotation.x = PI*.5
		core.material_override = Bot._glow(DARK)
		for j in 3:
			var ring := Armour.new()
			ring.ring(Vector3.BACK*(8.47+.36*j),1.02,.16,.11,RED,12)
			bores.append(part(gun,ring.bake(),"Bore"))
		lens.rotation.x = PI*.5
		lamps.append(lens)
		b = MeshBatch.new()
		b.rod(Vector3.ZERO,Vector3.BACK*.87,.26,METAL)
		b.rod(Vector3.BACK*.84,Vector3.BACK,.46,BLUE,5,.02)
		anchors.append(part(self,b.bake(),"Spade"))
		for i in 4:
			upper.append(part(self,thigh,"Hydraulic"))
			shins.append(part(self,blade,"Talon"))
			barrels.append(part(self,barrel,"RamBarrel"))
			rods.append(part(self,rod,"RamRod"))
			var pin := art.drum(self,Vector3.ZERO,.17,4.16,ICE)
			pin.material_override = Bot._glow(ICE)
			pins.append(pin)
			feet.append(Vector3.ZERO)

	for plate in [armour,spool]:
		plate.material_override = steel
	for group: Array in [guns,upper,shins,barrels,rods,anchors]:
		for plate: MeshInstance3D in group:
			plate.material_override = steel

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
	b.rod(Vector3.LEFT*.94,Vector3.RIGHT*.94,.65,DARK,12)
	for s: float in SIDES:
		b.rod(Vector3(s*.88,0,0),Vector3(s*1.04,0,0),.34,METAL,12)
		b.rod(Vector3(s*1.04,0,0),Vector3(s*1.08,0,0),.21,PLATE,10)
	for n in b.verts.size(): b.verts[n].z /= 5.2
	var previous: Array[Vector3] = []
	for i in 17:
		var t := i/16.
		var h := sin(t*PI)*.53
		var r := pow(1.-t,.83)*(.88+.21*sin(PI*t))
		var p := Vector3(0,h,t)
		var ring: Array[Vector3] = [p+Vector3.RIGHT*r*.78,p+Vector3.UP*r,p+Vector3.LEFT*r*.78,p-Vector3.UP*r]
		if i>0:
			for j in 4:
				var k := (j+1)%4
				var tint := [BLUE,PLATE,METAL,EDGE][j] as Color
				if i<8 and i%3==1: tint = DARK
				if i<9 and j>1: tint = PLATE if j==3 else DARK
				if i>7 and j==3: tint = EDGE
				if i>7 and j==2: tint = BLUE
				if i==8: tint = DARK
				if i>8 and j<2:
					var f := .81 if j==0 else .19
					var a := previous[j].lerp(previous[k],f)
					var c := ring[j].lerp(ring[k],f)
					b.quad(previous[j],a,c,ring[j],tint if j==0 else METAL)
					b.quad(a,previous[k],ring[k],c,METAL if j==0 else tint)
				else:
					b.quad(previous[j],previous[k],ring[k],ring[j],tint)
		previous = ring
	b.plate(Vector3(0,.52,.109),Vector3(1.44,.63,.24),PLATE,.105,Vector3(-.29,0,0))
	b.plate(Vector3(0,.89,.147),Vector3(.88,.16,.09),BLUE,.04)
	for s: float in SIDES:
		for i in 3:
			b.plate(Vector3(s*.51,.45+i*.07,.106+.08*i),Vector3(.48,.55,.084),PLATE if i==1 else BLUE,.038,Vector3(0,0,s*.32))
		b.rod(Vector3(s*.62,.38,.07),Vector3(s*.41,.35,.47),.073,METAL,6)
	b.plate(Vector3(0,1.014,.102),Vector3(.53,.052,.09),ICE,.015)
	for i in 3:
		var t := .09+.135*i
		var r := .94-.128*i
		b.plate(Vector3(0,.25+i*.115,t),Vector3(1.74*r,1.48*r,.16),DARK,.057)
		for s: float in SIDES:
			b.plate(Vector3(s*r*.73,.28+i*.115,t),Vector3(.39*r,1.37*r,.139),BLUE if i!=1 else PLATE,.059,Vector3(0,0,-s*.13))
			b.plate(Vector3(s*r*.94,.21+i*.115,t),Vector3(.033,.53*r,.053),METAL,.011)
			b.plate(Vector3(s*r*.38,-.41+.207*i,t),Vector3(.86*r,.32,.13),PLATE,.043,Vector3(0,0,s*.3))
			b.plate(Vector3(s*r*.38,.86+.04*i,t),Vector3(.86*r,.43,.13),BLUE,.049,Vector3(0,0,-s*.3))
	return b.bake()

func muzzle(i: int) -> Vector3:
	return guns[i].to_global(Vector3.BACK*MUZZLE)

func _cooling(dt: float, lift: float, power_level: float, dash: bool) -> void:
	# Flush against the tank when stalking. On a charge the paired heat
	# exchangers swing clear of their beds, then shut on a slower return.
	var target := 0. if stage==3 else power_level
	if dash: target = 1.
	target = maxf(target,hit_reaction)
	opening = move_toward(opening,target,dt*(3.6 if target>opening else 1.4))
	var travel := smoothstep(0.,1.,opening)*(1.-.44*lift)
	for i in 2:
		var s: float = SIDES[i]
		var spread := travel+.105*recoil[i]
		radiators[i].rotation = Vector3(-1.32+1.18*spread,-s*.13*spread,-s*.29*spread)
		var hot := opening>.52 and hit_reaction<.14
		vents[i].material_override = Bot._glow(RED if hot else ICE)
		vents[i].visible = opening>.21

func _charge(i: int, power_level: float) -> void:
	# The lighting stays on the gun, including when a module is torn off.
	var power := power_level if stage<3 and hit_reaction<=0. else 0.
	var firing := recoil[i]>.66
	lamps[i].material_override = Bot._glow(EDGE if firing else (RED if power>.06 else DARK))
	for row in 3:
		var live := power>.04+row*.36 and recoil[i]<.05
		var tint := EDGE if firing else (RED if live else Color("481d39"))
		bores[i*3+row].material_override = Bot._glow(tint)

func _point_gun(i: int, delta: Vector3) -> void:
	var gun := guns[i]
	var axis := delta.normalized() if delta.length_squared()>.0001 else Vector3.DOWN
	# Stabilise about the lateral shaft. Unlike a world-up look-at this
	# stays continuous when the cutter sweeps through straight down.
	var axle := Vector3.RIGHT.slide(axis).normalized()
	if axle.length_squared()<.5:
		axle = Vector3.UP.cross(axis).normalized()
	gun.basis = Basis(axle,axis.cross(axle),axis)
	# For a near shot slide the breech back on its recoil cylinders.
	# Even at point blank the trace starts in front of the brake.
	var retreat := maxf(0.,MUZZLE+1.35-delta.length())
	gun.position -= axis*retreat

func pose(dt: float, clock: float, lift: float, coil: float, brace: float, aims: Array[Vector3], charged: bool, dash := false, direct := false) -> void:
	gait.tick(dt,global_position,lift,dash)
	var direction := to_local(aims[0].lerp(aims[1],.5) if direct else aims[0])
	var yaw := atan2(direction.x,direction.z)
	if not direct or direction.x*direction.x+direction.z*direction.z>.01:
		heading = rotate_toward(heading,yaw,dt*3.4)
	# Tilt the sprung deck under load while the pod stays level on its gimbal.
	var turn := Basis(Vector3.UP,heading)
	var kick := recoil[0]-recoil[1]
	# A machinery hit forces the suspension down, past neutral on rebound,
	# then settles. The gimbal below and the eight planted shoes stay level.
	var crush := smoothstep(.5,.92,hit_reaction)-.23*(smoothstep(.2,.41,hit_reaction)-smoothstep(.41,.57,hit_reaction))
	var shudder := sin((1.-hit_reaction)*TAU*2.)*hit_reaction*hit_reaction
	var pitch := gait.pitch-.045*maxf(recoil[0],recoil[1])+.11*crush
	bridge.basis = Basis(Vector3.RIGHT,gait.twist)*turn*Basis.from_euler(Vector3(pitch,0.,gait.roll+.029*kick+.16*shudder))
	bridge.position.y = gait.heave+.088*sin(clock*2.7)-1.14*coil*(1.-hit_reaction)-1.24*crush
	pod.basis = (bridge.basis.transposed()*turn).scaled_local(Vector3.ONE*1.52)
	var load_level := maxf(danger,.23 if charged else 0.)
	pilot.watch(clock,wrapf(yaw-heading,-PI,PI),coil,stage,hit_reaction,kick)
	_cooling(dt,lift,load_level,dash)
	spool.rotation.x = lift*TAU*1.8
	deployment = move_toward(deployment,float(direct),dt*3.2)
	var travel := smoothstep(0.,1.,deployment)
	for i in 2:
		var s: float = SIDES[i]
		var gun := guns[i]
		recoil[i] = move_toward(recoil[i],0.,dt*2.8)
		# Deploy the trunnion outboard so the muzzle can depress past the cheek.
		gun.position = Vector3(s*(6.82+2.55*travel),1.68,1.11)
		slides[i].position = gun.position
		slides[i].visible = travel>0.
		var d := bridge.to_local(aims[i])-gun.position
		if direct:
			_point_gun(i,d)
		else:
			var previous := gun.basis
			var ready := clampf(maxf(brace,coil*2.),0.,1.)*(1.-hit_reaction)
			d = Vector3(s*.239,.126,1.).lerp(d.normalized(),ready)
			gun.rotation = Vector3(minf(.74,-atan2(d.y,Vector2(d.x,d.z).length())),clampf(atan2(d.x,d.z),-.29,.29),0.)
			gun.rotation.x += hit_reaction*.42+shudder*.062*s
			if travel>0.: gun.basis = previous.slerp(gun.basis,1.-travel)
		gun.position -= gun.basis.z*recoil[i]
		_charge(i,load_level)
		var hinge := bridge.transform*Vector3(4.4*s,-1.4,-3.14)
		var point := bridge.transform*Vector3(8.*s,-global_position.y-bridge.position.y,-8.)
		point.y = -global_position.y
		segment(anchors[i],hinge,hinge.lerp(point,.22+.78*brace))
	for i in 8:
		var s: float = SIDES[i/4]
		var j := i%4
		var hip := Vector3(s*5.46,bridge.position.y-1.6,(1.5-j)*2.34)
		hip = Basis(Vector3.RIGHT,gait.twist)*hip
		var x := 12.4 if j in [0,3] else 17.4
		var foot := Vector3(s*x,DECK*lift-global_position.y,(1.5-j)*7.08)+gait.legs[i].offset
		var flip := lift
		if gait.climbing and gait.time>=0.:
			var ground := Vector3(s*x,0.,gait.WALL_Z+(1.5-j)*7.08)
			foot = to_local(gait.grip(i,ground,ground+Vector3.UP*DECK))
			flip = gait.bend_fraction(i)
		elif gait.dropping:
			var fold := gait.release(i)
			foot.y = -global_position.y
			foot = (gait.released[i]-Vector3.UP*global_position.y).lerp(foot,fold)
			foot.x += s*1.25*sin(PI*fold)
			flip = gait.bends[i]*(1.-fold)
		feet[i] = foot
		# Two-link IK. Rotate the bend around the hip-to-tip axis as the hooks flip.
		var axis := (foot-hip).normalized()
		# The front elbows fold outboard, leaving the full recoil path clear.
		var cant := [-1.12,-.31,.31,1.12][j] as float
		var bend := axis.cross(Vector3.UP).cross(axis).normalized().rotated(axis,lerpf(cant,signf(cant)*PI,flip)*s)
		var reach := hip.distance_to(foot)
		var along := (reach*reach+6.65*6.65-9.5*9.5)/(2.*reach)
		var knee := hip+axis*along+bend*sqrt(maxf(.01,6.65*6.65-along*along))
		segment(upper[i],hip,knee)
		upper[i].basis = upper[i].basis.scaled_local(Vector3(2.15,2.32,1.))
		segment(shins[i],knee,foot)
		shins[i].basis = shins[i].basis.scaled_local(Vector3(1.89,2.02,1.))
		pins[i].transform = Transform3D(shins[i].basis.orthonormalized()*Basis(Vector3.BACK,PI*.5),knee)
		# Offset each clevis along the hinge axis, outside the armoured joint.
		var axle := axis.cross(bend).normalized()
		var mount := hip.lerp(knee,.14)+axle*1.25
		var lug := knee.lerp(foot,.29)+axle*1.69
		var piston := (lug-mount).normalized()
		var frame := Basis(axle,piston.cross(axle),piston)
		barrels[i].transform = Transform3D(frame,mount)
		rods[i].transform = Transform3D(frame,lug)
