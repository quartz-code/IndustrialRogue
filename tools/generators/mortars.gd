extends SceneTree
## Bake the two stylised game props with the same vertex-colour builder as the cars.
const Builder=preload("res://models/mesh_builder.gd")
const DARK:=Color("232a31")
const IRON:=Color("47535c")
const EDGE:=Color("97a5a9")
const SAND:=Color("b49c73")
const OLIVE:=Color("67745a")
const YELLOW:=Color("f2aa32")
const RED:=Color("bb4829")
const BLACK:=Color("111820")
const PATH:="res://models/mortars/"
var b:=Builder.new()
var base:MeshInstance3D
var prefix:String

func piece(parent:Node3D,id:String,pos:=Vector3.ZERO) -> MeshInstance3D:
	var mesh:=b.bake()
	var mat:=mesh.surface_get_material(0) as StandardMaterial3D
	mat.metallic=.35
	mat.roughness=.54
	var path:=PATH+prefix+"_"+id.to_lower()+".res"
	var err:=ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS)
	assert(err==OK)
	mesh.take_over_path(path)
	var part:=MeshInstance3D.new()
	part.name=id
	part.mesh=mesh
	if parent:
		parent.add_child(part)
		part.owner=base
	part.position=pos
	b=Builder.new()
	return part

func ring(y:float,h:float,r:float,c:Color) -> void:
	b.rod(Vector3.UP*y,Vector3.UP*(y+h),r,c,32)

func build(heavy:bool) -> void:
	prefix="dragonfire" if heavy else "vasilek"
	var paint:=SAND if heavy else OLIVE
	ring(0,.043,.33,DARK)
	ring(.043,.024,.319,EDGE)
	ring(.067,.041,.292,BLACK)
	for j in 12:
		var p:=Vector3(.302,.043,0).rotated(Vector3.UP,TAU*j/12)
		b.rod(p,p+Vector3.UP*.021,.014,IRON,6)
	base=piece(null,"Mount")
	ring(.095,.06,.36 if heavy else .313,IRON)
	ring(.155,.017,.336 if heavy else .29,paint)
	b.plate(Vector3(0,.185,.025),Vector3(.75 if heavy else .56,.105,.63),DARK)
	for s:float in [-1.,1.]:
		var x:=s*(.244 if heavy else .183)
		b.plate(Vector3(x,.314,.03),Vector3(.124,.35,.32),paint,.039,Vector3(.19,0,0))
		b.rod(Vector3(x,.43,0),Vector3(x+s*.11,.43,0),.124,DARK,18)
		b.rod(Vector3(x+s*.11,.43,0),Vector3(x+s*.124,.43,0),.092,EDGE,16)
		b.rod(Vector3(x+s*.124,.43,0),Vector3(x+s*.134,.43,0),.057,IRON,8)
		b.plate(Vector3(x,.263,.26),Vector3(.16,.18,.18),IRON)
		b.plate(Vector3(x,.26,.356),Vector3(.101,.035,.01),YELLOW)
		if not heavy:
			b.rod(Vector3(x,.39,-.07),Vector3(x*1.72,.19,-.29),.032,EDGE,10)
			b.rod(Vector3(x*1.72,.19,-.29),Vector3(x*1.4,.285,-.19),.052,DARK)
	var head:=piece(base,"Traverse")
	b.plate(Vector3(0,0,.06),Vector3(.36 if heavy else .24,.245,.44),IRON,.042)
	b.plate(Vector3(0,.007,.255),Vector3(.29 if heavy else .2,.17,.1),DARK)
	b.plate(Vector3(0,.13,.09),Vector3(.18,.03,.18),paint)
	for j in 4:
		b.plate(Vector3(0,.148,.027+j*.035),Vector3(.13,.009,.014),BLACK,.003)
	var pivot:=piece(head,"Cradle",Vector3(0,.43,0))
	pivot.rotation.x=1.03 if heavy else .85
	var r:=.138 if heavy else .079
	var length:=.88 if heavy else 1.03
	b.rod(Vector3.ZERO,Vector3.FORWARD*(length-.02),r,IRON,24,r*.83)
	for band in [[.11,.26,1.26,DARK],[.26,.32,1.21,EDGE],[.33,.36,1.16,YELLOW],[length-.14,length-.115,.98,EDGE],[length-.1,length,1.08,DARK]]:
		b.rod(Vector3.FORWARD*band[0],Vector3.FORWARD*band[1],r*band[2],band[3],24)
	b.rod(Vector3.FORWARD*length,Vector3.FORWARD*(length+.005),r*.92,EDGE,24)
	b.rod(Vector3.FORWARD*(length+.005),Vector3.FORWARD*(length+.01),r*.71,BLACK,24)
	for i in (4 if heavy else 8):
		var z:float=.394+i*(.07 if heavy else .051)
		b.rod(Vector3.FORWARD*z,Vector3.FORWARD*(z+.025),r*1.06,paint if heavy else DARK,20)
	if not heavy:
		b.rod(Vector3(0,-.116,0),Vector3(0,-.116,-.685),.039,IRON,12)
		for z in [-.315,-.62]:
			b.plate(Vector3(0,-.09,z),Vector3(.105,.156,.053),OLIVE,.014)
	piece(pivot,"Tube")
	if heavy: dragon(head)
	else: cassette(head)
	var scene:=PackedScene.new()
	var result:=scene.pack(base)
	assert(result==OK)
	result=ResourceSaver.save(scene,PATH+prefix+".tscn")
	assert(result==OK)
	base.free()

func dragon(head:Node3D) -> void:
	for s:float in [-1.,1.]:
		b.plate(Vector3.ZERO,Vector3(.16,.381,.64),DARK,.057)
		b.plate(Vector3(s*.056,.019,-.036),Vector3(.112,.318,.57),SAND,.046)
		b.plate(Vector3(s*.079,.023,.243),Vector3(.078,.255,.128),IRON,.02)
		b.plate(Vector3(s*.117,.024,-.052),Vector3(.012,.194,.306),IRON,.004)
		for i in 5:
			b.plate(Vector3(s*.126,.022,-.164+i*.056),Vector3(.01,.132,.029),BLACK,.004,Vector3(-.2,0,0))
		for y in [-.124,.142]:
			for z in [-.23,.134]:
				b.rod(Vector3(s*.11,y,z),Vector3(s*.124,y,z),.014,EDGE,6)
		for i in 3:
			b.plate(Vector3(.021*s,-.073+i*.071,.322),Vector3(.09,.036,.012),YELLOW,.004,Vector3(0,0,-.38*s))
		b.plate(Vector3(0,.193,-.065),Vector3(.088,.012,.31),RED,.005)
		piece(head,"Port" if s<0 else "Starboard",Vector3(.425*s,.374,0))
	b.plate(Vector3.ZERO,Vector3(.415,.23,.192),SAND,.036)
	b.plate(Vector3(0,.01,.101),Vector3(.34,.144,.024),DARK)
	for i in 3:
		b.plate(Vector3(0,-.038+i*.045,.115),Vector3(.275,.017,.009),EDGE,.003)
	for s in [-1,1]:
		b.rod(Vector3(.164*s,.02,0),Vector3(.164*s,-.32,0),.033,IRON)
		b.plate(Vector3(s*.15,.12,0),Vector3(.046,.018,.13),YELLOW,.004)
	piece(head,"Lift",Vector3(0,.39,.39))

func cassette(head:Node3D) -> void:
	b.plate(Vector3(-.29,.34,.16),Vector3(.263,.302,.395),OLIVE,.041)
	b.plate(Vector3(-.29,.49,.16),Vector3(.281,.044,.407),IRON)
	for i in 3:
		b.plate(Vector3(-.29,.32+i*.052,.361),Vector3(.195,.029,.017),DARK,.006)
	b.plate(Vector3(-.421,.36,.15),Vector3(.014,.15,.22),DARK)
	for j in 2:
		b.plate(Vector3(-.434,.36,.11+j*.072),Vector3(.016,.095,.041),YELLOW,.005,Vector3(.29,0,0))
	b.plate(Vector3(.283,.35,.239),Vector3(.325,.083,.32),IRON,.016)
	piece(head,"Rack")
	# Hollow frame and individual coloured inserts remain separate when it flies clear.
	for s in [-1,1]:
		b.plate(Vector3(0,0,s*.117),Vector3(.354,.174,.031),RED,.009)
		b.plate(Vector3(0,.04,s*.134),Vector3(.307,.031,.01),YELLOW,.003)
	for j in 4:
		b.plate(Vector3((j-1.5)*.11,0,0),Vector3(.022,.174,.218),DARK,.006)
	var tray:=piece(head,"Cassette",Vector3(.343,.484,.248))
	b.plate(Vector3.ZERO,Vector3(.077,.19,.178),YELLOW,.012)
	b.plate(Vector3(0,.1,0),Vector3(.067,.019,.142),EDGE,.007)
	var cell:=piece(tray,"Cell0",Vector3(-.11,0,0))
	for j in [1,2]:
		var copy:=cell.duplicate() as MeshInstance3D
		tray.add_child(copy)
		copy.owner=base
		copy.name="Cell%d"%j
		copy.position.x=(j-1)*.11

func _init() -> void:
	build(true)
	build(false)
	quit()
