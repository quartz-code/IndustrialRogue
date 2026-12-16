extends RefCounted

const Parts = preload("res://parts.gd")
const Vehicle = preload("res://models/vehicle.gd")
const MeshBuilder = preload("res://models/machines.gd")
const ASSETS := {
	"engine":preload("res://assets/models/engine.res"), "mk2":preload("res://assets/models/mk2.res"),
	"wheel":preload("res://assets/models/wheel.res"), "trail":preload("res://assets/models/trail.res"),
	"battery":preload("res://assets/models/battery.res"), "cell":preload("res://assets/models/cell.res"),
	"cooler":preload("res://assets/models/cooler.res"), "armor":preload("res://assets/models/armor.res")}
const CYAN := Color("4cd7d0")
const ORANGE := Color("ff9f36")
const GREEN := Color("82ed84")

static func component(art,root,serial:int,preview:=false) -> MeshInstance3D:
	var info := Parts.spec(serial)
	var part:MeshInstance3D
	if info.kind=="aux":
		part = art.module(root,Vector3.ZERO,serial)
	else:
		part = Vehicle.mesh_node(art,root,ASSETS[info.mesh],"module")
	if preview:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(CYAN,.31)
		part.material_override = mat
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif info.kind=="motor":
		var label:Label3D = art.sign3(part,Vector3(0,.134,.012),"ЗЕНИТ  /  II" if serial==4 else "ЗЕНИТ  /  I",art.WHITE,.00062)
		label.rotation.x=-PI/2
	elif info.kind=="armor":
		art.sign3(part,Vector3(.39,.01,.104),"ЗН  •  07",art.WHITE,.001)
	return part

static func bay(art,car:Node3D) -> Node3D:
	var b := MeshBuilder.new()
	b.plate(Vector3(0,1.076,-1.66),Vector3(1.54,.06,.504),art.INK)
	for side in [-1,1]:
		b.plate(Vector3(.742*side,1.23,-1.67),Vector3(.055,.302,.52),art.GOLD)
		b.plate(Vector3(.324*side,1.152,-1.66),Vector3(.028,.127,.427),art.STEEL)
		b.rod(Vector3(.317*side,1.237,-1.47),Vector3(.317*side,1.237,-1.86),.014,b.COPPER)
		for z in [-1.15,1.1]:
			var hub := Vector3(side*.988,.565,z)
			b.rod(hub-Vector3.RIGHT*side*.08,hub,.24,b.IRON,22)
			b.rod(hub,hub+Vector3.RIGHT*side*.08,.14,b.DARK,16)
			for i in 6:
				var p := hub+Vector3(0,sin(i*TAU/6),cos(i*TAU/6))*.176
				b.rod(p,p+Vector3.RIGHT*side*.045,.024,b.TRIM,6)
			var spring := hub+Vector3(.02*side,.19,.207)
			b.rod(spring,spring+Vector3.UP*.405,.043,b.EDGE)
			for j in 7:
				var step := spring+Vector3.UP*(.05*j)
				b.rod(step,step+Vector3.UP*.028,.085,b.PAINT)
	for x in [-.53,0.,.53]:
		b.plate(Vector3(x,1.109,-1.67),Vector3(.3,.011,.316),b.RUBBER)
		for z in [-1.54,-1.8]:
			b.rod(Vector3(x,1.11,z),Vector3(x,1.13,z),.023,CYAN,6)
	b.plate(Vector3(0,1.177,-1.917),Vector3(1.5,.214,.046),b.IRON)
	for i in 15:
		b.plate(Vector3((i-7)*.084,1.19,-1.945),Vector3(.045,.11,.015),b.DARK,.004,Vector3(0,0,.26))
	Vehicle.mesh_node(art,car,b.bake(),"rover")
	var hood := Vehicle.mesh_node(art,car,preload("res://assets/models/hood.res"),"rover")
	hood.position=Parts.HINGE
	return hood

static func shelves(art,world:Node3D) -> void:
	var b := MeshBuilder.new()
	art.solid(world,Vector3(-4.3,.49,-5.64),Vector3(5.52,.98,1.06),art.INK)
	b.plate(Vector3(-4.3,1,-5.62),Vector3(5.53,.1,1.1),b.IRON)
	b.plate(Vector3(-4.3,1.57,-6.094),Vector3(5.53,1.21,.07),b.DARK)
	for i in 6:
		var x := Parts.shelf(i+3).x
		b.plate(Vector3(x,.565,-5.089),Vector3(.84,.715,.055),b.RUST)
		for j in 4:
			b.plate(Vector3(x,.34+.15*j,-5.046),Vector3(.63,.026,.057),b.EDGE)
		b.plate(Vector3(x,1.06,-5.56),Vector3(.78,.018,.62),b.RUBBER)
		b.plate(Vector3(x,1.15,-5.174),Vector3(.85,.214,.025),b.DARK)
	art.sign3(world,Vector3(-4.3,1.836,-6.032),"СИЛОВОЙ  БЛОК     /     07",art.WHITE,.005)
	b.plate(Vector3(-4.3,2.104,-5.989),Vector3(5.47,.07,.29),b.TRIM)
	art.solid(world,Vector3(5.99,1.438,-3.641),Vector3(.126,2.87,5.44),art.INK)
	for y in [.082,1.432,2.781]:
		art.solid(world,Vector3(5.52,y,-3.641),Vector3(.91,.102,5.44),art.STEEL)
		b.plate(Vector3(5.045,y,-3.641),Vector3(.046,.169,5.44),b.DARK)
	for j in 5:
		b.plate(Vector3(5.27,1.421,-6.274+1.31*j),Vector3(.14,2.8,.075),b.IRON)
	art.sign3(world,Vector3(5.025,2.967,-3.641),"КОЛЁСА   /   БАРХАН  +  ШТАТНЫЕ",art.WHITE,.004).rotation.y=-PI/2
	Vehicle.mesh_node(art,world,b.bake(),"workshop")

static func shelf_yaw(id:int) -> float:
	return PI/2 if id<3 else (PI if id>=9 else 0.)

static func storage(art,root,profile,held:int,objects:Dictionary) -> void:
	for id in Parts.INSTANCES.size():
		var pos := Parts.shelf(id)
		var present:bool = profile.owns(id) and id not in profile.mounted.values() and id!=held
		var text := Parts.title(id)
		if present:
			var part := component(art,root,id)
			part.position=pos
			part.rotation.y=shelf_yaw(id)
			if id==8:
				part.scale=Vector3.ONE*.63
			objects[Parts.storage(id)]=part
		elif not profile.owns(id):
			text+="  %d кр."%Parts.PRICE[Parts.spec(id).buy]
		else:
			text="В РУКАХ" if id==held else "НА МАШИНЕ"
		var offset := Vector3(0,-.045,.435)
		if id<3:
			offset=Vector3(-.6,.945,0)
		if id>=9:
			offset=Vector3(-.51,-.59,0)
		var sign_node:Label3D = art.sign3(root,pos+offset,text,CYAN if present else art.WHITE,.0034 if id<3 else (.00109 if id<9 else .00125))
		sign_node.rotation.y=PI/2 if id<3 else (-PI/2 if id>=9 else 0.)

static func mounts(art,root,profile,held:int,objects:Dictionary) -> void:
	for index:int in Parts.MOUNTS:
		var site:Dictionary=Parts.MOUNTS[index]
		var part:int=profile.at(index)
		var show_ghost:bool=profile.can_fit(index,held)
		if part>=0 or show_ghost:
			var model := component(art,root,part if part>=0 else held,show_ghost)
			model.position=site.pos
			model.rotation.y=site.yaw
			objects[index]=model
		if profile.compatible(index,held):
			var marker:Vector3=site.pos
			match site.side:
				"bay": marker+=Vector3.UP*.212
				"wheel": marker+=Vector3(signf(marker.x)*.39,.18,0)
				"back": marker+=Vector3.UP*(.64 if index!=11 else .26)
			var tag:Label3D=art.sign3(root,marker,"ЗАНЯТО" if part>=0 else "◇  СЮДА",ORANGE if part>=0 else CYAN,.00142 if site.side=="bay" else .0022)
			tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED
