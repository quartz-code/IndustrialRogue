extends "res://models/mesh_builder.gd"
## Deterministic map shared by the solo world, host and clients.
## The terrain height is sampled from the same triangles that are rendered.
const LIMIT := 64.
const WALL := 63.
const EDGE := 61.
const STEP := 2.
const CELLS := 64
const SOIL := Color("755847")
const STEEL := Color("627581")
const DARK := Color("26313b")
const OXIDE := Color("a14931")
const ORANGE := Color("e99f40")
const PAPER := Color("dfd0ac")
# x, z, width, depth. Identical footprints are used by physics and AI.
const BLOCKS := [
	Vector4(-13,-3,8,13), Vector4(15,-9,7,12), Vector4(-34,13,8,10),
	Vector4(34,16,8,7), Vector4(-13,-32,9,5), Vector4(15,-33,9,5),
	Vector4(-34,-20,7,12), Vector4(34,-17,6,10), Vector4(31,32,8,6),
	Vector4(-33,33,8,7), Vector4(-14,38,10,6), Vector4(14,39,9,6),
	Vector4(-16,-52,5.8,14), Vector4(16,-52,5.8,14),
	Vector4(-51,-16,9,8), Vector4(-51,15,9,8),
	Vector4(54,-19,4.2,5.8), Vector4(54,24,7,9),
	Vector4(-8,-42,2.4,2.8), Vector4(8,-42,2.4,2.8),
	Vector4(46,45,9,6), Vector4(-46,44,7,6),
	Vector4(-34,-3,7,6), Vector4(35,-1,7,7),
	Vector4(-36,-51,12,5), Vector4(36,-51,12,5)
]
# Road centrelines in metres. Bake the road mask again after changing the layout.
const ROUTES := [
	[Vector2(0,53),Vector2(0,20),Vector2(0,-54)],
	[Vector2(-20,-24),Vector2(20,-24),Vector2(24,-20),Vector2(24,16),
		Vector2(22,22),Vector2(16,26),Vector2(-16,26),Vector2(-22,22),
		Vector2(-24,16),Vector2(-24,-20),Vector2(-20,-24)],
	[Vector2(-20,-24),Vector2(-24,-31),Vector2(-28,-38),Vector2(-35,-40),
		Vector2(-42,-36),Vector2(-44,-27),Vector2(-42,-15),Vector2(-45,0),
		Vector2(-42,14),Vector2(-43,25),Vector2(-41,34),Vector2(-37,44),
		Vector2(-32,50),Vector2(-23,53),Vector2(23,53),Vector2(32,50),
		Vector2(37,44),Vector2(41,34),Vector2(45,24),Vector2(45,14),
		Vector2(48,0),Vector2(46,-17),Vector2(43,-31),Vector2(39,-38),
		Vector2(32,-40),Vector2(26,-37),Vector2(23,-30),Vector2(20,-24)],
	[Vector2(-44,4),Vector2(-33,4),Vector2(-23,8),Vector2(-13,10),Vector2(0,10),
		Vector2(14,7),Vector2(27,7),Vector2(36,7),Vector2(46,10)]
]
const PORTALS := [
	Vector2(-10,8),Vector2(11,7),Vector2(-28,3),Vector2(28,4),
	Vector2(-26,-13),Vector2(26,-15),Vector2(-26,-35),Vector2(26,-35),
	Vector2(-7,-37),Vector2(8,-38),Vector2(-37,23),Vector2(37,23),
	Vector2(0,-57),Vector2(-28,-53),Vector2(26,-52),
	Vector2(48,-36),Vector2(48,27),Vector2(-50,-32),Vector2(-53,-1),
	Vector2(-44,28),Vector2(28,47),Vector2(-24,51)
]
static var heights := PackedFloat32Array()
static var terrain: ArrayMesh
const Plant=preload("res://models/yard_plant.gd")
static var hardware: ArrayMesh
static var perimeter: ArrayMesh
static var machinery: ArrayMesh
static var blades: ArrayMesh
static var exhaust: QuadMesh
static var ground_shape: Shape3D

static func mound(x:float,z:float,cx:float,cz:float,rx:float,rz:float,h:float) -> float:
	var t:=clampf(1.-Vector2((x-cx)/rx,(z-cz)/rz).length_squared(),0.,1.)
	return h*t*t

static func prepare() -> void:
	if not heights.is_empty(): return
	heights.resize((CELLS+1)*(CELLS+1))
	for iz in CELLS+1:
		for ix in CELLS+1:
			var x:=ix*STEP-LIMIT
			var z:=iz*STEP-LIMIT
			var y:=mound(x,z,-23,-10,17,24,3.8)+mound(x,z,24,-15,17,23,4.0)
			y+=mound(x,z,-23,22,17,17,2.4)+mound(x,z,21,24,18,16,3.4)
			y+=mound(x,z,0,-24,14,17,2.6)+mound(x,z,0,-2,9,10,-.72)
			y+=mound(x,z,48,-4,17,32,5.6)
			y+=mound(x,z,-47,0,17,24,-2.35)
			y+=mound(x,z,37,-50,20,16,1.5)
			# Cut the rail yard into the north bank and bank the southern escape turns.
			y+=mound(x,z,-34,-48,23,17,3.8)+mound(x,z,0,-54,18,14,-1.45)
			y+=mound(x,z,34,43,21,19,3.7)+mound(x,z,-32,45,22,18,3.)
			y+=mound(x,z,1,49,21,13,-1.35)
			heights[iz*(CELLS+1)+ix]=y

static func height(x:float,z:float) -> float:
	prepare()
	var fx:=clampf((x+LIMIT)/STEP,0.,float(CELLS))
	var fz:=clampf((z+LIMIT)/STEP,0.,float(CELLS))
	var ix:=mini(int(fx),CELLS-1)
	var iz:=mini(int(fz),CELLS-1)
	var u:=fx-ix
	var v:=fz-iz
	var at:=iz*(CELLS+1)+ix
	var a:=heights[at]
	var c:=heights[at+CELLS+2]
	if v>=u: return lerpf(a,heights[at+CELLS+1],v)+(c-heights[at+CELLS+1])*u
	return lerpf(a,heights[at+1],u)+(c-heights[at+1])*v

static func on_ground(p:Vector3,lift:=0.) -> Vector3:
	p.y=height(p.x,p.z)+lift
	return p

static func footprint(p:Vector4,padding:=0.) -> Rect2:
	var half:=Vector2(p.z,p.w)*.5+Vector2.ONE*padding
	return Rect2(Vector2(p.x,p.y)-half,half*2.)

static func clear(p:Vector2,padding:=.9) -> bool:
	for item:Vector4 in BLOCKS:
		if footprint(item,padding).has_point(p): return false
	return true

static func crossing(box:AABB,from:Vector2,to:Vector2) -> Variant:
	return box.intersects_segment(Vector3(from.x,0,from.y),Vector3(to.x,0,to.y))

static func steer(origin:Vector2,target:Vector2,side:float,padding:=1.30) -> Vector2:
	# Solve the short visibility graph around the first blocking hull.
	var nearest:=INF
	var rect:=Rect2()
	var hull:=AABB()
	for item:Vector4 in BLOCKS:
		var r:=footprint(item,padding)
		var box:=AABB(Vector3(r.position.x,-1,r.position.y),Vector3(r.size.x,2,r.size.y))
		var hit:Variant=crossing(box,origin,target)
		if hit==null: continue
		var distance:=origin.distance_squared_to(Vector2(hit.x,hit.z))
		if distance<nearest:
			nearest=distance
			hull=box
			rect=r
	if nearest==INF: return target
	# A car can hug cover more closely than a large attacker. Route to the
	# nearest reachable side instead of rejecting every path to that car.
	if rect.has_point(target):
		var v:=target-rect.get_center()
		var edge:=rect.size*.5
		if edge.x-absf(v.x)<edge.y-absf(v.y):
			target.x=rect.get_center().x+signf(v.x+.0001)*(edge.x+.1)
		else:
			target.y=rect.get_center().y+signf(v.y+.0001)*(edge.y+.1)
		if crossing(hull,origin,target)==null: return target
	var skirt:=rect.grow(1.05)
	var corners:Array[Vector2]=[skirt.position,Vector2(skirt.end.x,skirt.position.y),skirt.end,Vector2(skirt.position.x,skirt.end.y)]
	var best:=target
	var cost:=INF
	for a in 4:
		var corner:=corners[a]
		if origin.distance_squared_to(corner)<.80: continue
		if crossing(hull,origin,corner)!=null and not rect.has_point(origin): continue
		for b in 4:
			var exit:=corners[b]
			if crossing(hull,exit,target)!=null: continue
			if a!=b and crossing(hull,corner,exit)!=null: continue
			var score:=origin.distance_to(corner)+corner.distance_to(exit)+exit.distance_to(target)
			score+=.35*side*signf((target-origin).cross(corner-origin))
			if score<cost:
				cost=score
				best=corner
	return best

static func fit_bot(previous:Vector3,candidate:Vector3,padding:=.92) -> Vector3:
	var p:=Vector2(candidate.x,candidate.z)
	if not clear(p,padding):
		if clear(Vector2(candidate.x,previous.z),padding): p.y=previous.z
		elif clear(Vector2(previous.x,candidate.z),padding): p.x=previous.x
		else: p=Vector2(previous.x,previous.z)
	return on_ground(Vector3(p.x,0,p.y))

static func portal_for(player:Vector3,serial:int) -> Vector3:
	var origin:=Vector2(player.x,player.z)
	var score:=INF
	var point:=PORTALS[0]
	for i in PORTALS.size():
		var p:Vector2=PORTALS[(i+serial*5)%PORTALS.size()]
		var d:=origin.distance_to(p)
		if d<10.: continue
		var s:=absf(d-16.)+2.6*sin(i*7.+serial*2.3)
		if s<score:
			score=s
			point=p
	var jitter:=Vector2(cos(serial*2.4),sin(serial*2.4))*1.15
	if clear(point+jitter,1.8): point+=jitter
	return on_ground(Vector3(point.x,0,point.y))

static func build(art:RefCounted,root:Node3D) -> void:
	prepare()
	if not terrain:
		var builder:=new()
		builder.make_ground()
		terrain=builder.bake()
		ground_shape=terrain.create_trimesh_shape()
		builder=new()
		builder.make_yard()
		hardware=builder.bake()
		builder=new()
		builder.make_perimeter()
		perimeter=builder.bake()
		var mill:=Plant.new()
		mill.mill()
		mill.sorting_hall()
		for i in [0,1,2,3,8,9,10,11,14,15]:
			var b:Vector4=BLOCKS[i]
			mill.bumpers(b,height(b.x,b.y))
		mill.refinery()
		for i in [8,9]:
			var b:Vector4=BLOCKS[i]
			mill.bunker(on_ground(Vector3(b.x,0,b.y)),Plant.TEAL if i==8 else Plant.RUST)
		for i in [16,17]:
			var b:Vector4=BLOCKS[i]
			mill.turbine(on_ground(Vector3(b.x,0,b.y),8.65 if i==16 else 6.25))
		for i in range(22,BLOCKS.size()):
			var b:Vector4=BLOCKS[i]
			var p:=on_ground(Vector3(b.x,0,b.y))
			mill.breakers(p,b.z,Plant.RUST if i%2 else Plant.TEAL)
			if i>=24: mill.floodlights(p)
		machinery=mill.bake()
		var rotor:=Plant.new()
		rotor.fan_blades()
		blades=rotor.bake()
	var land:=MeshInstance3D.new()
	land.mesh=terrain
	root.add_child(land)
	art.surface(land,Color.WHITE,"scrapyard_ground")
	# Layer 3 is terrain for sight-lines only; vehicles track its exact height.
	var hills:=StaticBody3D.new()
	hills.collision_layer=4
	hills.collision_mask=0
	root.add_child(hills)
	var shape:=CollisionShape3D.new()
	shape.shape=ground_shape
	hills.add_child(shape)
	for part:ArrayMesh in [hardware,perimeter,machinery]:
		var props:=MeshInstance3D.new()
		props.mesh=part
		root.add_child(props)
		art.surface(props,Color.WHITE,"workshop")
		if part==perimeter: props.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in [16,17]:
		var b:Vector4=BLOCKS[i]
		var fan:=MeshInstance3D.new()
		fan.mesh=blades
		root.add_child(fan)
		art.surface(fan,Color.WHITE,"workshop")
		fan.position=on_ground(Vector3(b.x,0,b.y),4.44+(8.65 if i==16 else 6.25))
		fan.create_tween().set_loops().tween_property(fan,"rotation:x",TAU,8. if i==16 else 11.).from(0.)
	if art.grit and art.Rendering.level>0:
		add_exhaust(root,art.grit)
	var solids:=StaticBody3D.new()
	root.add_child(solids)
	for i in BLOCKS.size():
		var item:Vector4=BLOCKS[i]
		var top:=3.2
		if i==0: top=6.9
		elif i==1: top=4.2
		elif i in [8,9]: top=4.58
		elif i in [16,17]: top=8.74 if i==16 else 6.34
		elif i in [18,19]: top=5.28
		elif i in [22,23]: top=2.41
		var floor_y:=height(item.x,item.y)
		art.collider(solids,Vector3(item.z,top+2.,item.w)).position=Vector3(item.x,floor_y+top*.5-1.,item.y)
	art.collider(solids,Vector3(6.,3.1,4.)).position=Vector3(15,6.6,-5.58)
	for i in [16,17]:
		var b:Vector4=BLOCKS[i]
		var fan:=art.collider(solids,Vector3(2.,5.6,5.6)) as CollisionShape3D
		fan.position=on_ground(Vector3(b.x,0,b.y),4.44+(8.65 if i==16 else 6.25))
	# Camera arm and projectiles must respect the underside of each overhead span.
	art.collider(solids,Vector3(35,2.6,3)).position=Vector3(1,10,-5)
	art.collider(solids,Vector3(2.4,2.7,2.4)).position=Vector3(-4.75,7.35,-5)
	art.collider(solids,Vector3(18,1.5,2.8)).position=Vector3(0,5.45,-42)
	art.collider(solids,Vector3(5,2,31)).position=Vector3(-51.5,7.3,-.5)
	for j in 4:
		var boundary:CollisionShape3D=art.collider(solids,Vector3(WALL*2.+1.,13,1))
		boundary.rotation.y=j*PI/2.
		boundary.position=boundary.basis*Vector3(0,2.5,-WALL)
	for data:Array in [
		[Vector3(0,8.04,63.05),"03    /    ЛИТЕЙНАЯ",PI,.022],
		[Vector3(1,10.06,-3.32),"ЗЕНИТ  /  07",0.,.017],
		[Vector3(0,5.58,-40.32),"РЕЛЬСОВЫЙ ДВОР",0.,.010],
		[Vector3(-48.80,7.31,-.5),"ОТСТОЙНИК",PI/2,.016]]:
		var label:Label3D=art.sign3(root,data[0],data[1],PAPER,data[3])
		label.rotation.y=data[2]
		label.double_sided=false
		label.visibility_range_end=75.
		label.outline_size=0

static func add_exhaust(root:Node3D,grit:ImageTexture) -> void:
	if not exhaust:
		exhaust=QuadMesh.new()
		exhaust.size=Vector2(12.,20.)
		var smoke:=ShaderMaterial.new()
		smoke.shader=preload("res://assets/shaders/stack.gdshader")
		smoke.set_shader_parameter("clouds",grit)
		exhaust.material=smoke
	for i in 3:
		var plume:=MeshInstance3D.new()
		plume.mesh=exhaust
		plume.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		plume.position=Vector3((14.-8.*i)*1.43,35.+4*i,57.*1.43)
		root.add_child(plume)

func make_ground() -> void:
	for iz in CELLS:
		for ix in CELLS:
			var x:=ix*STEP-LIMIT
			var z:=iz*STEP-LIMIT
			var p:=Vector3(x,0,z)
			quad(on_ground(p),on_ground(p+Vector3.BACK*STEP),on_ground(p+Vector3(STEP,0,STEP)),on_ground(p+Vector3.RIGHT*STEP),SOIL)


func make_yard() -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=48194
	for i in BLOCKS.size():
		var b:Vector4=BLOCKS[i]
		var y:=height(b.x,b.y)
		offset=Vector3(b.x,y,b.y)
		var c:=OXIDE if i%3==0 else STEEL if i%3==1 else Color("77604f")
		# Bury the retaining walls into the slope so a solid island has a visible edge.
		if i not in [18,19]:
			plate(Vector3(0,-.62,0),Vector3(b.z,2.12,b.w),DARK,.12)
		if i in [8,9] or i>=22: continue
		if i>=12:
			make_annex_block(i,b,c)
		elif i<4:
			# Cut-up truck shells with visible rails, wheel wells and windshields.
			for j in range(3 if i<2 else 2):
				var z:float=(float(j)-(.9 if i<2 else .5))*b.w*.30
				var w:=b.z*.67
				plate(Vector3(0,.64,z),Vector3(w,.9,b.w*.25),c,.18,Vector3(0,.10*(-1 if j%2 else 1),.08))
				plate(Vector3(-.2,1.52,z-.36),Vector3(w*.84,1.0,1.75),c.lightened(.12),.20,Vector3(0,.08,0))
				plate(Vector3(-.2,1.61,z+.55),Vector3(w*.67,.59,.08),DARK,.13)
				for s:float in [-1,1]:
					rod(Vector3(s*w*.43,.5,z),Vector3(s*w*.51,.5,z),.58,DARK,12)
					plate(Vector3(s*(w*.5-.4),.79,z+.70),Vector3(.32,.23,.09),ORANGE,.025)
			# Heaped axles, panels and loose tyres stay inside the solid pile.
			for n in 10:
				var p:=Vector3(rng.randf_range(-b.z*.32,b.z*.32),rng.randf_range(1.38,2.25),rng.randf_range(-b.w*.36,b.w*.36))
				plate(p,Vector3(rng.randf_range(.60,1.65),.14,rng.randf_range(.42,1.50)),[DARK,OXIDE,c,STEEL][n%4],.035,Vector3(.34*n,.69*n,.15*n))
			for j in 3:
				var p:=Vector3((j-1)*.86,1.72+.22*j,b.w*.31)
				rod(p,p+Vector3.UP*.39,.51,DARK,14)
				rod(p+Vector3.UP*.395,p+Vector3.UP*.425,.27,STEEL,10)
			if i in [0,1]:
				plate(Vector3(0,2.65,-b.w*.42),Vector3(b.z*.94,.62,1.35),DARK)
				for s:float in [-1,1]:
					plate(Vector3(s*b.z*.45,1.27,-b.w*.42),Vector3(.4,2.8,1.2),ORANGE)
		elif i in [4,5,10,11]:
			var k:=3 if i!=11 else 2
			for j in k:
				var x:float=(float(j)-(k-1)*.5)*b.z/float(k)
				var h:=1.52+rng.randf()*1.7
				plate(Vector3(x,h*.5-.14,0),Vector3(b.z/k-.16,h,b.w*.85),c,.12)
				for z in [-b.w*.43,b.w*.43]:
					for n in 4:
						plate(Vector3(x+(n-1.5)*.49,h*.51-.13,z),Vector3(.11,h*.88,.12),DARK)
				if j%2==0:
					plate(Vector3(x,.23,b.w*.45),Vector3(1.0,.13,.06),ORANGE)
		else:
			for j in 19:
				var center:=Vector3(rng.randf_range(-b.z*.34,b.z*.34),rng.randf_range(.1,2.35),rng.randf_range(-b.w*.34,b.w*.34))
				plate(center,Vector3(rng.randf_range(.65,2.6),rng.randf_range(.28,1.),rng.randf_range(.70,2.1)),[c,DARK,OXIDE,STEEL][j%4],.045,Vector3(rng.randf(),rng.randf()*PI,rng.randf()*.65))
		# Base retaining plates fill gaps beneath the stacked scrap.
		for j in 5:
			var x:float=(float(j)-2.)*b.z*.16
			plate(Vector3(x,.23,b.w*.485),Vector3(b.z*.115,.24,.14),ORANGE if j%2==0 else DARK,.018,Vector3(0,0,.26))
		for s:float in [-1.,1.]:
			plate(Vector3(s*(b.z*.5-.16),.15,0),Vector3(.31,1.35,b.w),DARK,.025)
	offset=Vector3.ZERO
	make_annex_landmarks()
	for i in 206:
		var p:=Vector3(rng.randf_range(-61,61),0,rng.randf_range(-60,60))
		if absf(p.x)<4 or p.z>12 and absf(p.x)<9: continue
		p=on_ground(p,.035)
		plate(p,Vector3(rng.randf_range(.10,.43),rng.randf_range(.015,.10),rng.randf_range(.11,.54)),[Color("52433a"),Color("7d6a5e"),Color("ac7858")][i%3],.01,Vector3(0,rng.randf()*PI,0))

func make_perimeter() -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=820
	for j in 4:
		frame=Basis(Vector3.UP,j*PI/2.)
		offset=Vector3.ZERO
		for i in range(-13,13):
			var x:=i*4.8
			plate(Vector3(x,1.07,-WALL),Vector3(.21,3.85,.34),DARK)
			var color:=OXIDE.darkened(.24) if (i+j)%3==0 else STEEL.darkened(.22)
			plate(Vector3(x+2.4,.74,-WALL),Vector3(4.66,2.3,.14),color)
			for k in 6:
				var p:=Vector3(x+.55+k*.71,.74,-WALL+.10)
				var u:=Vector3(.04,0,0)
				var v:=Vector3(0,1.1,0)
				quad(p-u-v,p+u-v,p+u+v,p-u+v,DARK)
		for y:float in [.19,1.75,2.64]:
			plate(Vector3(0,y,-WALL-.05),Vector3(WALL*2.,.13,.22),DARK)
		for n in 22:
			var p:=Vector3(-60.+n*5.7,rng.randf_range(.73,2.78),-WALL-1.3)
			plate(p,Vector3(rng.randf_range(2.1,5.3),rng.randf_range(.42,1.50),rng.randf_range(1.16,2.34)),[STEEL,OXIDE,DARK][(j+n)%3],.09,Vector3(.33*n,.12*n,.09*n))
# N: rail wagons. W: fractured tanks. E: open service towers.
func make_annex_block(i:int,b:Vector4,c:Color) -> void:
	if i in [12,13]:
		var color:=Color("8a4339") if i==12 else Color("4a7880")
		plate(Vector3(0,.92,0),Vector3(5.05,.62,13.4),DARK,.12)
		for s:float in [-1,1]:
			plate(Vector3(s*2.35,1.91,0),Vector3(.28,1.2,12.9),color,.04)
			for k in 6:
				plate(Vector3(s*2.55,1.88,(k-2.5)*2.1),Vector3(.32,1.5,.20),STEEL,.03)
			for z:float in [-5.4,-3.3,3.3,5.4]:
				rod(Vector3(s*1.6,.53,z),Vector3(s*2.03,.53,z),.63,DARK,14)
				rod(Vector3(s*2.05,.53,z),Vector3(s*2.12,.53,z),.32,STEEL,10)
		for z:float in [-6.43,6.43]:
			plate(Vector3(0,1.79,z),Vector3(4.9,1.46,.24),color,.06)
		for j in 6:
			plate(Vector3(sin(j*2.8)*1.3,1.50+(j%3)*.31,(j-2.5)*1.76),Vector3(2.6,.52,1.29),[ORANGE,STEEL,OXIDE][j%3],.09,Vector3(.19*j,.57*j,.21*j))
	elif i in [14,15]:
		for z in [-1.8,1.8]:
			var p:=Vector3(-2.8,1.65,z)
			rod(p,p+Vector3.RIGHT*5.6,1.55,Color("526b67") if i==14 else Color("6b756d"),18)
			for x in [-2.5,.25,2.5]:
				rod(Vector3(x,1.65,z),Vector3(x+.15,1.65,z),1.6,STEEL,18)
		for j in 6:
			plate(Vector3(3.2,.95+(j%3)*.29,(j-2.5)*1.05),Vector3(.78,1.68,.46),OXIDE,.09,Vector3(j*.3,.4*j,.49))
	elif i in [16,17]:
		var top:=7.6 if i==16 else 5.2
		for x in [-1.65,1.65]:
			for z in [-2.2,2.2]:
				plate(Vector3(x,top*.5,z),Vector3(.35,top,.35),STEEL)
				rod(Vector3(x,.3,z),Vector3(-x,top*.86,z),.11,DARK,6)
		plate(Vector3(0,top-.33,0),Vector3(4.0,.38,5.8),ORANGE,.08)
		plate(Vector3(0,top+.48,.19),Vector3(2.46,1.61,3.15),DARK,.12)
		plate(Vector3(0,top+.51,1.79),Vector3(1.86,.49,.06),Color("71a6ac"),.03)
		for j in 13:
			rod(Vector3(1.85,j*.39,-.45),Vector3(1.85,j*.39,.51),.045,ORANGE,6)
	elif i in [18,19]:
		plate(Vector3(0,2.6,0),Vector3(1.84,5.35,2.35),STEEL,.13)
		for j in 6:
			plate(Vector3(0,.8+j*.42,1.22),Vector3(1.38,.22,.11),ORANGE if j%2==0 else DARK,.018,Vector3(0,0,.32))
	else:
		for j in 9:
			plate(Vector3(sin(j*2.8)*2.45,.3+(j%4)*.52,cos(j*1.9)*1.78),Vector3(2.67,.63,1.38),[c,STEEL,OXIDE][j%3],.06,Vector3(.22*j,.49*j,.11*j))

func make_annex_landmarks() -> void:
	# Two sets of buried rails run almost flush with the loading apron.
	for center:float in [-16.,16.]:
		for i in range(50):
			var z:=-62.+.78*i
			var h:=height(center,z)
			plate(Vector3(center,h+.021,z),Vector3(3.65,.05,.22),DARK,.008)
			for side:float in [-1.,1.]:
				var x:=center+1.35*side
				rod(on_ground(Vector3(x,0,z),.078),on_ground(Vector3(x,0,z+.81),.078),.044,STEEL,6)
	# Drive-through loader. The support columns are solid; the road below is clear.
	plate(Vector3(0,5.49,-42),Vector3(18,1.62,2.65),DARK,.11)
	plate(Vector3(0,5.47,-40.61),Vector3(16,.12,.19),ORANGE)
	plate(Vector3(0,5.58,-40.48),Vector3(8.24,1.27,.23),DARK)
	for i in 12:
		if i in range(3,9): continue
		var x:=-7.65+i*1.4
		rod(Vector3(x,5.04,-40.56),Vector3(x+1.34,5.91,-40.56),.078,STEEL,6)
	for i in 15:
		var x:=-6.93+i*.99
		plate(Vector3(x,4.87,-40.63),Vector3(.49,.24,.13),ORANGE if i%2==0 else DARK,.012,Vector3(0,0,.39))
