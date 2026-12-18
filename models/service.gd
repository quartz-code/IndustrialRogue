extends RefCounted

const Parts = preload("res://parts.gd")
const Vehicle = preload("res://models/vehicle.gd")
const MeshBuilder = preload("res://models/machines.gd")
const ASSETS := {
	"hornet":preload("res://assets/models/hornet.res"),
	"hammer":preload("res://assets/models/hammer.res"),
	"blizzard":preload("res://assets/models/blizzard.res"),
	"hail":preload("res://assets/models/hail.res"),
	"mk1":preload("res://assets/models/mk1.res"),

	"dual":preload("res://assets/models/dual.res"),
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
	if info.kind=="gun":
		var ring:=Vehicle.mesh_node(art,part,preload("res://assets/models/ring.res"),"module")
		ring.name="Ring"
	if preview:
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://assets/shaders/fit.gdshader")
		part.visible=false
		part.material_override = mat
		for child in part.get_children(): child.material_override=mat
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif info.kind=="gun":
		var label:=art.sign3(part,Vector3(0,.224,.225),"ЗН  /  "+info.title.split(" ")[0],art.WHITE,.00028) as Label3D
		label.double_sided=false
		label.visibility_range_end=6.
	elif info.kind=="motor":
		var label:Label3D = art.sign3(part,Vector3(0,.04,-.192),"ЗЕНИТ  /  II" if serial==4 else "ЗЕНИТ  /  I",art.WHITE,.00027)
		label.rotation.y=PI
	elif info.kind=="armor":
		art.sign3(part,Vector3(.39,.01,.104),"ЗН  •  07",art.WHITE,.001)
	return part

static func bay(art,car:Node3D,layout:Dictionary=Parts.MOUNTS,hinge:=Parts.HINGE) -> Node3D:
	var b := MeshBuilder.new()
	b.plate(Vector3(0,1.076,-1.66),Vector3(1.54,.02,.504),art.INK)
	# Recessed pan. Its rails and isolators remain on the vehicle.
	for x in [-.526,0.,.526]:
		var half:=.261 if x==0. else .144
		var top:=1.0995 if x==0. else (1.106 if x<0 else 1.119)
		b.plate(Vector3(x,1.087,-1.67),Vector3(half*2,.008,.38),b.IRON)
		b.plate(Vector3(x,1.092,-1.67),Vector3(half*1.6,.005,.325),b.RUBBER)
		for i in 5:
			b.plate(Vector3(x+(i-2)*half*.25,1.095,-1.67),Vector3(.012,.006,.25),b.DARK,.002)
		for side in [-1,1]:
			var rail:=Vector3(x+side*half,1.092,-1.67)
			b.plate(rail,Vector3(.047,.014,.4),b.EDGE,.004)
			for z in [-.131,.131]:
				var p:Vector3=rail+Vector3.BACK*z
				b.rod(p,p+Vector3.UP*(top-1.094),.03,b.PAINT,10)
				b.rod(p,p+Vector3.UP*(top-1.092),.015,b.IRON,6)
		var rear:=Vector3(x,1.203,-1.43)
		b.plate(rear,Vector3(.216,.138,.047),b.IRON,.012)
		b.plate(rear+Vector3.FORWARD*.029,Vector3(.146,.082,.021),b.RUBBER,.008)
		for j in range(-2,3):
			b.plate(rear+Vector3(.024*j,0,-.041),Vector3(.012,.047,.009),b.TRIM,.002)
	for side in [-1,1]:
		b.plate(Vector3(.742*side,1.23,-1.67),Vector3(.055,.302,.52),b.WING)
		var x:float=.326*side
		b.plate(Vector3(x,1.147,-1.66),Vector3(.03,.143,.447),b.IRON)
		for j in 2:
			var a:=Vector3(x,1.24+j*.029,-1.88)
			b.rod(a,a+Vector3.BACK*.448,.012,b.COPPER if j else b.RUBBER)
			for z in [.031,.342]:
				b.rod(a+Vector3.BACK*z,a+Vector3.BACK*(z+.028),.017,b.EDGE)
		for z in [-1.847,-1.508]:
			b.plate(Vector3(x,1.233,z),Vector3(.038,.105,.032),b.DARK)
		for site:Dictionary in layout.values():
			if site.kind!="wheel" or signf(site.pos.x)!=side: continue
			var strut:=Vehicle.mesh_node(art,car,preload("res://assets/models/strut.res"),"rover")
			strut.position=site.pos-Vector3.RIGHT*side*.102
			strut.rotation.y=PI if side<0 else 0.
		# Two harnesses clipped to the bulkhead, clear of the removable block.
		for j in 2:
			var p:=Vector3(.096*side,1.215+.027*j,-1.47)
			var q:=Vector3(.287*side,p.y+.043,-1.454)
			b.rod(p,q,.009,b.VERMILION if j==1 else b.RUBBER)
			b.rod(q,Vector3(x,1.24+.029*j,-1.464),.01,b.RUBBER)
			b.rod(p,p+Vector3.BACK*.052,.014,b.COPPER)
		b.plate(Vector3(.145*side,1.15,-1.454),Vector3(.065,.134,.055),b.IRON)
		b.rod(Vector3(side*.145,1.182,-1.475),Vector3(side*.145,1.182,-1.49),.021,b.TRIM,6)
	b.plate(Vector3(0,1.177,-1.917),Vector3(1.5,.214,.046),b.IRON)
	for i in 15:
		b.plate(Vector3((i-7)*.084,1.19,-1.945),Vector3(.045,.11,.015),b.DARK,.004,Vector3(0,0,.26))
	Vehicle.mesh_node(art,car,b.bake(),"rover")
	var hood := Vehicle.mesh_node(art,car,preload("res://assets/models/hood.res"),"rover")
	hood.position=hinge
	return hood

static func shelves(art,world:Node3D) -> void:
	var b := MeshBuilder.new()
	art.solid(world,Vector3(0,.54,5.62),Vector3(5.12,1.08,1.06),art.INK)
	b.plate(Vector3(0,1.1,5.62),Vector3(5.12,.08,1.1),b.IRON)
	b.plate(Vector3(0,1.57,6.094),Vector3(5.12,1.21,.07),b.DARK)
	art.sign3(world,Vector3(0,1.97,6.04),"ВООРУЖЕНИЕ    /    СУО",art.WHITE,.004).rotation.y=PI
	for code in range(18,23):
		var x:=Parts.shelf(code).x
		b.plate(Vector3(x,1.01,5.06),Vector3(.994,.163,.055),b.TRIM)
		b.plate(Vector3(x,.66,5.08),Vector3(.93,.46,.046),b.RUST)
	art.solid(world,Vector3(-4.3,.49,-5.64),Vector3(5.52,.98,1.06),art.INK)
	b.plate(Vector3(-4.3,1,-5.62),Vector3(5.53,.1,1.1),b.IRON)
	b.plate(Vector3(-4.3,1.57,-6.094),Vector3(5.53,1.21,.07),b.DARK)
	for serial:int in Parts.BENCH:
		var x := Parts.shelf(serial).x
		b.plate(Vector3(x,.565,-5.089),Vector3(.73,.715,.055),b.RUST)
		for j in 4:
			b.plate(Vector3(x,.34+.15*j,-5.046),Vector3(.63,.026,.057),b.EDGE)
		b.plate(Vector3(x,1.06,-5.56),Vector3(.72,.018,.62),b.RUBBER)
		b.plate(Vector3(x,1.15,-5.174),Vector3(.75,.214,.025),b.DARK)
	art.sign3(world,Vector3(-4.3,1.836,-6.032),"СИЛОВОЙ  БЛОК     /     07",art.WHITE,.005)
	b.plate(Vector3(-4.3,2.104,-5.989),Vector3(5.47,.07,.29),b.TRIM)
	art.solid(world,Vector3(5.99,1.438,-3.641),Vector3(.126,2.87,5.44),art.INK)
	for y in [.082,1.432,2.781]:
		art.solid(world,Vector3(5.52,y,-3.641),Vector3(.91,.102,5.44),art.STEEL)
		b.plate(Vector3(5.045,y,-3.641),Vector3(.046,.169,5.44),b.DARK)
	for j in 5:
		b.plate(Vector3(5.27,1.421,-6.274+1.31*j),Vector3(.14,2.8,.075),b.IRON)
	var header:Label3D=art.sign3(world,Vector3(5.025,2.967,-3.641),"КОЛЁСА   /   БАРХАН  +  ШТАТНЫЕ",art.WHITE,.004)
	header.rotation.y=-PI/2
	header.double_sided=false
	Vehicle.mesh_node(art,world,b.bake(),"workshop")

static func shelf_yaw(id:int) -> float:
	if id>=18: return 0.
	return PI/2 if id<3 else (PI if Parts.spec(id).kind=="wheel" else 0.)

static func storage(art,root,profile,held:int,objects:Dictionary) -> void:
	var available:Dictionary=profile.shelves()
	for id in Parts.INSTANCES.size():
		var pos := Parts.shelf(id)
		var present:=available.has(id)
		var text := Parts.title(id)
		if present:
			var part := component(art,root,id)
			part.set_meta("serial",available[id][0])
			if profile.controls.has(available[id][0]):
				component(art,part,22).position=Parts.adapter(id)
				text+=" + СУО"
			if available[id].size()>1: text+="  ×%d"%available[id].size()
			part.position=pos
			part.rotation.y=shelf_yaw(id)
			if id>=18: part.scale=Vector3.ONE*.65
			if id==22: part.position.y+=.034
			if id==8:
				part.scale=Vector3.ONE*.63
			objects[Parts.storage(id)]=part
		elif not profile.owns(id):
			text+="  %d кр."%Parts.PRICE[Parts.spec(id).buy]
		else:
			text="В РУКАХ" if id==profile.catalog(held) else "НА МАШИНЕ"
		var offset := Vector3(0,-.13,-.565) if id>=18 else Vector3(0,-.045,.435)
		if id<3:
			offset=Vector3(-.6,1.097,0)
		if Parts.spec(id).kind=="wheel":
			offset=Vector3(-.51,-.59,0)
		var sign_node:Label3D = art.sign3(root,pos+offset,text,CYAN if present else art.WHITE,.0034 if id<3 else (.00104 if id in Parts.BENCH else .0011))
		sign_node.double_sided=false
		sign_node.rotation.y=PI if id>=18 else PI/2 if id<3 else (-PI/2 if Parts.spec(id).kind=="wheel" else 0.)

static func mounts(art,root,profile,held:int,objects:Dictionary) -> void:
	for index:int in profile.mounts:
		var site:Dictionary=profile.mounts[index]
		var part:int=profile.at(index)
		var show_ghost:bool=profile.can_fit(index,held)
		if part>=0 or show_ghost:
			var model := component(art,root,profile.catalog(part if part>=0 else held),show_ghost)
			model.position=site.pos
			if site.kind=="control":
				model.position=profile.mounts[index-3].pos+Parts.adapter(profile.catalog(profile.at(index-3)))
			if show_ghost and profile.controls.has(held):
				var controller:=component(art,model,22,true)
				controller.position=Parts.adapter(profile.catalog(held))
				controller.visible=true
			model.rotation.y=site.yaw
			objects[index]=model

# Isolate paint parameters without copying meshes, textures or shader programs.
static func local_materials(root:Node3D) -> void:
	var local:={}
	for node:Node in root.find_children("*","MeshInstance3D",true,false):
		var mat:Material=node.material_override
		if not mat is ShaderMaterial or mat.shader!=preload("res://surface.gdshader"): continue
		if not local.has(mat):
			local[mat]=mat.duplicate()
			local[mat].set_meta("local_coat",true)
		node.material_override=local[mat]

static func preview(art,root,profile,car:Dictionary) -> void:
	var model:Dictionary=profile.Chassis.TYPES[car.model]
	model.generator.setup(art,root)
	var lid:=bay(art,root,model.mounts,model.hinge)
	if car.hood: lid.rotation.x=1.32
	for site:Dictionary in model.mounts.values():
		var id:int=car.mounted[site.key]
		if id<0: continue
		var part:=component(art,root,profile.catalog(id))
		part.position=site.pos
		if site.kind=="control":
			var key:String=site.key.trim_suffix("_ai")
			part.position=Parts.MOUNTS[40+Parts.GUNS.find(key)].pos+Parts.adapter(profile.catalog(car.mounted[key]))
		part.rotation.y=site.yaw
	local_materials(root)
	preload("res://livery.gd").markings(art,root,model)
	preload("res://livery.gd").apply(root,model,car.style)
