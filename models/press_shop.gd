extends Node3D
## All movement is driven by the encounter. A paused or replayed stroke gives
## exactly the same ram extension, cable payout and warning lights.
const Art = preload("res://art.gd")
const Rig = preload("res://models/kuzma.gd")
const Batch = preload("res://models/mesh_builder.gd")
const Bot = preload("res://models/bots.gd")
const DARK := Color("111923")
const FRAME := Color("334558")
const STEEL := Color("70889c")
const CHROME := Color("bfd2df")
const OCHRE := Color("e49f32")
const STRIPE := Color("ffce68")
const SIDES := [-1.,1.]
const GLAND := 18.65
const SEAT := 2.35
const STAGES := 3

class Head:
	var station: Node3D
	var shoe: MeshInstance3D
	var sleeves: Array[MeshInstance3D] = []
	var lamps: MeshInstance3D

var heads: Array[Head] = []
var bridge: MeshInstance3D
var trolley: MeshInstance3D
var drum: MeshInstance3D
var cable: MeshInstance3D
var magnet: MeshInstance3D
var beacons: MeshInstance3D
var bundle: MeshInstance3D
var scrap: Array[MeshInstance3D] = []

func build(art: Art) -> void:
	var crown := _crown()
	var die := _shoe()
	var lights := _indicators()
	var cylinders: Array[ArrayMesh] = []
	for i in STAGES: cylinders.append(_sleeve(i))
	for index in 2:
		var head := Head.new()
		head.station = art.group(self)
		head.station.hide()
		Rig.part(head.station,crown,"Crown")
		for mesh in cylinders:
			head.sleeves.append(Rig.part(head.station,mesh,"Stage"))
		head.shoe = Rig.part(head.station,die,"Crosshead")
		head.lamps = Rig.part(head.shoe,lights,"Warning")
		for side: float in SIDES:
			var id := art.sign3(head.shoe,Vector3(0,1.19,5.19*side),"ПРЕСС   0%d"%(index+1),STRIPE,.011)
			if side<0.: id.rotation.y = PI
			id.shaded = true
		heads.append(head)
	_build_crane()

func press(index: int, centre: Vector3, height: float, warning: float, hot: bool) -> void:
	var head := heads[index]
	head.station.position = centre
	head.station.show()
	head.shoe.position.y = height
	# Three rigid, overlapping stages. The gland and end seals never stretch.
	for i in STAGES:
		head.sleeves[i].position.y = lerpf(GLAND,height+SEAT,float(i+1)/STAGES)
	_signal(head.lamps,warning,hot)

func crane(at: Vector3, cargo: Vector3, loaded: bool, warning: float, lower := 0.) -> void:
	bridge.position = Vector3(0,at.y,at.z)
	bridge.show()
	trolley.position = Vector3(at.x,0,0)
	bundle.visible = cargo.y>=0.
	bundle.position = cargo
	# Spreader stays with the hoist when the magnetic grip is released.
	magnet.position = cargo+Vector3.UP*1.5 if loaded else at
	if not loaded: magnet.position.y = lerpf(at.y-3.7,3.,lower)
	magnet.show()
	var end := magnet.position+Vector3.UP*1.19
	var span := at-Vector3.UP*.43-end
	cable.transform = Transform3D(Basis(Vector3.RIGHT,span,Vector3.BACK),end)
	cable.show()
	drum.rotation.x = span.length()/.61
	_signal(beacons,warning,not loaded and bundle.visible)

func _signal(lamps: MeshInstance3D, warning: float, hot: bool) -> void:
	lamps.visible = warning>0. or hot
	if not lamps.visible: return
	var urgent := hot or warning>.7
	var pulse := hot or fposmod(warning*3.5,1.)<.7
	var tint := Rig.RED if urgent else STRIPE
	lamps.material_override = Bot._glow(tint if pulse else tint.darkened(.54))

func _crown() -> ArrayMesh:
	var b := Batch.new()
	b.plate(Vector3(0,22.,0),Vector3(12.2,2.4,11.8),FRAME,.46)
	b.plate(Vector3(0,20.53,0),Vector3(10.3,.74,10.3),DARK,.18)
	b.rod(Vector3(0,GLAND,0),Vector3(0,21.,0),2.37,FRAME,16)
	b.rod(Vector3(0,GLAND,0),Vector3(0,GLAND+.51,0),2.56,OCHRE,16)
	for x: float in SIDES:
		b.plate(Vector3(4.21*x,23.51,0),Vector3(2.,2.8,11.),STEEL,.21)
		# Tie the crown into the lengthwise roof girders.
		for z: float in SIDES:
			b.plate(Vector3(4.21*x,26.86,3.64*z),Vector3(1.46,4.52,1.46),FRAME,.14)
			b.plate(Vector3(4.21*x,25.15,3.64*z),Vector3(1.78,.52,1.78),OCHRE,.092)
			var stem := Vector3(3.64*x,GLAND,3.64*z)
			b.rod(stem,stem+Vector3.UP*2.7,.87,STEEL,10)
			b.rod(stem,stem+Vector3.UP*.44,1.04,DARK,10)
			b.rod(stem+Vector3.UP*.44,stem+Vector3.UP*.79,1.04,OCHRE,10)
			var elbow := Vector3(5.58*x,19.5,3.64*z)
			b.rod(elbow,elbow+Vector3.UP*1.64,.18,DARK,7)
			b.rod(elbow,stem+Vector3.UP*.85,.18,STEEL,7)
	return b.bake()

func _sleeve(index: int) -> ArrayMesh:
	var b := Batch.new()
	var radius := 2.04-index*.37
	var guide := .7-index*.14
	b.rod(Vector3.ZERO,Vector3.UP*5.87,radius,STEEL if index==0 else CHROME,16)
	b.rod(Vector3.ZERO,Vector3.UP*.39,radius+.19,DARK,16)
	b.rod(Vector3.UP*.13,Vector3.UP*.28,radius+.21,OCHRE,16)
	for x: float in SIDES:
		for z: float in SIDES:
			var pin := Vector3(3.64*x,0,3.64*z)
			b.rod(pin,pin+Vector3.UP*5.87,guide,CHROME,10)
			b.rod(pin,pin+Vector3.UP*.35,guide+.09,FRAME,10)
	return b.bake()

func _shoe() -> ArrayMesh:
	var b := Batch.new()
	b.plate(Vector3(0,.27,0),Vector3(10.4,.54,10.4),STEEL,.1)
	b.plate(Vector3(0,1.,0),Vector3(10.1,1.26,10.1),DARK,.28)
	b.plate(Vector3(0,1.93,0),Vector3(10.36,.74,10.36),OCHRE,.22)
	b.rod(Vector3.UP*2.2,Vector3.UP*SEAT,2.77,FRAME,16)
	for j in 4:
		b.frame = Basis(Vector3.UP,j*PI*.5)
		var pin := Vector3(3.64,2.16,3.64)
		b.rod(pin,pin+Vector3.UP*.25,.95,DARK,10)
		b.plate(Vector3(0,1.16,5.06),Vector3(3.94,.97,.18),FRAME,.07)
		# Thick corner cheeks with paired downward-sloping safety stripes.
		for side: float in SIDES:
			b.plate(Vector3(side*3.6,1.17,4.92),Vector3(2.61,1.43,.46),OCHRE,.1)
			for i in 3:
				b.plate(Vector3(side*(2.94+.67*i),1.18,5.16),Vector3(.32,1.31,.046),DARK,.01,Vector3(0,0,-.52*side))
			b.rod(Vector3(side*1.71,1.18,5.1),Vector3(side*1.71,1.18,5.18),.124,STEEL,6)
		# Recessed die pattern on the underside, visible from the driver's seat.
		for i in 4:
			b.plate(Vector3(-3.3+2.2*i,.044,4.03),Vector3(2.08,.11,1.31),FRAME)
	b.frame = Basis.IDENTITY
	b.rod(Vector3.DOWN*.019,Vector3.UP*.14,3.04,DARK,12)
	b.rod(Vector3.DOWN*.03,Vector3.UP*.09,2.48,STEEL,12)
	return b.bake()

func _indicators() -> ArrayMesh:
	var b := Batch.new()
	for j in 4:
		b.frame = Basis(Vector3.UP,j*PI*.5)
		b.plate(Vector3(0,.61,5.135),Vector3(4.03,.12,.12),STRIPE)
		for side: float in SIDES:
			b.plate(Vector3(side*3.63,-.018,4.07),Vector3(1.49,.045,.22),STRIPE)
		b.plate(Vector3(.65,-.04,0),Vector3(.64,.04,.26),STRIPE)
	return b.bake()

func _build_crane() -> void:
	bridge = Rig.part(self,_girder(),"Gantry")
	bridge.hide()
	trolley = Rig.part(bridge,_truck(),"Trolley")
	drum = Rig.part(trolley,_drum(),"Winch")
	drum.position.y = -.43
	var ropes := Batch.new()
	for x: float in SIDES:
		for z: float in SIDES:
			var p := Vector3(x*1.04,0,z*.57)
			ropes.rod(p,p+Vector3.UP,.071,CHROME,6)
	cable = Rig.part(self,ropes.bake(),"Ropes")
	cable.hide()
	magnet = Rig.part(self,_magnet(),"Magnet")
	magnet.hide()
	var bulbs := Batch.new()
	for i in 8:
		bulbs.frame = Basis(Vector3.UP,i*TAU/8.)
		bulbs.plate(Vector3(0,.51,1.95),Vector3(.99,.23,.13),STRIPE,.039)
	beacons = Rig.part(magnet,bulbs.bake(),"Overload")
	bundle = Rig.part(self,_cargo(),"Billets")
	bundle.hide()
	# The bands snap at impact. Each of the six sections breaks in two.
	var b := Batch.new()
	b.plate(Vector3.ZERO,Vector3(.22,1.08,2.37),FRAME,.04)
	for side: float in SIDES:
		b.plate(Vector3(0,side*.54,0),Vector3(1.41,.2,2.37),STEEL,.045)
		b.plate(Vector3(0,side*.65,.47),Vector3(1.45,.055,.29),OCHRE)
	var section := b.bake()
	for i in 12:
		var fragment := Rig.part(self,section,"Offcut")
		fragment.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fragment.hide()
		scrap.append(fragment)

func scatter(centre: Vector3, elapsed: float) -> void:
	# Solve the ballistic arc up to the floor, then a short damped bounce.
	# Poses are a pure function of encounter time, including on pause.
	if elapsed>=2.6:
		for part in scrap:
			if part.visible: part.hide()
		return
	for i in scrap.size():
		var piece := scrap[i]
		var side := -1. if i<6 else 1.
		var start := centre+Vector3((i%3-1)*1.76,.71 if i%6>2 else -.71,1.29*side)
		var rise := 3.2+1.12*(i%4)
		var land := (rise+sqrt(rise*rise+36.*maxf(0.,start.y-.65)))/18.
		var t := elapsed-land
		piece.visible = t<.62
		if not piece.visible: continue
		var forward := Vector3((i%3-1)*.86+sin(2.4*i)*.31,0,side).normalized()
		var travel := elapsed if t<0. else land+.38*t
		piece.position = start+forward*(4.+.91*(i%5))*travel
		piece.position.y = start.y+rise*elapsed-9.*elapsed*elapsed if t<0. else .65+maxf(0.,3.2*t-9.*t*t)
		piece.rotation = Vector3(2.8*side,(i%3-1)*1.2,1.7*sin(i*8.))*travel
		piece.scale = Vector3.ONE*(1.-smoothstep(.27,.63,t))

func _girder() -> ArrayMesh:
	var b := Batch.new()
	for side: float in SIDES:
		var z := 2.45*side
		# Two open trusses leave a slot between them for the cable drum.
		for y: float in [-.94,.39]:
			b.plate(Vector3(0,y,z),Vector3(65.,.39,.72),FRAME,.075)
		b.plate(Vector3(0,-.7,z-side*.24),Vector3(65.,.11,.63),CHROME)
		for j in 28:
			var a := Vector3(-32.2+2.3*j,-.86 if j%2==0 else .38,z)
			b.rod(a,Vector3(a.x+2.3,-.48-a.y,z),.18,STEEL,5)
		for x: float in SIDES:
			b.plate(Vector3(31.52*x,-.29,z),Vector3(2.4,1.76,1.1),OCHRE,.17)
			b.plate(Vector3(31.52*x,3.55,z),Vector3(.89,6.65,.94),FRAME,.12)
			b.rod(Vector3(31.52*x,.16,z),Vector3(28.7*x,2.3,z),.24,STEEL,6)
		b.plate(Vector3(side*31.52,-.35,0),Vector3(1.02,1.21,4.94),DARK,.1)
	return b.bake()

func _truck() -> ArrayMesh:
	var b := Batch.new()
	b.plate(Vector3(0,.27,0),Vector3(5.2,.51,4.3),DARK,.13)
	for side: float in SIDES:
		b.plate(Vector3(2.23*side,-.44,0),Vector3(1.08,1.84,4.06),OCHRE,.22)
		b.plate(Vector3(2.33*side,-1.31,0),Vector3(1.33,.27,4.18),FRAME,.065)
		b.plate(Vector3(0,-.47,side*3.),Vector3(5.77,1.23,.52),OCHRE,.13)
		b.plate(Vector3(0,-.63,side*3.23),Vector3(3.64,.54,.11),DARK,.04)
		for i in 5:
			b.plate(Vector3(-1.23+.61*i,-.62,3.3*side),Vector3(.25,.5,.06),STRIPE,.011,Vector3(0,0,-.56))
		for z: float in SIDES:
			var p := Vector3(2.12*side,-.15,3.21*z)
			b.rod(p,p+Vector3.BACK*z*.3,.47,DARK,10)
			b.rod(p,p+Vector3.BACK*z*.36,.24,CHROME,8)
		b.rod(Vector3(2.54*side,-.43,0),Vector3(2.94*side,-.43,0),.63,FRAME,12)
		b.rod(Vector3(2.94*side,-.43,0),Vector3(3.06*side,-.43,0),.45,DARK,12)
	return b.bake()

func _drum() -> ArrayMesh:
	var b := Batch.new()
	b.rod(Vector3.LEFT*1.9,Vector3.RIGHT*1.9,.61,STEEL,14)
	for i in 11:
		var x := Vector3.RIGHT*(i-5)*.24
		b.rod(x,x+Vector3.RIGHT*.11,.64,DARK,12)
	for side: float in SIDES:
		b.rod(Vector3.RIGHT*side*1.42,Vector3.RIGHT*side*1.57,.79,OCHRE,14)
		b.plate(Vector3(1.51*side,-.75,0),Vector3(.17,.13,.31),STRIPE)
	return b.bake()

func _magnet() -> ArrayMesh:
	var b := Batch.new()
	b.rod(Vector3.ZERO,Vector3.UP*.36,2.12,DARK,16)
	b.rod(Vector3.UP*.34,Vector3.UP*.72,1.92,OCHRE,16)
	b.rod(Vector3.UP*.72,Vector3.UP*1.14,1.87,FRAME,16,1.26)
	for x: float in SIDES:
		b.plate(Vector3(x*1.04,1.08,0),Vector3(.36,.34,1.57),STEEL,.067)
		for z: float in SIDES:
			b.rod(Vector3(x*1.04,1.21,z*.57),Vector3(x*1.04,1.36,z*.57),.138,DARK,8)
	return b.bake()

func _cargo() -> ArrayMesh:
	# Two courses of rolled I-beams. The gaps between flanges stay open so
	# the stack reads as heavy stock from either end of the hall.
	var b := Batch.new()
	for side: float in SIDES:
		for i in 3:
			var p := Vector3((i-1)*1.76,side*.71,0)
			b.plate(p,Vector3(.28,1.28,5.08),FRAME,.053)
			for y: float in SIDES:
				b.plate(p+Vector3.UP*y*.57,Vector3(1.64,.24,5.08),STEEL,.047)
		for z: float in SIDES:
			b.plate(Vector3(0,side*1.44,z*1.66),Vector3(5.4,.12,.43),OCHRE,.023)
			b.plate(Vector3(side*2.64,0,z*1.66),Vector3(.12,2.88,.43),OCHRE,.023)
			b.plate(Vector3(side*2.65,-.08,z*1.66),Vector3(.13,.43,.59),DARK,.03)
	return b.bake()
