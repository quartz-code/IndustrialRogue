extends "res://models/depot.gd"
# Static, shared batches. Roof trusses and outer shell leave the skylight key unoccluded.
const LAMP:=Color("d4faff")
const GLASS:=Color("699eb0")
const ZINC:=Color("aabbbe")
const PALE:=Color("ecdebb")
const DEEP:=Color("141c2b")
static var geometry:={}

static func install(a,parent:Node3D,key:String,shadow:=false) -> MeshInstance3D:
	if not geometry.has(key):
		var builder:=new()
		builder.call(key)
		geometry[key]=builder.bake()
	var body:=MeshInstance3D.new()
	body.mesh=geometry[key]
	a.surface(body,Color.WHITE,"facility")
	if not shadow: body.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(body)
	return body

static func equipment(a,parent:Node3D,number:int) -> void:
	for kit in [preload("res://assets/models/trolley.res"),preload("res://assets/models/compressor.res")]:
		var cart:=MeshInstance3D.new()
		parent.add_child(cart)
		cart.mesh=kit
		cart.position=Vector3(4.5,0,2.61 if kit.get_aabb().size.y>2 else -.48)
		cart.rotation.y=-PI/2
		cart.visibility_range_end=21
		cart.visibility_range_end_margin=1.5
		a.surface(cart,Color.WHITE,"workshop")
		var bounds:AABB=kit.get_aabb()
		obstacle(a,parent,cart.position+cart.basis*bounds.get_center(),Vector3(bounds.size.z,bounds.size.y,bounds.size.x))
	install(a,parent,"bench")
	var label:Label3D=a.sign3(parent,Vector3(4.468,2.185,2.61),"ЗН   /   ИНСТРУМЕНТ   %02d"%number,PALE,.0012)
	label.rotation.y=-PI/2
	label.visibility_range_end=9
	if number==7:
		install(a,parent,"solo_roof")
		a.sign3(parent,Vector3(0,4.35,-8.49),"СЕКТОР   07   •   УЧАСТОК ВОССТАНОВЛЕНИЯ",a.WHITE,.0034)
		a.sign3(parent,Vector3(-5.41,2.37,0),"ЗЕНИТ     /     07",PALE,.007).rotation.y=-PI/2
		install(a,parent,"winch").position=Vector3(1.37,4.49,2.6)

static func hall(a,root:Node3D) -> void:
	install(a,root,"shell")
	install(a,root,"bridge")
	install(a,root,"winch").position=Vector3(-2.2,4.89,0)
	for s in [-1,1]:
		obstacle(a,root,Vector3(14.49*s,3,0),Vector3(.58,7,28))
		obstacle(a,root,Vector3(0,3,13.8*s),Vector3(30,7,.4))
		for z in [-7,7]:
			var r:=PI if s==1 else 0.
			var gate:Label3D=a.sign3(root,Vector3(z,4.43,13.48*s),"↑   ШЛЮЗ    /    %02d"%((1 if z<0 else 2)+(2 if s>0 else 0)),PALE,.007)
			gate.rotation.y=r
			poster(root,Vector3(z+3.99,2.74,13.52*s),r)
		var title:Label3D=a.sign3(root,Vector3(0,3.54,13.45*s),"З Е Н И Т",PAINT,.013)
		title.rotation.y=PI if s==1 else 0.
		var motto:Label3D=a.sign3(root,Vector3(0,2.82,13.44*s),"СДАЙ ЛОМ  •  ПОЛУЧИ ФРОНТ" if s==1 else "РЕМОНТ ОПЛАЧИВАЕТ ПРОИЗВОДСТВО",PALE,.0039)
		motto.rotation.y=title.rotation.y
		for z in [-10,0,10]:
			var sign_node:Label3D=a.sign3(root,Vector3(14.22*s,2.93,z),"⚠   380 В" if z else "СЛУЖЕБНЫЙ ВХОД",PAINT,.0038)
			sign_node.rotation.y=-s*PI/2

# Square section for construction steel and distant trim. Use chamfers on hero parts.
func beam(p:Vector3,size:Vector3,c:Color,angle:=0.) -> void:
	plate(p,size,c,0.,Vector3(0,0,angle))

func shell() -> void:
	beam(Vector3(0,6.65,0),Vector3(30,.3,28),DEEP)
	for s in [-1,1]:
		var z:float=13.88*s
		beam(Vector3(0,3.22,z),Vector3(30,6.5,.18),BLUE)
		beam(Vector3(0,1.16,13.76*s),Vector3(30,2.32,.08),DARK)
		beam(Vector3(0,2.28,13.69*s),Vector3(30,.22,.11),RUST)
		for j in 30:
			beam(Vector3(j-14.5,5.63,13.74*s),Vector3(.94,1.04,.16),GLASS if j%4 else STEEL)
		for j in [-12,-7,-2,2,7,12]:
			beam(Vector3(j,5.6,13.59*s),Vector3(.14,1.72,.28),DARK)
		beam(Vector3(0,3.33,13.64*s),Vector3(5.3,1.73,.19),DEEP)
		for x in [-7,7]:
			for i in 11:
				beam(Vector3(x,.182+i*.368,13.69*s),Vector3(5.34,.351,.094),STEEL if i!=6 else RUST)
			for i in range(-2,3):
				plate(Vector3(x+i*.95,2.024,13.61*s),Vector3(.81,.256,.1),DARK)
				beam(Vector3(x+i*.95,2.024,13.55*s),Vector3(.71,.189,.04),GLASS)
			beam(Vector3(x,4.41,13.66*s),Vector3(5.92,.74,.29),DEEP)
			beam(Vector3(x,4.027,13.49*s),Vector3(5.3,.054,.084),LAMP)
			for t in [-1,1]:
				beam(Vector3(x+t*2.83,2,13.61*s),Vector3(.32,4,.34),PAINT)
				for k in 6:
					beam(Vector3(x+t*2.83,.32+.61*k,13.424*s),Vector3(.356,.237,.04),DARK,t*.47)
		offset=Vector3(s*.9,0,0)
		beam(Vector3(s*13.9,3.22,0),Vector3(.2,6.5,28),DARK)
		for j in 14:
			var p:=Vector3(13.708*s,0,2*j-13)
			beam(p+Vector3.UP*2.07,Vector3(.14,4.14,1.961),BLUE if j%3 else STEEL)
			beam(p+Vector3.UP*5.16,Vector3(.123,1.68,1.86),GLASS)
			beam(p+Vector3.UP*1.12,Vector3(.179,.22,1.96),RUST)
		for j in [-12,-7,-3,3,7,12]:
			beam(Vector3(13.48*s,3.24,j),Vector3(.35,6.48,.41),DEEP)
			beam(Vector3(13.328*s,.69,j),Vector3(.13,1.38,.47),PAINT)
			beam(Vector3(13.29*s,3.48,j),Vector3(.057,3.93,.14),STEEL)
		for j in [-10,0,10]:
			plate(Vector3(13.51*s,1.57,j),Vector3(.29,3.14,2.22),DEEP)
			for t in [-1,1]:
				beam(Vector3(13.344*s,1.34,j+t*.495),Vector3(.052,2.58,.963),STEEL)
				beam(Vector3(13.30*s,1.21,j+t*.151),Vector3(.091,.39,.07),DARK)
				for k in 5:
					beam(Vector3(13.306*s,(1.93 if j else .38)+k*.097,j+t*.495),Vector3(.046,.044,.69),DARK)
		for y in [3.62,3.931]:
			rod(Vector3(s*13.22,y,-13.6),Vector3(s*13.22,y,13.6),.124,RUST if y<3.8 else STEEL,10)
		offset=Vector3.ZERO
		for j in 7:
			var p:=Vector3(s*11.83,5.63,j*4-12)
			rod(p+Vector3.FORWARD*2,p+Vector3.BACK*2,.494,STEEL,14)
			rod(p+Vector3.FORWARD*1.93,p+Vector3.FORWARD*2,.532,DEEP,14)
			beam(p+Vector3.UP*.43,Vector3(.159,.91,.2),DARK)
			beam(Vector3(s*6.6,6.373,p.z),Vector3(13.2,.154,.302),BLUE)
			beam(Vector3(s*8.01,6.471,p.z+1.93),Vector3(2.64,.045,2.88),GLASS)

func bridge() -> void:
	for s in [-1,1]:
		beam(Vector3(12.65*s,5.03,0),Vector3(.49,.29,27),RUST)
		beam(Vector3(0,5.34,.49*s),Vector3(25.74,.65,.32),PAINT)
		beam(Vector3(0,5.01,.49*s),Vector3(25.82,.12,.43),DARK)
		beam(Vector3(0,5.68,.49*s),Vector3(25.82,.11,.44),RUST)
		for i in range(-6,7):
			beam(Vector3(2*i,5.34,.665*s),Vector3(.1,.57,.091),RUST)
			beam(Vector3(2*i,6.02,.52*s),Vector3(.052,.79,.062),PAINT)
		beam(Vector3(0,6.39,.52*s),Vector3(24,.05,.06),PAINT)
		for i in range(7):
			beam(Vector3(s*(9+i*.48),5.34,.659*s),Vector3(.211,.68,.019),DARK,-.44*s)
	for i in [-10,-6,3,8]:
		beam(Vector3(i,4.94,0),Vector3(1.53,.1,1.1),DARK)
		beam(Vector3(i,4.881,0),Vector3(1.4,.039,.41),LAMP)

func winch() -> void:
	plate(Vector3(0,.15,0),Vector3(1.36,.63,1.16),RUST,.09)
	for s in [-1,1]:
		plate(Vector3(0,.13,.58*s),Vector3(1.2,.53,.086),PAINT)
		for j in range(-2,3):
			beam(Vector3(j*.184,.13,.629*s),Vector3(.1,.39,.02),DEEP,.43)
		rod(Vector3(.23*s,0,0),Vector3(.23*s,-.9,0),.029,DEEP)
		rod(Vector3(.17*s,-.87,-.135),Vector3(.17*s,-.87,.135),.182,STEEL,12)
		rod(Vector3(.17*s,-.87,-.157),Vector3(.17*s,-.87,.157),.106,DEEP,10)
	plate(Vector3(0,-1.,0),Vector3(.55,.28,.197),PAINT)
	var path:=[Vector3(0,-1.1,0),Vector3(0,-1.23,0),Vector3(-.133,-1.35,0),Vector3(-.11,-1.49,0),Vector3(.041,-1.54,0),Vector3(.173,-1.45,0),Vector3(.176,-1.365,0)]
	for j in path.size()-1: rod(path[j],path[j+1],.053,STEEL,8)

func solo_roof() -> void:
	for s in [-1,1]:
		for i in 8:
			var p:=Vector3(3.47*s,4.98,2.23*i-7.83)
			beam(p,Vector3(1.12,.084,2.07),BLUE)
			beam(p+Vector3.DOWN*.054,Vector3(.76,.035,1.82),LAMP)
		for i in 4:
			beam(Vector3(s*3,4.19+i*.221,-8.45),Vector3(.28,.11,.26),RUST)
		beam(Vector3(s*2.55,4.286,-8.462),Vector3(.53,.049,.19),LAMP)
	beam(Vector3(-5.227,2.35,0),Vector3(.15,1.22,5.82),RUST)

func bench() -> void:
	# Strip light, rear power strip, ruggedised terminal and safety rails.
	beam(Vector3(-4.68,2.536,0),Vector3(.5,.086,5.86),DARK)
	beam(Vector3(-4.51,2.478,0),Vector3(.12,.047,5.76),LAMP)

	for s in [-1,1]:
		beam(Vector3(3.73,1.46,1+.63*s),Vector3(.12,.96,.074),STEEL)
		beam(Vector3(-4.41,.138,3.063*s),Vector3(1.32,.102,.107),PAINT)
		beam(Vector3(-4.41,.72,3.063*s),Vector3(1.32,.102,.107),PAINT)
		for x in [-4.94,-3.87]:
			beam(Vector3(x,.415,3.063*s),Vector3(.093,.76,.103),PAINT)
	for j in range(7):
		beam(Vector3(3.747,.27+j*.068,1),Vector3(.158,.033,.873),DARK)
	beam(Vector3(3.766,.883,1),Vector3(.16,.152,.98),STEEL)
	for j in 5:
		beam(Vector3(3.681,.898,.77+.126*j),Vector3(.029,.078,.084),PAINT if j<2 else DEEP)

func station_trim() -> void:
	beam(Vector3(4.5,1.946,1),Vector3(1.54,.114,1.49),RUST)
	for z in [-5.,0.,5.]:
		beam(Vector3(0,6.13,z),Vector3(14,.46,.54),BLUE)
		beam(Vector3(0,5.9,z),Vector3(14,.09,.65),DARK)
		for s in [-1,1]:
			beam(Vector3(3.38*s,5.234,z),Vector3(4.42,.112,.522),DARK)
			beam(Vector3(3.38*s,5.162,z),Vector3(4.16,.057,.379),LAMP)
			beam(Vector3(3.38*s,5.17,z+.261),Vector3(4.13,.043,.033),PAINT)
	for s in [-1,1]:
		beam(Vector3(2.31*s,5.07,-3.6),Vector3(.06,.72,.07),STEEL)
		beam(Vector3(2.31*s,5.39,-3.6),Vector3(.11,.12,3.21),DARK)
		for y in [5.95,6.27]:
			rod(Vector3(s*4.75,y,-7),Vector3(s*4.75,y,7),.139,RUST if y<6 else STEEL,10)
		for j in 6:
			var p:=Vector3(s*4.45,5.66,-6.98+2.333*j)
			rod(p,p+Vector3(0,-.216,1.165),.036,DEEP,6)
			rod(p+Vector3(0,-.216,1.165),p+Vector3.BACK*2.333,.036,DEEP,6)
			beam(p+Vector3.UP*.43,Vector3(.056,.9,.084),STEEL)
	for s in [-1,1]:
		beam(Vector3(-4.398,1.96,2.97*s),Vector3(1.34,2.2,.087),DARK)
		beam(Vector3(-4.399,2.85,3.027*s),Vector3(.99,.106,.066),STEEL)
		beam(Vector3(-4.399,1.219,3.027*s),Vector3(.99,.106,.066),STEEL)
	beam(Vector3(-4.89,2.85,0),Vector3(.132,.53,5.93),RUST)
	for j in range(3):
		var z:=j*2-2
		for k in range(4):
			beam(Vector3(-3.661,.172+.221*k,z),Vector3(.081,.201,1.918),RUST if k<3 else PAINT)
			beam(Vector3(-3.591,.205+.221*k,z),Vector3(.079,.041,1.1),ZINC)
		for k in 8:
			beam(Vector3(-4.96,1.189+k*.142,z),Vector3(.08,.034,1.963),BLUE)
	# Ribbed power cabinets face the neighbouring bay.
	for j in 5:
		var z:float=-2.32+j*1.16
		plate(Vector3(-5.372,1.58,z),Vector3(.132,2.9,1.061),BLUE)
		beam(Vector3(-5.47,1.83,z+.37),Vector3(.071,.493,.074),ZINC)
		for k in 5:
			beam(Vector3(-5.451,.5+k*.082,z),Vector3(.04,.04,.69),DEEP)
		beam(Vector3(-5.449,2.31,z),Vector3(.05,.218,.38),PAINT)
		beam(Vector3(-5.454,2.688,z),Vector3(.07,.054,.43),LAMP)

	beam(Vector3(-4.29,2.144,-5.988),Vector3(5.51,.086,.284),DEEP)
	beam(Vector3(-4.29,2.087,-5.908),Vector3(5.33,.038,.091),LAMP)

func supplies() -> void:
	beam(Vector3(-4.29,1.53,-6.094),Vector3(5.52,1.13,.064),DARK)
	for i in 7:
		var x:float=-6.62+.77*i
		plate(Vector3(x,.534,-5.079),Vector3(.704,.79,.068),RUST)
		for j in 4: beam(Vector3(x,.261+j*.163,-5.03),Vector3(.5,.041,.046),ZINC)
		if i%2==0:
			plate(Vector3(x,1.234,-5.604),Vector3(.547,.51,.363),BLUE,.049)
			plate(Vector3(x,1.49,-5.604),Vector3(.605,.084,.425),STEEL)
			beam(Vector3(x,1.19,-5.416),Vector3(.26,.093,.025),PALE)
		else:
			plate(Vector3(x,1.26,-5.65),Vector3(.42,.56,.27),RUST,.051)
			plate(Vector3(x,1.56,-5.65),Vector3(.285,.086,.127),DARK)
			beam(Vector3(x,1.28,-5.51),Vector3(.202,.202,.03),PAINT,.785)
	for j in 5:
		beam(Vector3(5.27,1.421,-6.274+1.31*j),Vector3(.14,2.8,.075),STEEL)
	for j in 3:
		var p:=Vector3(5.56,.74,-5.596+j*1.315)
		rod(p+Vector3.LEFT*.295,p+Vector3.RIGHT*.295,.605,DEEP,18)
		rod(p+Vector3.LEFT*.32,p+Vector3.LEFT*.276,.356,STEEL,16)
		rod(p+Vector3.LEFT*.327,p+Vector3.LEFT*.289,.224,DARK,12)
		for s in [-1,1]:
			rod(p+Vector3.LEFT*.083*s,p+Vector3.LEFT*.119*s,.613,BLUE,18)
