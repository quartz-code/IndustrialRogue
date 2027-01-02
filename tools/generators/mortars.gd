extends SceneTree
## Original exterior props. Rebuild with --script res://tools/generators/mortars.gd.
const Builder=preload("res://models/mesh_builder.gd")
const SIZE=preload("res://mortar.gd").SIZE
const DARK:=Color("39434e")
const IRON:=Color("64717b")
const STEEL:=Color("97a5ae")
const EDGE:=Color("ccd4d5")
const IVORY:=Color("d9d5bd")
const WHITE:=Color("f2efdd")
const SAND:=Color("ac9e7b")
const GRAPHITE:=Color("505c69")
const YELLOW:=Color("ffb735")
const OCHRE:=Color("dc7221")
const BLACK:=Color("1e262e")
const PATH:="res://models/mortars/"
var b:=Builder.new()
var base:MeshInstance3D
var prefix:String
var grain:ImageTexture
var triangles:int

# A shared, tileable finish. The red channel is also the roughness mask.
func finish() -> void:
	var image:=Image.create(256,256,false,Image.FORMAT_L8)
	var random:=RandomNumberGenerator.new()
	random.seed=1325
	for y in 256:
		var brush:=random.randf_range(-.023,.023)
		for x in 256:
			var tone:=.935+brush+random.randf_range(-.042,.042)
			image.set_pixel(x,y,Color(tone,tone,tone))
	image.generate_mipmaps()
	grain=ImageTexture.create_from_image(image)
	var path:=PATH+"finish.res"
	var result:=ResourceSaver.save(grain,path,ResourceSaver.FLAG_COMPRESS)
	assert(result==OK)
	grain.take_over_path(path)

func piece(parent:Node3D,id:String,pos:=Vector3.ZERO) -> MeshInstance3D:
	for i in b.verts.size(): b.verts[i]*=SIZE
	triangles+=b.verts.size()/3
	var mesh:=b.bake()
	var mat:=mesh.surface_get_material(0) as StandardMaterial3D
	mat.metallic=.42 if id in ["Tube","Cradle","Mount","Cassette"] else .22
	mat.roughness=.54 if id=="Tube" else .68
	mat.uv1_triplanar=true
	mat.uv1_scale=Vector3.ONE*1.6
	mat.albedo_texture=grain
	mat.roughness_texture=grain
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
	part.position=pos*SIZE
	b=Builder.new()
	return part

func ring(y:float,h:float,r:float,c:Color) -> void:
	b.rod(Vector3.UP*y,Vector3.UP*(y+h),r,c,36)

func bolt(p:Vector3,n:Vector3,r:=.012) -> void:
	b.rod(p,p+n*.004,r*1.35,DARK,10)
	b.rod(p+n*.004,p+n*.012,r,STEEL,6)
	b.rod(p+n*.012,p+n*.013,r*.48,BLACK,6)

func label(parent:Node3D,caption:String,p:Vector3,angle:float,k:float) -> void:
	var mark:=Label3D.new()
	parent.add_child(mark,true)
	mark.owner=base
	mark.text=caption
	mark.font_size=64
	mark.pixel_size=k*SIZE
	mark.outline_size=0
	mark.double_sided=false
	mark.position=p*SIZE
	mark.rotation.y=angle
	mark.modulate=WHITE
	mark.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mark.visibility_range_end=16.

func build(heavy:bool) -> void:
	triangles=0
	prefix="dragonfire" if heavy else "vasilek"
	var paint:=IVORY if heavy else GRAPHITE
	ring(0,.039,.334,DARK)
	ring(.039,.015,.339,STEEL)
	ring(.054,.019,.296,BLACK)
	ring(.073,.021,.308,IRON)
	ring(.094,.012,.305,STEEL)
	for j in 16:
		var p:=Vector3(.32,.054,0).rotated(Vector3.UP,TAU*j/16)
		bolt(p,Vector3.UP,.009)
	base=piece(null,"Mount")
	ring(.106,.022,.353,GRAPHITE)
	ring(.128,.022,.347,paint)
	ring(.15,.024,.33,DARK)
	b.plate(Vector3(0,.194,.04),Vector3(.77 if heavy else .66,.102,.64),IRON,.036)
	for s:float in [-1.,1.]:
		var x:=s*(.244 if heavy else .205)
		var n:=Vector3.RIGHT*s
		b.plate(Vector3(x,.332,.023),Vector3(.116,.342,.335),paint,.039,Vector3(.23,0,0))
		b.plate(Vector3(x,.282,-.177),Vector3(.106,.182,.244),DARK,.018,Vector3(.35,0,0))
		b.plate(Vector3(x,.32,-.198),Vector3(.113,.14,.191),paint,.021,Vector3(.35,0,0))
		for y in [.29,.333,.376]:
			b.plate(Vector3(x,y,-.294+(y-.326)*.35),Vector3(.068,.014,.026),BLACK,.004,Vector3(.35,0,0))
		var hub:=Vector3(x,.43,0)
		b.rod(hub,hub+n*.078,.14,DARK,28)
		b.rod(hub+n*.078,hub+n*.094,.134,STEEL,28)
		b.rod(hub+n*.094,hub+n*.105,.104,GRAPHITE,24)
		b.rod(hub+n*.105,hub+n*.114,.066,IRON,12)
		b.rod(hub+n*.114,hub+n*.12,.042,STEEL,8)
		for j in 6:
			bolt(hub+n*.105+Vector3.UP.rotated(n,TAU*j/6)*.084,n,.007)
		b.plate(Vector3(x,.263,.256),Vector3(.158,.168,.17),DARK)
		b.plate(Vector3(x,.276,.346),Vector3(.123,.101,.027),paint,.009)
		b.plate(Vector3(x,.276,.362),Vector3(.082,.023,.009),OCHRE if heavy else YELLOW,.003)
		if not heavy:
			var top:=Vector3(.342*s,.42,-.082)
			var foot:=Vector3(.33*s,.209,-.321)
			b.rod(top,foot,.031,STEEL,16)
			b.rod(foot,foot.lerp(top,.56),.048,DARK,16)
			b.rod(foot.lerp(top,.5),foot.lerp(top,.57),.051,IRON,16)
			b.plate(foot,Vector3(.135,.095,.113),GRAPHITE,.015)
	var head:=piece(base,"Traverse")
	b.plate(Vector3(0,0,.026),Vector3(.346 if heavy else .285,.248,.42),GRAPHITE,.036)
	b.plate(Vector3(0,0,.211),Vector3(.287,.195,.093),STEEL,.024)
	b.plate(Vector3(0,0,.246),Vector3(.242,.158,.062),DARK,.016)
	b.plate(Vector3(0,.127,.053),Vector3(.23,.034,.203),paint,.011)
	for j in 5:
		b.plate(Vector3(0,.145,-.005+j*.031),Vector3(.166,.009,.014),DARK,.002)
	var pivot:=piece(head,"Cradle",Vector3(0,.43,0))
	pivot.rotation.x=1.03 if heavy else .85
	tube(heavy)
	piece(pivot,"Tube")
	if heavy: dragon(head)
	else: cassette(head)
	var scene:=PackedScene.new()
	var result:=scene.pack(base)
	assert(result==OK)
	result=ResourceSaver.save(scene,PATH+prefix+".tscn")
	assert(result==OK)
	print(prefix," triangles ",triangles)
	base.free()

func band(a:float,z:float,r:float,c:Color,end:=-1.) -> void:
	b.rod(Vector3.FORWARD*a,Vector3.FORWARD*z,r,c,32,end)

func tube(heavy:bool) -> void:
	var length:=.89 if heavy else 1.04
	var r:=.135 if heavy else .078
	band(.12,length-.035,r,IRON,.85*r)
	band(.16,.211,.17 if heavy else .147,BLACK)
	band(.211,.244,.173 if heavy else .149,STEEL)
	if heavy:
		band(.244,.49,.171,IVORY,.152)
		for j in 8:
			var theta:=TAU*j/8
			var axis:=Vector3.UP.rotated(Vector3.BACK,theta)
			b.plate(axis*.16+Vector3.FORWARD*.36,Vector3(.049,.024,.196),SAND,.009,Vector3(-.07,0,theta))
			b.plate(axis*.168+Vector3.FORWARD*.366,Vector3(.029,.012,.126),DARK,.004,Vector3(-.07,0,theta))
		band(.49,.514,.156,STEEL)
		band(.514,.558,.144,OCHRE)
		band(.558,.579,.144,WHITE)
		band(.579,.648,.145,GRAPHITE,.132)
		for j in 3: band(.66+j*.035,.672+j*.035,.128,STEEL)
	else:
		band(.244,.36,.128,GRAPHITE,.111)
		for j in 10: band(.351+j*.032,.368+j*.032,.104-j*.0016,GRAPHITE)
		band(.676,.709,.088,STEEL)
		band(.709,.729,.086,YELLOW)
		b.rod(Vector3(0,-.146,-.05),Vector3(0,-.146,-.704),.048,DARK,20)
		b.rod(Vector3(0,-.146,-.704),Vector3(0,-.146,-.797),.035,STEEL,20)
		for z in [-.298,-.655,-.768]:
			b.plate(Vector3(0,-.094,z),Vector3(.131,.196,.051),IRON,.014)
			for s in [-1.,1.]: bolt(Vector3(.065*s,-.133,z),Vector3.RIGHT*s,.012)
	band(length-.127,length-.108,r*1.03,STEEL)
	band(length-.108,length-.036,r*1.09,DARK)
	band(length-.036,length-.014,r*1.09,IRON,r)
	band(length-.014,length,r,EDGE)
	band(length,length+.002,r*.868,GRAPHITE)
	band(length+.002,length+.003,r*.752,BLACK)

func dragon(head:Node3D) -> void:
	for s:float in [-1.,1.]:
		var n:=Vector3.RIGHT*s
		b.plate(Vector3.ZERO,Vector3(.154,.414,.683),DARK,.055)
		b.plate(Vector3(s*.056,.015,-.029),Vector3(.129,.39,.61),SAND,.041)
		b.plate(Vector3(s*.085,.043,-.055),Vector3(.112,.301,.538),IVORY,.039)
		b.plate(Vector3(s*.072,.019,.264),Vector3(.138,.292,.129),IVORY,.024)
		b.plate(Vector3(s*.132,.047,-.046),Vector3(.027,.217,.43),WHITE,.01)
		b.plate(Vector3(s*.146,.071,-.059),Vector3(.012,.111,.366),DARK,.005)
		for j in 3:
			b.plate(Vector3(.155*s,.071,-.191+j*.033),Vector3(.009,.058,.018),OCHRE,.003,Vector3(-.33,0,0))
		for i in 7:
			b.plate(Vector3(s*.147,-.028,-.176+i*.045),Vector3(.011,.035,.021),GRAPHITE,.003,Vector3(.29,0,0))
		for y in [-.076,.164]:
			for z in [-.256,.151]: bolt(Vector3(s*.14,y,z),n,.01)
		# Recessed lifting grip and two steel end stops on each service door.
		for z in [-.226,.095]:
			b.rod(Vector3(s*.112,.17,z),Vector3(s*.112,.229,z),.014,IRON,10)
			b.plate(Vector3(s*.113,.163,z),Vector3(.048,.019,.053),SAND,.005)
		b.rod(Vector3(s*.112,.229,-.226),Vector3(s*.112,.229,.095),.014,STEEL,10)
		b.rod(Vector3(s*.112,.229,-.176),Vector3(s*.112,.229,.048),.018,GRAPHITE,12)
		b.plate(Vector3(.012*s,.201,-.066),Vector3(.094,.018,.403),WHITE,.005)
		b.plate(Vector3(.01*s,.212,-.113),Vector3(.061,.007,.229),OCHRE,.002)
		b.plate(Vector3(.064*s,.014,.329),Vector3(.086,.203,.016),GRAPHITE,.004)
		for j in 4:
			b.plate(Vector3(.064*s,-.049+j*.042,.339),Vector3(.061,.016,.011),STEEL,.004)
		var door:=piece(head,"Port" if s<0 else "Starboard",Vector3(.425*s,.374,0))
		label(door,"MWT",Vector3(.154*s,.072,-.002),s*PI/2,.00112)
	b.plate(Vector3.ZERO,Vector3(.42,.244,.2),SAND,.032)
	b.plate(Vector3(0,.01,.095),Vector3(.366,.185,.054),IVORY,.019)
	b.plate(Vector3(0,.016,.122),Vector3(.297,.113,.016),DARK,.005)
	for i in 4:
		b.plate(Vector3(0,-.024+i*.027,.133),Vector3(.264,.011,.01),STEEL,.002)
	for s in [-1,1]:
		b.rod(Vector3(.164*s,.02,0),Vector3(.164*s,-.328,0),.029,STEEL,16)
		b.plate(Vector3(s*.146,.125,0),Vector3(.051,.018,.117),OCHRE,.004)
		bolt(Vector3(s*.159,-.071,.122),Vector3.BACK,.008)
	var lift:=piece(head,"Lift",Vector3(0,.39,.411))
	label(lift,"DF   /   01",Vector3(0,.088,.128),0.,.00058)

func cassette(head:Node3D) -> void:
	# Folded graphite covers, replaceable side plate and raised seam flanges.
	b.plate(Vector3(-.263,.328,.255),Vector3(.289,.256,.384),DARK,.036)
	b.plate(Vector3(-.289,.35,.27),Vector3(.258,.245,.35),GRAPHITE,.026)
	b.plate(Vector3(-.299,.485,.268),Vector3(.289,.057,.381),IRON,.013)
	b.plate(Vector3(-.31,.514,.264),Vector3(.222,.018,.304),GRAPHITE,.006)
	for j in 5: b.plate(Vector3(-.313,.526,.16+.044*j),Vector3(.143,.012,.022),DARK,.004)
	for j in 3: b.plate(Vector3(-.289,.295+j*.045,.45),Vector3(.194,.018,.018),STEEL,.006)
	for z in [.11,.424]:
		b.plate(Vector3(-.421,.352,z),Vector3(.018,.19,.021),STEEL,.004)
		for y in [.29,.409]: bolt(Vector3(-.431,y,z),Vector3.LEFT,.008)
	b.plate(Vector3(-.419,.361,.268),Vector3(.021,.119,.282),BLACK,.005)
	b.plate(Vector3(-.432,.328,.268),Vector3(.01,.012,.244),YELLOW,.003)
	b.plate(Vector3(.342,.345,.25),Vector3(.407,.081,.311),IRON,.017)
	b.plate(Vector3(.346,.307,.251),Vector3(.351,.026,.267),DARK,.007)
	b.plate(Vector3(.34,.354,.409),Vector3(.344,.056,.023),BLACK,.006)
	for i in 4:
		b.plate(Vector3(.24+i*.054,.354,.422),Vector3(.027,.047,.006),YELLOW,.002,Vector3(0,0,-.42))
	for s in [-1,1]:
		b.plate(Vector3(.13*s,.232,.365),Vector3(.068,.117,.165),IRON,.01)
		bolt(Vector3(.13*s,.24,.448),Vector3.BACK,.013)
	# Protected latch and a painted inspection strip above the cassette guide.
	for x in [-.397,-.183]:
		b.plate(Vector3(x,.365,.454),Vector3(.041,.122,.034),IRON,.008)
		b.rod(Vector3(x,.403,.464),Vector3(x,.403,.482),.012,EDGE,8)
		b.plate(Vector3(x,.353,.474),Vector3(.026,.046,.017),YELLOW,.003)
	b.plate(Vector3(-.29,.437,.454),Vector3(.159,.06,.021),BLACK,.005)
	b.rod(Vector3(-.437,.526,.16),Vector3(-.437,.526,.396),.013,STEEL,10)
	for z in [.16,.396]: b.rod(Vector3(-.437,.526,z),Vector3(-.388,.482,z),.014,IRON,8)
	var rack:=piece(head,"Rack")
	label(rack,"ВК   /   03",Vector3(-.29,.437,.466),0.,.00049)
	label(rack,"ВЕКТОР",Vector3(-.432,.381,.269),-PI/2,.00089)
	for s in [-1,1]:
		b.plate(Vector3(0,0,s*.119),Vector3(.368,.181,.031),GRAPHITE,.008)
		b.plate(Vector3(0,0,s*.138),Vector3(.345,.117,.012),BLACK,.003)
		b.plate(Vector3(0,-.059,s*.145),Vector3(.329,.014,.006),YELLOW,.002)
		b.plate(Vector3(0,.084,s*.133),Vector3(.348,.023,.024),STEEL,.006)
		for x in [-.151,.151]: bolt(Vector3(x,.018,s*.145),Vector3.BACK*s,.009)
	for j in 4:
		var x:=(j-1.5)*.11
		b.plate(Vector3(x,0,0),Vector3(.021,.175,.217),IRON,.005)
		b.plate(Vector3(x,.088,0),Vector3(.027,.017,.217),STEEL,.004)
	for j in 3:
		b.plate(Vector3(.18,0,(j-1)*.063),Vector3(.02,.136,.035),YELLOW,.006,Vector3(.22,0,0))
	var tray:=piece(head,"Cassette",Vector3(.343,.484,.248))
	label(tray,"ВЕКТОР",Vector3(0,.009,.147),0.,.00096)
	b.plate(Vector3.ZERO,Vector3(.078,.19,.186),YELLOW,.014)
	b.plate(Vector3(0,.1,0),Vector3(.068,.017,.145),DARK,.005)
	b.plate(Vector3(0,.11,0),Vector3(.044,.008,.109),STEEL,.002)
	var cell:=piece(tray,"Cell0",Vector3(-.11,0,0))
	for j in [1,2]:
		var copy:=cell.duplicate() as MeshInstance3D
		tray.add_child(copy)
		copy.owner=base
		copy.name="Cell%d"%j
		copy.position.x=(j-1)*.11*SIZE

func _init() -> void:
	finish()
	build(true)
	build(false)
	quit()
