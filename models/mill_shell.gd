extends RefCounted
## Local +Z points into the room in each bay. Static pieces share two
## batches. The impeller is the only moving part of the end wall.
const Plant = preload("res://director/foundry.gd")
const Batch = preload("res://models/mesh_builder.gd")
const Rig = preload("res://models/kuzma.gd")
const Art = preload("res://art.gd")
const INK := Color("111923")
const IRON := Color("354354")
const STEEL := Color("61727b")
const PALE := Color("b4b8ab")
const GOLD := Color("e6a438")
const RUST := Color("904931")
const LIGHT := Color("edfffa")
const SIDES := [-1.,1.]
const WIDTH := 38.
const LENGTH := 54.
const CUT := 16.
const AXLE := Vector3(0,11.7,0)
var frame := Batch.new()
var lamps := Batch.new()
var signs: Array[Label3D] = []
var rotor: MeshInstance3D
var coating := ShaderMaterial.new()
var glow := ShaderMaterial.new()
var draft := ShaderMaterial.new()
var haze := ShaderMaterial.new()
var rpm := 1.
var heat := 0.
var parent: Node3D
var art: Art

func build(root: Node3D, source: Art) -> void:
	parent = root
	art = source
	coating.shader = preload("res://assets/shaders/mill_steel.gdshader")
	coating.set_shader_parameter("grit",Art.grit)
	glow.shader = coating.shader
	glow.set_shader_parameter("grit",Art.grit)
	glow.set_shader_parameter("luminous",true)
	draft.shader = preload("res://assets/shaders/mill_draft.gdshader")
	var walls := StaticBody3D.new()
	walls.name = "MillPerimeter"
	root.add_child(walls)
	_bay(Vector3(0,0,-LENGTH),0.)
	_draught()
	_bay(Vector3(0,0,LENGTH),PI)
	_dispatch()
	for side: float in SIDES:
		_wall(walls,Vector3(WIDTH*side,0,0),-side*PI*.5,LENGTH*2.)
		_wall(walls,Vector3(0,0,LENGTH*side),PI if side>0. else 0.,WIDTH*2.)
		_bay(Vector3(WIDTH*side,0,0),-side*PI*.5)
		_gallery(side)
		for end: float in SIDES:
			var corner := Vector3((WIDTH-CUT*.5)*side,0,(LENGTH-CUT*.5)*end)
			var angle := atan2(-side,-end)
			_wall(walls,corner,angle,CUT*sqrt(2.)+2.)
			_bay(corner,angle)
			_reservoir(side*end>0.)
	_bay(Vector3.ZERO,0.)
	_roof()
	_mount(frame,"MillShell",coating)
	_mount(lamps,"StripLights",glow)
	_air()
	# Geometry now lives in the two ArrayMeshes.
	frame = null
	lamps = null

func _air() -> void:
	haze.shader = preload("res://assets/shaders/mill_haze.gdshader")
	haze.set_shader_parameter("grit",Art.grit)
	var air := Batch.new()
	var span := Vector3.BACK*5.8
	for i in 2:
		var side: float = Plant.SIGNS[i]
		var line: float = Plant.LANES[i]
		for j in 6:
			var z := j*12.-30.
			if absf(z-line)<10.: continue
			var sill := Vector3(side*36.7,25.,z)
			var floor_point := Vector3(side*17.,0.,z)
			air.quad(floor_point-span,floor_point+span,sill+span,sill-span,Color.BLACK)
		for j in 2:
			var lip := Vector3(side*(26.35+2.32*j),0.,line)
			var plume := lip+Vector3(side*(1.85-j),7.4,0)
			air.quad(lip-span,lip+span,plume+span,plume-span,Color.RED)
	_mount(air,"MillAir",haze)

func _mount(b: Batch, label: String, mat: ShaderMaterial) -> MeshInstance3D:
	var m := Rig.part(parent,b.bake(),label)
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m

func _wall(body: StaticBody3D, at: Vector3, yaw: float, length: float) -> void:
	var shape := art.collider(body,Vector3(length,31.,1.))
	shape.position = at+Vector3.UP*15.+Vector3.FORWARD.rotated(Vector3.UP,yaw)*.5
	shape.rotation.y = yaw

func _bay(at: Vector3, yaw: float) -> void:
	frame.offset = at
	frame.frame = Basis(Vector3.UP,yaw)
	lamps.offset = at
	lamps.frame = frame.frame

func _sign(at: Vector3, text: String, size: float, colour := LIGHT) -> void:
	var signboard := art.sign3(parent,frame.offset+frame.frame*at,text,colour,size)
	signboard.basis = frame.frame
	signboard.outline_size = 0
	signboard.set_meta("lit",colour)
	signs.append(signboard)

func _ring(b: Batch, centre: Vector3, radius: float, width: float, depth: float, colour: Color, count := 48) -> void:
	var half := Vector3.BACK*depth*.5
	var u := Vector3.RIGHT
	for i in count:
		var v := Vector3.RIGHT.rotated(Vector3.BACK,(i+1)*TAU/count)
		var a := centre+u*(radius-width)
		var c := centre+v*radius
		var d := centre+v*(radius-width)
		var e := centre+u*radius
		b.quad(a+half,e+half,c+half,d+half,colour)
		b.quad(a-half,a+half,d+half,d-half,colour.darkened(.29))
		b.quad(e+half,e-half,c-half,c+half,colour.darkened(.16))
		u = v

func _draught() -> void:
	frame.plate(Vector3(0,15.,-4.3),Vector3(47.,31.,1.),INK)
	var fire := Batch.new()
	fire.rod(Vector3.FORWARD*.19,Vector3.ZERO,9.34,GOLD,64)
	_mount(fire,"HeatExchanger",draft).position = frame.offset+AXLE+Vector3.FORWARD*2.7
	var vanes := Batch.new()
	for i in 12:
		var spin := Basis(Vector3.BACK,i*TAU/12.)
		var a := spin*Vector3(2.14,-.38,.05)
		var b := spin*Vector3(8.64,-2.61,.14)
		var c := spin*Vector3(8.94,.37,.45)
		var d := spin*Vector3(2.55,.59,.56)
		vanes.quad(a,b,c,d,INK)
		var lip := spin*Vector3(0,.29,.12)
		vanes.quad(a,b,b+lip,a+lip*.48,RUST)
		vanes.rod(d,c,.13,IRON,6)
	rotor = _mount(vanes,"Extractor",coating)
	rotor.position = frame.offset+AXLE+Vector3.FORWARD*1.77
	_ring(frame,AXLE+Vector3.FORWARD,11.45,2.4,4.,INK)
	_ring(frame,AXLE+Vector3.BACK*1.07,10.48,1.14,.28,STEEL)
	_ring(lamps,AXLE+Vector3.BACK*1.25,9.47,.125,.09,Color("ffb55b"))
	for j in 24:
		var a := j*TAU/24.
		var dir := Vector3(cos(a),sin(a),0)
		var p := AXLE+dir*10.36+Vector3.BACK*1.3
		frame.plate(p,Vector3(1.64,2.36,.63),GOLD if j%6==0 else IRON,.11,Vector3(0,0,a))
		frame.rod(p+Vector3.BACK*.3,p+Vector3.BACK*.47,.21,INK,6)
		if j%6==0: frame.rod(AXLE+dir*2.4,AXLE+dir*9.38,.31,INK,8)
	frame.rod(AXLE+Vector3.FORWARD,AXLE+Vector3.BACK*1.35,2.92,INK,32)
	_ring(frame,AXLE+Vector3.BACK*1.4,2.77,.31,.29,GOLD)
	_sign(AXLE+Vector3.BACK*1.64,"13",.064)
	for s: float in SIDES:
		frame.plate(Vector3(17.*s,14.4,-1.7),Vector3(11.9,29.,3.45),IRON)
		frame.plate(Vector3(14.*s,11.9,.36),Vector3(4.,22.,1.63),RUST,.35)
		for j in 3:
			var x := s*(17.1+1.91*j)
			frame.rod(Vector3(x,0,0),Vector3(x,28,0),.78,STEEL if j==1 else INK,12)
			for y: float in [1.2,6.,15.,20.]:
				frame.rod(Vector3(x,y,0),Vector3(x,y+.44,0),.95,IRON,12)
		for j in 6:
			frame.plate(Vector3(14.*s,5.6+j*2.35,1.14),Vector3(3.1,1.42,.4),INK,.1)
			lamps.plate(Vector3(14.*s,5.6+j*2.35,1.38),Vector3(2.71,.19,.08),Color("ffab48"))
		frame.plate(Vector3(16.*s,2.5,-.51),Vector3(12.,5.,1.),INK)
		frame.rod(Vector3(17.*s,3.,.82),Vector3(s*10.,7.4,1.36),.62,IRON,8)
	frame.plate(Vector3(0,26.,-1.),Vector3(42.,5.,2.),INK)
	frame.plate(Vector3(0,1.27,-.67),Vector3(26.,2.57,1.38),IRON)
	_rail(0.,2.55,.85,23.)

func _rail(x: float, y: float, z: float, width: float) -> void:
	var count := ceili(width/3.)
	for h: float in [.62,1.27]:
		frame.plate(Vector3(x,y+h,z),Vector3(width,.085,.098),GOLD)
	for i in count+1:
		frame.plate(Vector3(x+width*(float(i)/count-.5),y+.63,z),Vector3(.1,1.33,.1),STEEL)

func _dispatch() -> void:
	frame.plate(Vector3(0,15.,-3.1),Vector3(48.,30.,2.),INK)
	# Serrated rolling shutter, with one large direction mark.
	for i in 12:
		frame.plate(Vector3(0,.4+i*.8,-.52),Vector3(18.,.77,.5),IRON,.07)
	for s: float in SIDES:
		frame.plate(Vector3(9.7*s,5.,-.46),Vector3(1.48,10.,1.16),GOLD,.11)
		frame.plate(Vector3(12.4*s,13.,-.26),Vector3(3.12,26.,2.52),IRON,.17)
		lamps.plate(Vector3(s*9.17,5.,.18),Vector3(.21,8.9,.12),Color("ffb050"))
		for j in 3:
			frame.plate(Vector3(5.4*s,4.7+j*1.35,-.21),Vector3(4.,.58,.08),GOLD,.01,Vector3(0,0,-.52*s))
		for j in 4:
			var x := s*(14.9+j*2.)
			frame.rod(Vector3(x,0,-1.2),Vector3(x,24,-1.2),.93,STEEL if j==1 else IRON)
		frame.rod(Vector3(12.*s,4.,1.),Vector3(12.*s,9.7,4.36),.61,STEEL,8)
		frame.plate(Vector3(17.6*s,5.,-.37),Vector3(6.,10.,.79),INK)
		for j in 8:
			frame.plate(Vector3(17.66*s,2.4+j*.83,.066),Vector3(5.2,.53,.27),IRON,.03,Vector3(.31,0,0))
		for y: float in [10.82,21.3]:
			frame.plate(Vector3(18.5*s,y,1.),Vector3(9.,1.1,3.8),IRON,.16)
			_rail(18.5*s,y+.57,2.77,8.9)
	_sign(Vector3(0,4.97,-.21),"13",.118,PALE)
	frame.plate(Vector3(0,10.36,2.),Vector3(29.,1.78,5.94),INK,.24)
	frame.plate(Vector3(0,10.49,4.97),Vector3(27.5,1.33,.26),GOLD)
	frame.plate(Vector3(0,13.8,1.54),Vector3(26.,5.72,4.4),IRON,.29)
	# A projecting row of blue-green observation windows, split into three bays.
	for j in 13:
		var x := 1.94*(j-6)
		lamps.plate(Vector3(x,14.4,3.91),Vector3(1.76,3.23,.27),Color("56a5b0") if j%5 else Color("98cac4"))
		frame.plate(Vector3(x,15.21,4.1),Vector3(2.,.09,.24),INK)
		lamps.plate(Vector3(x,15.78,4.06),Vector3(1.56,.124,.11),LIGHT)
		if j%4==0: frame.plate(Vector3(x,13.23,4.22),Vector3(1.08,.88,.51),INK)
	for j in 4:
		frame.plate(Vector3((j-1.5)*7.76,14.36,4.21),Vector3(.45,4.11,.58),GOLD)
	_rail(0.,11.18,4.86,28.6)
	frame.plate(Vector3(0,17.,1.9),Vector3(28.,1.78,6.5),INK,.27)
	_sign(Vector3(0,17.,5.19),"ДИСПЕТЧЕРСКАЯ",.025)
	for s: float in SIDES:
		lamps.plate(Vector3(9.5*s,17.,5.21),Vector3(5.6,.16,.12),LIGHT)
		frame.plate(Vector3(10.3*s,21.65,0),Vector3(3.,8.,3.),STEEL,.34)
	for j in 15:
		frame.plate(Vector3(0,18.3+j*.58,-.34),Vector3(17.,.33,1.9),IRON,.02,Vector3(-.26,0,0))

func _reservoir(twin: bool) -> void:
	# Two competing silhouettes at the bends. Both have a solid crash rail
	# at the exact diagonal limit of the playable floor.
	frame.plate(Vector3(0,14.5,-5.33),Vector3(24.,30.,1.2),INK)
	frame.plate(Vector3(0,1.26,-.64),Vector3(23.,2.62,1.28),IRON,.17)
	for j in 13:
		var x := (j-6)*1.71
		frame.plate(Vector3(x,1.04,.02),Vector3(.78,1.53,.042),GOLD,.01,Vector3(0,0,-.51))
	for s: float in SIDES:
		frame.plate(Vector3(10.*s,13.,-1.59),Vector3(2.1,26.,3.18),IRON,.28)
		lamps.plate(Vector3(10.*s,3.84,.027),Vector3(.37,2.,.067),LIGHT)
	for j in (2 if twin else 1):
		var x := 4.42*(2*j-1) if twin else 0.
		var r := 3.78 if twin else 5.85
		var p := Vector3(x,0,-r)
		frame.rod(p,p+Vector3.UP*18.,r,IRON if twin else RUST,16)
		frame.rod(p+Vector3.UP*18.,p+Vector3.UP*21.1,r,STEEL,16,r*.56)
		frame.rod(p+Vector3.UP*21.,p+Vector3.UP*27.,r*.56,INK,16)
		for y: float in [3.2,6.,14.7,17.4]:
			frame.rod(p+Vector3.UP*y,p+Vector3.UP*(y+.44),r+.15,INK,16)
		frame.rod(p+Vector3.UP*11.3,p+Vector3.UP*14.1,r+.04,GOLD if twin else PALE,16)
		var plate := 4.06 if twin else 6.88
		frame.plate(Vector3(x,12.7,.03),Vector3(plate,1.98,.17),INK,.07)
		_sign(Vector3(x,12.7,.17),("Б–%d"%(j+1)) if twin else "ЗЕНИТ",.028,PALE)
		for s: float in SIDES:
			var pipe := Vector3(x+r*.75*s,0.,-.43)
			frame.rod(pipe,pipe+Vector3.UP*18.5,.36,STEEL,8)
			frame.rod(pipe+Vector3.UP*18.5,p+Vector3.UP*19.7,.35,IRON,8)
			for y: float in [4.1,8.8,15.1]:
				frame.rod(pipe+Vector3.UP*y,pipe+Vector3.UP*(y+.41),.53,GOLD,8)
	frame.plate(Vector3(0,7.26,1.),Vector3(22.8,.73,3.),IRON,.11)
	_rail(0.,7.64,2.47,22.7)
	for j in 5:
		frame.rod(Vector3(4.5*j-9.,5.44,-.13),Vector3(4.5*j-9.,7.17,2.24),.19,STEEL,6)
		lamps.plate(Vector3(4.5*j-9.,6.85,1.7),Vector3(2.29,.17,.48),Color("ffce7c"))

func _gallery(side: float) -> void:
	frame.plate(Vector3(0,15.,-3.1),Vector3(79.,30.,2.),INK)
	_alcove(-35.5*side,5.)
	_alcove(28.*side,20.)
	_alcove(-8.*side,7.)
	# High band of windows, with vertical mullions and deep recesses.
	for j in 6:
		var x := 12.*j-30.
		frame.plate(Vector3(x,23.1,-.28),Vector3(12.,7.65,1.88),IRON)
		frame.plate(Vector3(x,23.1,.53),Vector3(10.6,6.1,.69),INK)
		for k in 5:
			var pane := x+(k-2)*1.95
			lamps.plate(Vector3(pane,23.2,.95),Vector3(1.76,5.51,.19),Color("82adae") if (k+j)%5 else Color("4e706e"))
			lamps.plate(Vector3(pane,21.5,1.07),Vector3(1.76,1.62,.12),Color("c4d8c9"))
		frame.plate(Vector3(x,22.37,1.18),Vector3(10.3,.19,.33),INK)
		frame.plate(Vector3(x,24.13,1.18),Vector3(10.3,.19,.33),INK)
		frame.plate(Vector3(x,20.2,1.42),Vector3(11.4,.51,3.8),IRON,.08)
	for j in 7:
		var x := j*12.-36.
		frame.plate(Vector3(x,23.27,1.05),Vector3(1.57,9.,3.04),IRON,.19)
		frame.rod(Vector3(x,20.,2.15),Vector3(x,26.8,11.),.48,STEEL,8)
		for s: float in SIDES:
			frame.rod(Vector3(x,20.4,2.1),Vector3(x+5.88*s,25.9,1.65),.23,IRON,6)
	for j in 2:
		var y := 17.45+j*1.36
		frame.rod(Vector3(-37.,y,.21),Vector3(37.,y,.21),.61,STEEL if j else RUST,12)
		for k in 13:
			var x := k*6.-36.
			frame.rod(Vector3(x-.17,y,.21),Vector3(x+.17,y,.21),.73,INK,12)

func _alcove(x: float, width: float) -> void:
	frame.plate(Vector3(x,8.35,-1.03),Vector3(width,17.,1.12),IRON)
	frame.plate(Vector3(x,1.14,-.28),Vector3(width,2.3,.64),INK)
	for s: float in SIDES:
		var u := x+(width*.5-.8)*s
		frame.plate(Vector3(u,8.22,-.18),Vector3(1.43,16.7,.62),STEEL,.13)
		frame.plate(Vector3(u,1.9,-.08),Vector3(1.63,3.9,.26),GOLD,.09)
		frame.rod(Vector3(u,3.6,.01),Vector3(u,7.23,2.34),.28,IRON,6)
		lamps.plate(Vector3(u,4.6,.18),Vector3(.34,2.6,.15),LIGHT)
	for j in 5:
		frame.plate(Vector3(x,2.46+j*.88,-.14),Vector3(width-3.76,.49,.56),INK,.07,Vector3(.37,0,0))
	frame.plate(Vector3(x,7.56,1.),Vector3(width,.79,3.18),IRON,.08)
	lamps.plate(Vector3(x,7.05,2.36),Vector3(width*.65,.19,.16),Color("ffcc83"))
	_rail(x,7.96,2.5,width-.32)
	for j in 3:
		frame.rod(Vector3(x-width*.45,11.45+j*1.8,.12),Vector3(x+width*.45,11.45+j*1.8,.12),.76,STEEL if j==1 else INK,10)
		for s: float in SIDES:
			var u := x+width*.28*s
			frame.rod(Vector3(u-.22,11.45+j*1.8,.12),Vector3(u+.22,11.45+j*1.8,.12),.89,GOLD,10)

func _roof() -> void:
	frame.plate(Vector3(0,30.,0),Vector3(84.,1.,116.),INK)
	for side: float in SIDES:
		# The lower pair of rails are the blade tips' actual inverted runway.
		for x: float in [12.4,17.4]:
			frame.plate(Vector3(side*x,Rig.DECK+.44,0),Vector3(.66,.87,108.),STEEL)
			frame.plate(Vector3(side*x,Rig.DECK+.1,0),Vector3(1.32,.19,108.),INK)
			frame.plate(Vector3(side*x,Rig.DECK+.9,0),Vector3(1.45,.17,108.),IRON)
		for j in 4:
			frame.plate(Vector3(side*(4.+j*7.9),29.1,0),Vector3(.4,.96,111.),IRON)
	# Each service cabinet hangs from a crossbar spanning the inner rail.
	for pad: Vector3 in Plant.PADS:
		frame.plate(pad+Vector3.UP*20.,Vector3(3.92,.49,.98),IRON,.08)
		for s: float in SIDES:
			frame.plate(pad+Vector3(s*1.18,19.65,0),Vector3(.52,.81,.62),GOLD,.09)
	for j in 9:
		var z := j*12.-48.
		# Keep the middle of the ceiling clear up to the winch height.
		frame.plate(Vector3(0,27.75,z),Vector3(79.,1.5,1.72),IRON,.15)
		frame.plate(Vector3(0,26.94,z),Vector3(79.,.23,2.35),STEEL)
		for side: float in SIDES:
			frame.rod(Vector3(side*39.,20.,z),Vector3(side*20.,27.,z),.73,IRON,8)
			frame.rod(Vector3(side*39.,18.87,z),Vector3(side*20.,25.87,z),.32,STEEL,6)
			frame.plate(Vector3(side*15.,20.47,z),Vector3(7.5,1.05,1.66),IRON,.18)
			for x: float in [12.4,17.4]:
				frame.rod(Vector3(x*side,20.82,z),Vector3(x*side,27.,z),.39,INK,6)
				frame.rod(Vector3(x*side,21.,z),Vector3(x*side,21.79,z),.55,GOLD,8)
			if j%2==1:
				frame.plate(Vector3(side*24.,23.38,z),Vector3(10.1,.69,2.3),INK,.14)
				for s: float in SIDES:
					lamps.plate(Vector3(side*24.,22.98,z+s*.55),Vector3(8.64,.18,.39),LIGHT)

func power(level: float) -> void:
	for material in [coating,glow,draft,haze]:
		material.set_shader_parameter("night",level)
	for signboard in signs:
		var colour: Color = signboard.get_meta("lit")
		signboard.modulate = colour.lerp(Color("030711"),smoothstep(.7,1.,level))

func animate(dt: float, seconds: float, online: bool, load: float) -> void:
	# The flywheel coasts to a stop on blackout. A surge or a halted
	# conveyor changes the draft and the temperature behind the blades.
	rpm = move_toward(rpm,load if online else 0.,dt*(.68 if online else .31))
	rotor.rotation.z = fposmod(rotor.rotation.z+dt*rpm*.65,TAU)
	heat = move_toward(heat,clampf(load-.82,0.,1.) if online else 0.,dt*.87)
	haze.set_shader_parameter("clock",seconds)
	draft.set_shader_parameter("clock",seconds)
	draft.set_shader_parameter("heat",heat)
	coating.set_shader_parameter("heat",heat)
