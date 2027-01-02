extends RefCounted

const Parts = preload("res://parts.gd")
const EngineParts = preload("res://models/machines.gd")
const GAUGE := [Vector3(-.178,-.374,-.572),Vector3(0,-.356,-.572),Vector3(.178,-.374,-.572)]
const IVORY := Color("f4e7c5")
const GRAPHITE := Color("191e29")

static func mesh_node(art, parent: Node3D, model: Mesh, kind: String, mobile := false) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	parent.add_child(node)
	node.mesh = model
	if mobile:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	elif kind == "dash":
		var enamel := ShaderMaterial.new()
		enamel.shader=preload("res://assets/shaders/cabin.gdshader")
		enamel.set_meta("local_coat",true)
		node.material_override = enamel
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		art.surface(node, Color.WHITE, kind)
	return node

static func setup(art, root: Node3D, mobile := false, mounted:=Parts.BASE, layout:=Parts.MOUNTS, hinge:=Parts.HINGE, exterior:=false) -> void:
	var pose: Node3D = art.group(root)
	pose.name = "Suspension"
	var chassis = art.model(pose,"rover")
	mesh_node(art,pose,preload("res://assets/models/cab.res"),"rover",mobile and not exterior)
	if mobile:
		var lid := mesh_node(art,pose,preload("res://assets/models/hood.res"),"rover",not exterior)
		lid.position=hinge
	for site:Dictionary in layout.values():
		if site.kind=="gun":
			var plate:=mesh_node(art,pose,preload("res://assets/models/dock.res"),"module",mobile and not exterior)
			plate.position=site.pos
	var wheels:=[]
	for site:Dictionary in layout.values():
		if not mobile or site.kind!="wheel" or mounted[site.key]<0: continue
		var trail:bool=Parts.spec(mounted[site.key]).mesh=="trail"
		var rim := preload("res://assets/models/trail.res") if trail else preload("res://assets/models/wheel.res")
		var wheel := mesh_node(art,root,rim,"rover",mobile and not exterior)
		wheel.name = "Wheel%d"%wheels.size()
		wheel.position = site.pos
		wheel.rotation.y = site.yaw
		wheels.append(site)
	root.set_meta("axles",wheels)
	if mobile and not exterior:
		chassis.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	if not mobile or exterior:
		art.sign3(pose,Vector3(0,.72,1.87),"ЗЕНИТ",IVORY,.0021)
	root.set_meta("motion",Vector3.ZERO)

const Yard=preload("res://models/scrapyard.gd")
# Rounded contact envelope of the stock and Barkhan meshes in vehicle.py.
# At 12 degree intervals the missed arc height is <4 mm; the pads include that tolerance.
const TREAD_BANDS := [Vector2(0.,.587),Vector2(.222,.575),Vector2(.277,.521)]
static var tread_contact:=PackedVector3Array()

static func tyre_height(hub:Vector3,wheel_yaw:float) -> float:
	if tread_contact.is_empty():
		for band:Vector2 in TREAD_BANDS:
			for side:float in ([-1.,1.] if band.x>0 else [1.]):
				for i in range(-4,5):
					var angle:=deg_to_rad(float(i)*12.)
					tread_contact.append(Vector3(band.x*side,-band.y*cos(angle),band.y*sin(angle)))
	var basis:=Basis(Vector3.UP,wheel_yaw)
	var lift:=-INF
	for offset in tread_contact:
		var sample:=basis*offset
		lift=maxf(lift,Yard.height(hub.x+sample.x,hub.z+sample.z)-sample.y)
	return lift+.004

static func underbody_pad(pose:Node3D) -> float:
	# Bumpers, rails and the center of the chassis, in the tilted visual frame.
	var lift:=0.
	for x in [-1.22,0.,1.22]:
		for z in [-1.94,-1.,0.,1.,1.94]:
			var p:=pose.to_global(Vector3(x,.26,z))
			lift=maxf(lift,Yard.height(p.x,p.z)+.045-p.y)
	return lift

static func animate(root: Node3D, delta: float, speed: float, turn: float) -> void:
	var state: Vector3 = root.get_meta("motion",Vector3.ZERO)
	state.x += speed * delta
	state.y = lerpf(state.y,turn,minf(1,delta*8))
	var acceleration := clampf((speed-state.z)/maxf(delta,.001),-25,25)
	state.z = speed
	var yard:=root.get_parent().has_meta("scrapyard")
	var front:=Vector2.ZERO
	var rear:=Vector2.ZERO
	var left:=Vector2.ZERO
	var right:=Vector2.ZERO
	var wheels:Array=root.get_meta("axles")
	for i in wheels.size():
		var site:Dictionary=wheels[i]
		var wheel := root.get_node("Wheel%d"%i) as Node3D
		var side := signf(site.pos.x)
		var yaw:float = site.yaw + (state.y*.4 if site.get("steer",false) else 0.0)
		wheel.basis = Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,-side*state.x/site.pos.y)
		wheel.position.y = site.pos.y + sin(state.x*3.1+i)*minf(.022,absf(speed)*.0012)
		if yard:
			var pad:=tyre_height(wheel.global_position,root.global_rotation.y+yaw)
			wheel.position.y=pad-root.global_position.y
			var support:=Vector2(wheel.position.y-float(site.pos.y),1.)
			if site.pos.z<0: front+=support
			else: rear+=support
			if side<0: left+=support
			else: right+=support
	var pose := root.get_node("Suspension") as Node3D
	var bed_pitch:=0.
	var bed_roll:=0.
	var heave:=0.
	if yard and front.y>0 and rear.y>0 and left.y>0 and right.y>0:
		bed_pitch=atan2(front.x/front.y-rear.x/rear.y,2.25)
		bed_roll=atan2(right.x/right.y-left.x/left.y,2.18)
		heave=(front.x+rear.x)/(front.y+rear.y)
	pose.rotation.z = state.y*speed*.002+bed_roll
	pose.rotation.x = lerpf(pose.rotation.x,bed_pitch+acceleration*.0015,minf(1,delta*9))
	pose.position.y = heave+sin(state.x*2.7)*minf(.018,absf(speed)*.001)
	if yard: pose.position.y+=underbody_pad(pose)
	root.set_meta("motion",state)

static func lamp(parent: Node3D, base: MeshInstance3D, color: Color) -> void:
	var enamel := StandardMaterial3D.new()
	enamel.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	enamel.albedo_color = color
	base.material_override = enamel
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.set_meta("enamel",enamel)

static func cockpit(art, camera: Camera3D,model_id:="zenit") -> void:
	var panel: Node3D = art.group(camera)
	panel.name = "InstrumentBinnacle"
	var builder := EngineParts.new()
	panel.set_meta("hull",model_id)
	if model_id=="zenit": builder.dash()
	else:
		builder.armored_dash(model_id)
		var badge:String={"ba07":"ЗУБР    /    БА-07","br04":"ВОЛК    /    БР-04","gk06":"ВОЛК    /    ГК-06"}[model_id]
		art.sign3(panel,Vector3(.442,-.293,-.571),badge,IVORY,.00045).outline_size=0
	mesh_node(art,panel,builder.bake(),"dash")
	# Existing trim primitives close the rear bulkhead and window frames.
	art.box(panel,Vector3(0,-.23,.74),Vector3(1.94,1.58,.08),Color("26303b"))
	for side in [-1,1]:
		art.box(panel,Vector3(.91*side,-.55,0),Vector3(.1,.8,1.55),Color("364351"))
		art.box(panel,Vector3(.91*side,.02,.43),Vector3(.12,1.,.14),Color("202534"))
	for i in 3:
		var pivot: Node3D = art.group(panel,GAUGE[i])
		pivot.name = "Needle%d"%i
		var length := .074 if i==1 else .05
		var hand: MeshInstance3D = art.box(pivot,Vector3(0,length*.5,0),Vector3(.005,length,.003),Color.WHITE)
		lamp(pivot,hand,Color("ed4820"))
		var led: MeshInstance3D = art.drum(panel,Vector3((i-1)*.233,-.358 if i==1 else -.326,-.596),.007,.008,Color.WHITE)
		led.rotation.x = PI/2
		led.name = "Lamp%d"%i
		lamp(led,led,Color("692914"))
		art.sign3(panel,GAUGE[i]+Vector3(0,-length*.48,.011),["КОРПУС","КМ/Ч","ОПЫТ"][i],IVORY if i!=1 else GRAPHITE,.00018).outline_size=0
	for i in 5:
		var a := lerpf(-2.2,2.2,i/4.0)
		var offset := Vector3(sin(a)*.056,cos(a)*.056,.012)
		art.sign3(panel,GAUGE[1]+offset,str(25*i),GRAPHITE,.00019).outline_size=0
	panel.set_meta("elapsed",0.0)
	instruments(camera,0,0,1,0)

static func instruments(camera: Camera3D, delta: float, speed: float, hull_ratio: float, xp_ratio: float,
		shield := false, wave := false, hit := false) -> void:
	var panel := camera.get_node("InstrumentBinnacle") as Node3D
	var t := float(panel.get_meta("elapsed"))+delta
	panel.set_meta("elapsed",t)
	var ratio := tan(deg_to_rad(camera.fov*.5))/tan(deg_to_rad(39.0))
	panel.scale = Vector3(ratio,ratio,1)
	var fractions := [hull_ratio,absf(speed)*3.6/100.,xp_ratio]
	for i in 3:
		var pivot := panel.get_node("Needle%d"%i) as Node3D
		var target := clampf(fractions[i],0,1)
		var boot := sin(PI*clampf(t/.55,0,1))
		pivot.rotation.z = lerpf(pivot.rotation.z,2.2-4.4*lerpf(target,.99,boot),minf(1,delta*13))
		var led := panel.get_node("Lamp%d"%i)
		var mat := led.get_meta("enamel") as StandardMaterial3D
		var active: bool = [shield,hit or hull_ratio<.25,wave][i]
		var color: Color = [Color("65d9c9"),Color("fa4932"),Color("ffba50")][i]
		mat.albedo_color = color if active or t<.45 else color.darkened(.78)
