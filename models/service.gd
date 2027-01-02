extends RefCounted

const Parts = preload("res://parts.gd")
const Turret = preload("res://models/turret.gd")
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
const ARMORY_WIDTH := 9.32
const CYAN := Color("4cd7d0")
const ORANGE := Color("ff9f36")
const GREEN := Color("82ed84")

static func component(art,root,serial:int,preview:=false) -> MeshInstance3D:
	var info := Parts.spec(serial)
	var part:MeshInstance3D
	var module:=serial in Parts.MODULES or serial in Parts.MORTARS or serial==27
	if module:
		part=Turret.create(root,serial)
	elif info.kind=="aux":
		part = art.module(root,Vector3.ZERO,serial)
	else:
		part = Vehicle.mesh_node(art,root,ASSETS[info.mesh],"module")
	if info.kind=="gun" and not module:
		var ring:=Vehicle.mesh_node(art,part,preload("res://assets/models/ring.res"),"module")
		ring.name="Ring"
	if preview:
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://assets/shaders/fit.gdshader")
		part.visible=false
		for label:Label3D in part.find_children("*","Label3D",true,false): label.hide()
		part.material_override = mat
		for child:MeshInstance3D in part.find_children("*","MeshInstance3D",true,false):
			child.material_override=mat
			child.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif info.kind=="gun" and not module:
		var label:=art.sign3(part,Vector3(0,.224,.225),"ЗН  /  "+info.title.split(" ")[0],art.WHITE,.00028) as Label3D
		label.double_sided=false
		label.visibility_range_end=6.
	elif info.kind=="motor":
		var label:Label3D = art.sign3(part,Vector3(0,.04,-.192),"ЗЕНИТ  /  II" if serial==4 else "ЗЕНИТ  /  I",art.WHITE,.00027)
		label.rotation.y=PI
	elif info.kind=="armor":
		art.sign3(part,Vector3(.39,.01,.104),"ЗН  •  07",art.WHITE,.001)
	return part

# The existing side socket holds a short outrigger, leaving the full swivel
# above and outside the body. The same transform is used for preview and shots.
static func mount(part:MeshInstance3D,site:Dictionary,code:int) -> void:
	part.position=Parts.mount_point(site,code)
	if code not in Parts.MORTARS or site.side!="flank": return
	var offset:Vector3=site.pos-part.position
	var builder:=MeshBuilder.new()
	var dark:=Color("424f5b")
	var steel:=Color("87939c")
	builder.plate(Vector3(0,-.061,0),Vector3(.96,.122,.84),dark,.047)
	for z in [-.225,.225]:
		var start:=offset+Vector3(0,0,z)
		var end:=Vector3(0,-.151,z)
		builder.plate((start+end)*.5,Vector3(absf(offset.x)+.24,.15,.17),steel)
		builder.rod(start+Vector3.DOWN*.24,end,.065,dark,8)
	builder.plate(offset+Vector3.DOWN*.107,Vector3(.21,.41,.69),dark)
	var arm:=MeshInstance3D.new()
	arm.name="Support"
	arm.mesh=builder.bake()
	arm.material_override=part.material_override
	part.add_child(arm)

static func bay(art,car:Node3D,layout:Dictionary=Parts.MOUNTS,hinge:=Parts.HINGE) -> Node3D:
	if layout[40].has("service_frame"): return art.group(car,hinge)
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

# The stands share one mesh. Each sign faces the aisle, never the camera.
static func header(art,world:Node3D,b:MeshBuilder,index:int,point:Vector3,yaw:float,span:float) -> void:
	b.frame=Basis(Vector3.UP,yaw)
	b.offset=point
	b.plate(Vector3.ZERO,Vector3(span,.49,.1),Color("18212d"),.025)
	b.plate(Vector3(.0,.245,0),Vector3(span,.025,.125),b.PAINT,.005)
	b.plate(Vector3(-span*.5+.316,0,.06),Vector3(.55,.405,.025),b.PAINT,.008)
	var code:Label3D=art.sign3(world,point+b.frame*Vector3(-span*.5+.316,0,.08),"%02d"%(index+1),Color("141923"),.0049)
	code.outline_size=0
	var name_tag:Label3D=art.sign3(world,point+b.frame*Vector3(.303,0,.062),Parts.STATIONS[index].to_upper(),art.WHITE,.0052)
	for label in [code,name_tag]:
		label.rotation.y=yaw
		label.double_sided=false
	if index>0:
		for side in [-1,1]:
			b.plate(Vector3(.88*side,-.32,-.03),Vector3(.07,.26,.065),b.IRON)
	b.offset=Vector3.ZERO
	b.frame=Basis.IDENTITY

const HULL_TERMINAL:=80
const TERMINAL_POS:=Vector3(4.5,1.4,3.55)

static func shelves(art,world:Node3D) -> void:
	var desk:Node3D=art.group(world,TERMINAL_POS)
	art.solid(desk,Vector3(0,-.7,0),Vector3(.92,1.4,1.14),art.STEEL)
	art.box(desk,Vector3(0,.04,0),Vector3(1.05,.95,1.36),art.INK)
	art.box(desk,Vector3(-.54,-.36,0),Vector3(.04,.06,1.36),art.GOLD)
	art.sign3(desk,Vector3(-.55,.09,0),"КОРПУСА\n[ E ]",art.MINT,.003).rotation.y=-PI/2
	var b := MeshBuilder.new()
	header(art,world,b,0,Vector3(-4.73,2.85,0),PI/2,3.21)
	header(art,world,b,1,Vector3(-4.3,2.415,-6.01),0,3.26)
	header(art,world,b,2,Vector3(5.12,3.115,-3.641),-PI/2,3.18)
	header(art,world,b,3,Vector3(0,2.41,6.04),PI,3.18)
	# Raised signpost and illuminated indicator above the ordering terminal.
	for z in [.58,1.42]:
		b.plate(Vector3(4.32,2.2,z),Vector3(.08,.65,.08),b.IRON)
	b.plate(Vector3(4.32,2.59,1),Vector3(.16,.48,1.98),Color("202c3b"))
	b.plate(Vector3(4.31,2.844,1),Vector3(.21,.05,2.01),CYAN)
	art.sign3(world,Vector3(4.218,2.59,1),"МАГАЗИН",CYAN,.0051).rotation.y=-PI/2
	art.solid(world,Vector3(0,.54,5.62),Vector3(ARMORY_WIDTH,1.08,1.06),art.INK)
	b.plate(Vector3(0,1.1,5.62),Vector3(ARMORY_WIDTH,.08,1.1),b.IRON)
	b.plate(Vector3(0,1.57,6.094),Vector3(ARMORY_WIDTH,1.21,.07),b.DARK)
	b.plate(Vector3(0,2.01,5.62),Vector3(1.02,.08,.91),b.IRON)
	for s in [-1,1]: b.plate(Vector3(.486*s,1.56,5.86),Vector3(.05,.87,.09),b.IRON)
	for code in range(18,Parts.INSTANCES.size()):
		if code==27: continue
		var x:=Parts.shelf(code).x
		b.plate(Vector3(x,1.01,5.06),Vector3(.994,.188,.055),b.DARK)
		b.plate(Vector3(x,.66,5.08),Vector3(.93,.46,.046),Color("435367"))
	art.solid(world,Vector3(-4.3,.49,-5.64),Vector3(5.52,.98,1.06),art.INK)
	b.plate(Vector3(-4.3,1,-5.62),Vector3(5.53,.1,1.1),b.IRON)
	b.plate(Vector3(-4.3,1.57,-6.094),Vector3(5.53,1.21,.07),b.DARK)
	for serial:int in Parts.BENCH:
		var x := Parts.shelf(serial).x
		b.plate(Vector3(x,.565,-5.089),Vector3(.73,.715,.055),Color("435367"))
		for j in 4:
			b.plate(Vector3(x,.34+.15*j,-5.046),Vector3(.63,.026,.057),b.EDGE)
		b.plate(Vector3(x,1.06,-5.56),Vector3(.72,.018,.62),b.RUBBER)
		b.plate(Vector3(x,1.016,-5.069),Vector3(.757,.176,.033),b.DARK)
	b.plate(Vector3(-4.3,2.104,-5.989),Vector3(5.47,.07,.29),b.TRIM)
	art.solid(world,Vector3(5.99,1.438,-3.641),Vector3(.126,2.87,5.44),art.INK)
	for y in [.082,1.432,2.781]:
		art.solid(world,Vector3(5.52,y,-3.641),Vector3(.91,.102,5.44),art.STEEL)
		b.plate(Vector3(5.045,y,-3.641),Vector3(.046,.18,5.44),b.DARK)
	for j in 5:
		b.plate(Vector3(5.27,1.421,-6.274+1.31*j),Vector3(.14,2.8,.075),b.IRON)
	Vehicle.mesh_node(art,world,b.bake(),"workshop")

static func shelf_yaw(id:int) -> float:
	if id>=18: return 0.
	return PI/2 if id<3 else (PI if Parts.spec(id).kind=="wheel" else 0.)

static func storage(art,root,profile,held:int,objects:Dictionary) -> void:
	var available:Dictionary=profile.shelves()
	for id in Parts.INSTANCES.size():
		var pos := Parts.shelf(id)
		var present:=available.has(id)
		var text:String=Parts.spec(id).title
		if present:
			var part := component(art,root,id)
			part.set_meta("serial",available[id][0])
			if profile.controls.has(available[id][0]):
				component(art,part,22).position=Parts.adapter(id)
				text+=" + СУО"
			if available[id].size()>1: text+="  ×%d"%available[id].size()
			part.position=pos
			part.rotation.y=shelf_yaw(id)
			if id>=18: part.scale=Vector3.ONE*(.36 if id in Parts.MORTARS else (.53 if id in Parts.MODULES or id==27 else .65))
			if id==22: part.position.y+=.034
			if id==8:
				part.scale=Vector3.ONE*.63
			objects[Parts.storage(id)]=part
		elif id==profile.catalog(held):
			continue
		var offset := Vector3(0,-.13,-.567) if id>=18 else Vector3(0,-.17,.536)
		var scale_px:=.00143
		if id<3:
			offset=Vector3(-.51,.996,0)
			scale_px=.0032
		elif Parts.spec(id).kind=="wheel":
			offset=Vector3(-.51,-.638,0)
			scale_px=.00162
		elif id>=18:
			scale_px=.00155
		var sign_node:Label3D=art.sign3(root,pos+offset,text,CYAN if present else Color("adb9c5"),scale_px)
		sign_node.double_sided=false
		sign_node.rotation.y=PI if id>=18 else PI/2 if id<3 else (-PI/2 if Parts.spec(id).kind=="wheel" else 0.)
		sign_node.visibility_range_end=3.3 if id>=3 else 4.2
		sign_node.visibility_range_end_margin=.3
		sign_node.width=roundf((.70 if id in Parts.BENCH else 1.02)/scale_px)
		sign_node.font_size=mini(57,floori(sign_node.width/maxf(text.length()*.62,1.)))


# Factory bodies expose the same internal service slots in cutaway mode.
static func service_frame(root:Node3D,opened:bool) -> void:
	var frame:=root.get_node_or_null("Suspension/ServiceFrame") as Node3D
	if frame:
		frame.visible=opened
		root.get_node("Suspension/Shell").visible=not opened

static func enclosed(layout:Dictionary,site:Dictionary,opened:bool) -> bool:
	return not opened and layout[40].has("service_frame") and site.side in ["wheel","bay"]

static func mounts(art,root,profile,held:int,objects:Dictionary) -> void:
	for index:int in profile.mounts:
		var site:Dictionary=profile.mounts[index]
		if enclosed(profile.mounts,site,profile.hood_open): continue
		var part:int=profile.at(index)
		var show_ghost:bool=profile.can_fit(index,held)
		if part>=0 or show_ghost:
			var model := component(art,root,profile.catalog(part if part>=0 else held),show_ghost)
			mount(model,site,profile.catalog(part if part>=0 else held))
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
	service_frame(root,car.hood)
	if car.hood: lid.rotation.x=1.32
	for site:Dictionary in model.mounts.values():
		if enclosed(model.mounts,site,car.hood): continue
		var id:int=car.mounted[site.key]
		if id<0: continue
		var part:=component(art,root,profile.catalog(id))
		mount(part,site,profile.catalog(id))
		if site.kind=="control":
			var key:String=site.key.trim_suffix("_ai")
			part.position=model.mounts[40+Parts.GUNS.find(key)].pos+Parts.adapter(profile.catalog(car.mounted[key]))
		part.rotation.y=site.yaw
	local_materials(root)
	preload("res://livery.gd").markings(art,root,model)
	preload("res://livery.gd").apply(root,model,car.style)
