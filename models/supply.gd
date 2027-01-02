extends RefCounted
## Exterior props in vehicle coordinates. The two work lanes are separated
## along Z. Nothing here owns a timer, ammunition or a collision body.
const Parts=preload("res://parts.gd")
const Builder=preload("res://models/mesh_builder.gd")
const DARK:=Color("242e3a")
const IRON:=Color("596b78")
const STEEL:=Color("bac6c7")
const GOLD:=Color("ffa629")
const WHITE:=Color("e7e6d9")
# dimensions, paint, number of ribs, aft offset, height of the socket
const BOXES:={
	18:[Vector3(.32,.23,.22),Color("697956"),2,.38,.20],
	19:[Vector3(.48,.27,.25),Color("7d725b"),3,.42,.23],
	20:[Vector3(.29,.19,.24),Color("995245"),4,.36,.19],
	21:[Vector3(.58,.28,.30),Color("566a5d"),4,.50,.29],
	23:[Vector3(.51,.28,.31),Color("5b715f"),3,.83,.23],
	24:[Vector3(.46,.29,.26),IRON,4,.78,.26],
	25:[Vector3(.66,.32,.38),Color("b29e75"),2,1.12,.31],
	26:[Vector3(.57,.30,.34),Color("526273"),3,.99,.28],
	27:[Vector3(.41,.30,.28),Color("566552"),2,.73,.32],
	100:[Vector3(.61,.32,.33),Color("817357"),2,.87,.27],
	101:[Vector3(.43,.25,.32),Color("646e75"),3,.80,.24],
	102:[Vector3(.65,.29,.35),Color("4a5955"),4,.89,.26]}
static var cache:Dictionary={}
var root:Node3D
var bots:Array[Node3D]=[]
var sockets:Dictionary={}
var spares:Dictionary={}
var priority:Array[float]=[]
var cargo:Dictionary={}
var clock:=0.

static func variant_id(code:int,key:int) -> int:
	if key==4: return 102
	if key==3: return 100 if code==23 else 101
	return code

static func side(slot:int) -> float:
	return -1. if slot==1 else 1.

static func lift(sign_x:float) -> Vector3:
	return Vector3(sign_x*.39,.41,.035)

static func dock(guns,slot:int,key:int) -> Vector3:
	var code:int=guns.stations[slot].code
	var info:Array=BOXES[variant_id(code,key)]
	var mount:=Parts.mount_point(guns.layout[40+slot],code)
	return mount+Vector3((key-3)*.72 if key>=3 else (-.67 if code in Parts.MODULES else 0.),info[4],info[3])

static func mesh_node(parent:Node3D,id:String,b:Builder,cache_key:String) -> MeshInstance3D:
	if not cache.has(cache_key):
		var mesh:=b.bake()
		var mat:=mesh.surface_get_material(0) as StandardMaterial3D
		mat.metallic=.29
		mat.roughness=.49
		cache[cache_key]=mesh
	var part:=MeshInstance3D.new()
	part.name=id
	part.mesh=cache[cache_key]
	if parent: parent.add_child(part)
	return part

static func container(code:int,key:int,full:bool) -> MeshInstance3D:
	var id:=variant_id(code,key)
	var label:="box%d_%d"%[id,int(full)]
	var b:=Builder.new()
	var info:Array=BOXES[id]
	var size:Vector3=info[0]
	var h:=size*.5
	if not cache.has(label):
		var color:Color=info[1]
		b.plate(Vector3.ZERO,size*Vector3(.98,.89,.95),color,.021)
		b.plate(Vector3.DOWN*(h.y-.015),Vector3(size.x,.03,size.z),DARK,.008)
		b.plate(Vector3.UP*(h.y-.024),Vector3(size.x,.048,size.z),color.lightened(.13),.011)
		b.plate(Vector3.UP*h.y,Vector3(size.x*.74,.012,size.z*.68),DARK,.005)
		var ribs:int=info[2]
		for i in ribs:
			var x:=size.x*((i+.5)/ribs-.5)
			b.plate(Vector3(x,0,0),Vector3(.026,size.y*.95,size.z),IRON,.006)
			if id in [25,26,21,102,100]:
				b.rod(Vector3(x,h.y,-h.z*.52),Vector3(x,h.y,h.z*.52),.029,GOLD if full else IRON,8)
		for s in [-1,1]:
			b.plate(Vector3(h.x*s,.01,0),Vector3(.026,.054,h.z),STEEL,.006)
			b.plate(Vector3(0,.01,h.z*s),Vector3(size.x*.48,.066,.013),DARK,.004)
			b.plate(Vector3(0,.01,(h.z+.008)*s),Vector3(size.x*.38,.029,.006),GOLD if full else IRON,.002)
		b.plate(Vector3(0,h.y+.014,0),Vector3(size.x*.41,.029,.052),STEEL,.006)
	return mesh_node(null,"Container",b,label)

static func drone() -> Node3D:
	var b:=Builder.new()
	b.plate(Vector3.ZERO,Vector3(.42,.17,.40),DARK,.045)
	b.plate(Vector3(0,.06,0),Vector3(.39,.141,.35),GOLD,.043)
	b.plate(Vector3(0,.13,0),Vector3(.24,.025,.22),IRON,.011)
	for i in 4: b.plate(Vector3(0,.147,-.067+i*.044),Vector3(.18,.01,.023),DARK,.003)
	for s in [-1,1]:
		b.plate(Vector3(.17*s,.066,0),Vector3(.046,.13,.36),WHITE,.01)
		b.plate(Vector3(0,-.015,.209*s),Vector3(.30,.09,.045),IRON,.012)
		b.plate(Vector3(0,-.01,.235*s),Vector3(.205,.048,.014),DARK,.005)
		for x in [-.065,.065]:
			b.plate(Vector3(x,-.01,.243*s),Vector3(.049,.021,.01),WHITE,.003)
		var p:=Vector3(.32*s,.02,0)
		b.rod(p+Vector3.DOWN*.06,p+Vector3.UP*.054,.147,DARK,16)
		b.rod(p+Vector3.UP*.054,p+Vector3.UP*.065,.145,STEEL,16)
		b.rod(p+Vector3.UP*.065,p+Vector3.UP*.067,.124,DARK,16)
		b.plate(Vector3(s*.14,-.098,.079),Vector3(.044,.075,.22),IRON,.009)
	var bot:=mesh_node(null,"Tender",b,"tender")
	for s in [-1,1]:
		b=Builder.new()
		for j in 3: b.plate(Vector3.ZERO,Vector3(.225,.014,.026),IRON,.003,Vector3(0,j*PI/3.,0))
		b.rod(Vector3.ZERO,Vector3.UP*.04,.036,GOLD)
		var rotor:=mesh_node(bot,"Fan%d"%s,b,"fan")
		rotor.position=Vector3(s*.32,.094,0)
		b=Builder.new()
		b.rod(Vector3.ZERO,Vector3.DOWN*.25,.029,STEEL,8)
		b.plate(Vector3(0,-.086,0),Vector3(.091,.18,.085),IRON,.018)
		b.plate(Vector3(0,-.265,0),Vector3(.073,.113,.112),GOLD,.014)
		b.plate(Vector3(-.026*s,-.32,0),Vector3(.103,.024,.094),DARK,.008)
		mesh_node(bot,"Jaw%d"%s,b,"jaw%d"%s)
	# A short rear yoke carries a spare while the single worker's jaws are busy.
	b=Builder.new()
	b.plate(Vector3.ZERO,Vector3(.07,.056,.38),STEEL,.014)
	b.plate(Vector3(0,-.106,.17),Vector3(.08,.209,.07),IRON,.009)
	var rack:=mesh_node(bot,"Yoke",b,"yoke")
	rack.position=Vector3(0,-.08,.22)
	return bot

func home(id:int) -> Vector3:
	var lane:=float([0,-1,1][id%3])
	return Vector3(lane*1.35,2.72+floorf(id/3.)*.54+.028*sin(clock*3.+id),2.40+floorf(id/3.)*.88)

func setup(body:Node3D,guns) -> void:
	root=Node3D.new()
	root.name="Supply"
	body.add_child(root)
	for i in guns.supply.count:
		var bot:=drone()
		root.add_child(bot)
		bots.append(bot)
		priority.append(0.)
	for key in 5:
		var slot:int=key if key<3 else 0
		var code:int=guns.stations[slot].code
		if code<0 or (key>=3 and not guns.has_module()): continue
		var socket:=dock(guns,slot,key)
		var box:=container(code,key,true)
		var half:=box.mesh.get_aabb().size*.5
		var b:=Builder.new()
		var mount:=Parts.mount_point(guns.layout[40+slot],code)
		var rear:=socket.z-mount.z
		b.plate(Vector3(0,-half.y-.036,-rear*.45),Vector3(half.x*1.83,.061,rear+.38),DARK,.016)
		b.plate(Vector3(0,-half.y-.025,0),Vector3(half.x*2.15,.058,half.z*2.2),IRON,.013)
		for s in [-1,1]:
			b.plate(Vector3((half.x+.025)*s,-half.y*.65,0),Vector3(.028,.114,.11),GOLD,.005)
		var pad:=mesh_node(root,"Dock%d"%key,b,"pad%d_%d"%[code,key])
		pad.position=socket
		sockets[key]=[]
		for part in [box,container(code,key,false),container(code,key,true)]:
			root.add_child(part)
			part.position=socket
			sockets[key].append(part)
		spares[key]=sockets[key][2]
	# Match the owner's exterior visibility in first person.
	var roof:=body.get_node_or_null("Suspension/"+Parts.GUNS[guns.selected]) as GeometryInstance3D
	if roof and roof.layers==2:
		for mesh:GeometryInstance3D in root.find_children("*","GeometryInstance3D",true,false): mesh.layers=2

func pose(body:Node3D,guns,dt:float) -> void:
	if not is_instance_valid(root): setup(body,guns)
	clock+=dt
	priority.fill(0.)
	cargo.clear()
	var service=guns.supply
	for i in bots.size():
		var bot:=bots[i]
		bot.position=home(i)
		bot.rotation=Vector3.ZERO
		bot.get_node("Yoke").hide()
		for s in [-1,1]:
			bot.get_node("Fan%d"%s).rotation.y=clock*39.*s
			bot.get_node("Jaw%d"%s).position=Vector3(.108*s,-.075,0)
	for key:int in sockets:
		var slot:int=service.site(key)
		var g:Dictionary=guns.stations[slot]
		var empty:bool=service.jobs.has(key) or key in service.waiting
		if key==4: empty=g.missiles==0
		elif key==3: empty=g.secondary_ammo==0
		elif not guns.mortars.has(slot): empty=g.ammo==0
		else: empty=guns.mortars[slot].ammo==0
		var boxes:Array=sockets[key]
		boxes[0].visible=not empty
		boxes[1].visible=empty
		boxes[1].position=dock(guns,slot,key)
		boxes[2].visible=false
		if service.jobs.has(key): exchange(guns,key,slot,service.jobs[key])

	if bots.size()>1: separate()

# The service tool has priority at the dock. Bend a passing worker's path
# around its neighbour in an ellipsoid, and move its payload with it.
func separate() -> void:
	const SPACE:=Vector3(1.02,.92,.79)
	for iteration in 5:
		var changed:=false
		for i in bots.size():
			for j in range(i):
				var gap:=(bots[i].position-bots[j].position)/SPACE
				var distance:=gap.length()
				if distance>=.999: continue
				var direction:=gap/distance if distance>.001 else Vector3.BACK
				var offset:=(1.-distance)*direction*SPACE
				var share:=clampf(.5+2.*(priority[j]-priority[i]),0.,1.)
				move_worker(i,offset*share)
				move_worker(j,-offset*(1.-share))
				changed=true
		if not changed: break

func move_worker(i:int,offset:Vector3) -> void:
	bots[i].position+=offset
	if cargo.has(i): cargo[i].position+=offset

func exchange(guns,key:int,slot:int,job:Dictionary) -> void:
	var t:float=job.get("visual",job.progress)
	var pair:bool=job.team.size()==2
	var base:=dock(guns,slot,key)
	var sign_x:=side(slot)
	var old:Node3D=sockets[key][1]
	var fresh:Node3D=spares[key]
	var grip:float=BOXES[variant_id(guns.stations[slot].code,key)][0].y*.5+.385
	var throw:=smoothstep(.285,.415,t)
	var fit:=smoothstep(.49,.74,t)
	var latch:=sin(PI*smoothstep(.74,.838,t))
	var pull:=lift(sign_x)*throw
	old.visible=t<.415
	old.position=base+pull
	fresh.visible=true
	for n:int in job.team.size():
		var id:int=job.team[n]
		var bot:=bots[id]
		var carrying:=not pair or n==1
		var approach:=smoothstep(0.,.236,t)
		var leave:=smoothstep(.82 if carrying else .50,1. if carrying else .82,t)
		var ready:=base+Vector3(0,grip,0)
		var hold:=Vector3(0,.45,.93)
		var work:=ready+pull
		if n==1: work=ready+hold*(1.-fit)
		elif pair: work+=Vector3(sign_x*.65,.58,.21)*smoothstep(.415,.56,t)
		else: work+=Vector3(0,.085,0)*smoothstep(.415,.52,t)
		if not pair: work=work.lerp(ready,fit)
		work.y-=.036*latch
		var path:=approach*(1.-leave)
		priority[id]=path
		if pair and n==0 and t>.415: priority[id]*=1.-smoothstep(.415,.55,t)
		var high:=sin(PI*path)*(.58+.21*id)
		bot.position=home(id).lerp(work,path)+Vector3.UP*high
		bot.rotation.x=(.21 if leave==0. else -.17)*sin(PI*path)
		var clamp_old:=smoothstep(.197,.28,t)*(1.-smoothstep(.402,.444,t)) if n==0 else 0.
		var clamp_new:float=(1. if pair else smoothstep(.44,.55,t))*(1.-smoothstep(.788,.84,t)) if carrying else 0.
		for s in [-1,1]:
			var jaw:=bot.get_node("Jaw%d"%s) as Node3D
			var closed:=maxf(clamp_old,clamp_new)
			jaw.position=Vector3(s*lerpf(.206,.116,closed),-.071-latch*.015,0)
			jaw.rotation.z=s*.235*(1.-closed)
		if carrying:
			if t<.69: cargo[id]=fresh
			var transfer:=1.-smoothstep(.405,.565,t) if not pair else 0.
			bot.get_node("Yoke").visible=transfer>.1
			var load_at:=bot.position+Vector3(0,-grip+.055*transfer,.482*transfer)
			fresh.position=load_at.lerp(base,smoothstep(.69,.75,t))
			fresh.rotation.y=.095*latch
