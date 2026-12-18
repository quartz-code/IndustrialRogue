extends "res://models/mesh_builder.gd"

const DARK := Color("242936")
const BLUE := Color("435363")
const RUST := Color("c7552e")
const PAINT := Color("e4a43d")
const STEEL := Color("818992")
const PAPER := Color("efdeb6")
const SCREEN := Color("64cec5")
const POSTER := "res://assets/zenit.png"
static var cache := {}

static func batch(art: RefCounted, root: Node3D, kind: StringName) -> MeshInstance3D:
	if not cache.has(kind):
		var builder := new()
		builder.call(kind)
		cache[kind] = builder.bake()
	var mesh := MeshInstance3D.new()
	mesh.mesh = cache[kind]
	art.surface(mesh,Color.WHITE,"workshop")
	root.add_child(mesh)
	return mesh

static func obstacle(art: RefCounted, root: Node3D, pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	root.add_child(body)
	body.position = pos
	art.collider(body,size)

static func garage(art: RefCounted,root: Node3D) -> void:
	batch(art,root,&"bay")
	obstacle(art,root,Vector3(0,1.52,8.06),Vector3(11,3.04,1.21))
	obstacle(art,root,Vector3(8.13,1.35,1.71),Vector3(1.22,2.7,3.94))
	for s: float in [-1,1]:
		obstacle(art,root,Vector3(5.58*s,.74,-7.97),Vector3(3.66,1.48,1.19))
		var fan := batch(art,root,&"impeller")
		fan.position = Vector3(s*4.74,3.78,-8.07)
		var rotor := fan.create_tween().set_loops()
		rotor.tween_property(fan,"rotation:z",s*TAU,2.72+.31*s).from(0.0)
		var bulb: MeshInstance3D = art.box(root,Vector3(s*3.22,4.32,-8.36),Vector3(.32,.08,.105),SCREEN)
		art.surface(bulb,SCREEN,"indicator")
		var blink := bulb.create_tween().set_loops()
		blink.tween_interval(2.2)
		blink.tween_callback(bulb.hide)
		blink.tween_interval(.13)
		blink.tween_callback(bulb.show)
	poster(root,Vector3(6.91,3.25,-8.45),0.0)
	poster(root,Vector3(5.86,2.79,8.53),PI)
	var notice: Label3D = art.sign3(root,Vector3(0,4.19,8.54),"ЗЕНИТ   /   РЕМОНТНАЯ СМЕНА\nКаждый списанный узел создаёт рабочее место",PAPER,.0066)
	notice.rotation.y = PI
	var panel: MeshInstance3D = art.box(root,Vector3(3.768,1.41,1),Vector3(.01,.78,1.26),DARK)
	art.surface(panel,Color("28494f"),"display")
	var sweep: MeshInstance3D = art.box(root,Vector3(3.759,1.11,1),Vector3(.008,.015,1.2),SCREEN)
	var scan := sweep.create_tween().set_loops()
	scan.tween_property(sweep,"position:y",1.769,2.7).from(1.11)
	var shelf: MeshInstance3D = art.box(root,Vector3(-4.52,2.483,0),Vector3(.191,.048,5.81),PAPER)
	art.surface(shelf,PAPER,"indicator")
	for z in [-2,0,2]:
		var indicator: MeshInstance3D = art.box(root,Vector3(-3.693,.964,z),Vector3(.037,.067,.5),SCREEN)
		art.surface(indicator,SCREEN,"indicator")
	dust(root)

static func arena(art: RefCounted, root: Node3D) -> void:
	batch(art,root,&"yard_lines")
	for j in 4:
		var frame := Basis(Vector3.UP,j*PI/2)
		for s in [-1,1]:
			var sign_node: Label3D = art.sign3(root,frame*Vector3(36*s,5.95,-45.77),"ЗЕНИТ\n0%d"%(j+1),PAPER,.014)
			sign_node.basis = frame
		var text: String = ["КРАНОВАЯ","РЕЗЕРВУАРЫ","ТЭЦ","ОТГРУЗКА"][j]
		var marker: Label3D = art.sign3(root,frame*Vector3(0,2.94,-44.12),text,PAPER,.0127)
		marker.basis = frame

static func poster(root: Node3D, location: Vector3, angle: float) -> void:
	if not cache.has(POSTER):
		if ResourceLoader.exists(POSTER):
			cache[POSTER] = load(POSTER)
		else:
			var image := Image.new()
			if image.load_png_from_buffer(FileAccess.get_file_as_bytes(POSTER))!=OK:
				return
			image.generate_mipmaps()
			cache[POSTER] = ImageTexture.create_from_image(image)
	var sheet := Sprite3D.new()
	sheet.texture = cache[POSTER]
	sheet.position = location
	sheet.rotation.y = angle
	sheet.pixel_size = 2.85/sheet.texture.get_height()
	sheet.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sheet.transparent = false
	sheet.modulate = Color("e9cfab")
	root.add_child(sheet)

static func dust(root: Node3D) -> void:
	var dust_cloud := CPUParticles3D.new()
	var grain := QuadMesh.new()
	grain.size = Vector2(.018,.018)
	var tint := StandardMaterial3D.new()
	tint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tint.albedo_color = Color(1,.83,.49,.5)
	tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	grain.material = tint
	dust_cloud.mesh = grain
	dust_cloud.position = Vector3(0,3,-4.7)
	dust_cloud.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust_cloud.emission_box_extents = Vector3(2.37,1.1,2.7)
	dust_cloud.amount = 65
	dust_cloud.lifetime = 7
	dust_cloud.gravity = Vector3(.012,-.067,.014)
	dust_cloud.initial_velocity_min = .02
	dust_cloud.initial_velocity_max = .14
	dust_cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(dust_cloud)

func impeller() -> void:
	for i in 7:
		var a := TAU*i/7
		plate(Vector3(cos(a),sin(a),0)*.475,Vector3(.623,.211,.079),STEEL,.031,Vector3(.11,.12,a-.31))
	rod(Vector3.ZERO,Vector3.BACK*.14,.214,PAINT,12,.139)

func bay() -> void:
	for s: float in [-1,1]:
		var p := Vector3(s*4.74,3.78,-8.33)
		plate(p+Vector3.FORWARD*.16,Vector3(2.26,2.26,.196),BLUE,.123)
		rod(p+Vector3.FORWARD*.1,p+Vector3.BACK*.09,1.046,STEEL,28)
		rod(p,p+Vector3.BACK*.17,.905,DARK,28)
		for j in range(-2,3):
			var start := p+Vector3(j*.31,-.862,.427)
			rod(start,start+Vector3.UP*1.72,.019,DARK,6)
		for j in 7:
			var start := Vector3(7.21*s,4.32,j*2.35-8.3)
			rod(start,start+Vector3.BACK*2.36,.448,BLUE,14)
			rod(start,start+Vector3.BACK*.146,.482,STEEL,14)
		for z in range(-8,9,4):
			plate(Vector3(8.31*s,1.63,z),Vector3(.22,3.11,.54),BLUE)
			plate(Vector3(8.21*s,.44,z),Vector3(.28,.834,.56),PAINT)
		plate(Vector3(3.19*s,4.32,-8.481),Vector3(.446,.276,.161),DARK)
		# Стальные направляющие кран-балки и кабель-каналы.
		plate(Vector3(2.53*s,5.086,0),Vector3(.173,.38,17.4),DARK)
		plate(Vector3(2.53*s,4.903,0),Vector3(.429,.091,17.4),PAINT)
		for i in 3:
			for j in 12:
				var a := Vector3(s*(4.042+i*.154),4.803,-8.38+1.29*j)
				var b := a+Vector3(0,-.238,.643)
				rod(a,b,.055,DARK,6)
				rod(b,a+Vector3.BACK*1.294,.055,DARK,6)
	plate(Vector3(-4.596,2.558,0),Vector3(.398,.119,5.946),BLUE)
	plate(Vector3(0,4.654,2.6),Vector3(5.48,.382,.43),RUST)
	plate(Vector3(-1.77,4.43,2.6),Vector3(.926,.71,.83),PAINT,.106)
	for i in 7:
		plate(Vector3(-2.12+i*.115,4.47,3.016),Vector3(.056,.297,.036),DARK,.012,Vector3(0,0,-.23))
	# Шкаф секции электропитания и рубильники у правой стены.
	for i in 4:
		var loc := Vector3(8.11,1.47,.226+i)
		plate(loc,Vector3(.967,2.86,.979),BLUE,.067)
		plate(loc+Vector3.LEFT*.51,Vector3(.102,2.635,.856),STEEL)
		plate(loc+Vector3(-.564,.25,.302),Vector3(.106,.425,.087),DARK)
		plate(loc+Vector3(-.562,.58,0),Vector3(.036,.27,.374),PAINT,.015)
		for j in 5:
			plate(loc+Vector3(-.563,-.625-j*.083,0),Vector3(.029,.031,.657),DARK,.009)
	# Верстак, бумажные чертежи и склад у задней стены.
	for s in [-1,1]:
		plate(Vector3(s*4.071,1.43,8.128),Vector3(2.75,2.83,1.019),DARK)
		for j in 3:
			var p := Vector3(s*4.071,.462+j*.899,7.828)
			for k in range(-1,2):
				plate(p+Vector3(k*.856,0,-.014),Vector3(.775,.718,.71),RUST if (k+j)%2 else BLUE)
				plate(p+Vector3(k*.856,.101,-.371),Vector3(.344,.112,.033),PAPER,.013)
	plate(Vector3(0,.587,8.052),Vector3(5.23,1.13,1.17),BLUE)
	plate(Vector3(0,1.183,8.031),Vector3(5.36,.116,1.23),WOOD)
	plate(Vector3(0,1.985,8.564),Vector3(5.3,1.434,.152),DARK)
	for i in 7:
		var p := Vector3(-2.179+i*.726,2.035,8.444)
		plate(p,Vector3(.61,.838,.017),PAPER if i%2 else STEEL,.005,Vector3(0,0,.065*sin(i)))
		plate(p+Vector3(0,.343,-.021),Vector3(.101,.044,.023),RUST)
		for j in 4:
			plate(p+Vector3(0,.198-j*.092,-.041),Vector3(.345+j*.028,.026,.004),DARK,.001)
	for i in 3:
		rod(Vector3(-1.13,1.313,7.6+i*.14),Vector3(-.3,1.313,7.6+i*.14),.069,PAPER,10)
	plate(Vector3(1.28,1.251,7.955),Vector3(1.586,.016,.781),BLUE,.004)
	for i in 3:
		rod(Vector3(.853+i*.391,1.26,7.971),Vector3(.853+i*.391,1.291,7.971),.16,PAPER)
		rod(Vector3(.853+i*.391,1.28,7.971),Vector3(.853+i*.391,1.296,7.971),.139,BLUE)

const WOOD := Color("ad6635")

func yard_lines() -> void:
	for i in 4:
		frame = Basis(Vector3.UP,i*PI/2)
		plate(Vector3(0,2.924,-44.31),Vector3(7,.962,.226),RUST)
		for j in range(-6,7):
			var p := Vector3(j*6,.024,-42)
			quad(p,p+Vector3.BACK*.526,p+Vector3(3.64,0,.526),p+Vector3.RIGHT*3.91,PAINT)
		for j in range(-9,9):
			var a := (j+.07)*PI/36
			var b := (j+.93)*PI/36
			var lhs := Vector3(sin(a),.001,-cos(a))
			var rhs := Vector3(sin(b),.001,-cos(b))
			quad(lhs*17,rhs*17,rhs*17.27,lhs*17.27,Color("ba7641"))

# One static batch per station. The same guard, kiosk and service lines
# are reused for empty and occupied slots.
func station() -> void:
	for z in [-5.,0.,5.]:
		for s in [-1,1]:
			for j in 6:
				plate(Vector3(s*(.55+j*1.1),5.65,z),Vector3(1.34,.085,.12),BLUE,.012,Vector3(0,0,.61 if j%2 else -.61))
		plate(Vector3(0,5.31,z),Vector3(14,.14,.16),BLUE)
	for s in [-1,1]:
		for z in ([-2.,0.,2.] if s==1 else []):
			plate(Vector3(-3.69,.99,z),Vector3(.034,.083,.75),SCREEN)
			plate(Vector3(-4.37,1.04,z),Vector3(1.14,.073,1.41),STEEL)
		plate(Vector3(4.5,1.42,1+s*.718),Vector3(1.25,.68,.054),BLUE)
		plate(Vector3(4.5,.51,1+s*.65),Vector3(1.21,.69,.041),DARK)
		for j in 6:
			plate(Vector3(4.5,.34+.074*j,1+s*.68),Vector3(.92,.027,.049),STEEL)
		for j in 10:
			plate(Vector3((j-4.5)*.381,.018,3.54*s),Vector3(.21,.02,.56),PAINT,.002,Vector3(0,.54*s,0))
		for j in 4:
			plate(Vector3(2.42*s,.015,-4.3+j*2.88),Vector3(1.08,.015,.05),PAPER)
			plate(Vector3(2.42*s,.015,-4.3+j*2.88),Vector3(.05,.015,1.08),PAPER)
		for y in [.38,.6]:
			plate(Vector3(-4.4,y,s*3.01),Vector3(1.26,.097,.046),PAINT)
	plate(Vector3(3.76,1.42,1),Vector3(.034,.71,1.24),BLUE)
	plate(Vector3(3.74,1.19,1),Vector3(.023,.055,.92),SCREEN)
	for j in 10:
		plate(Vector3(-5.3,1.6,-2.61+j*.58),Vector3(.26,3.2,.054),BLUE)
	for y in [.36,1.43,2.52,3.22]:
		plate(Vector3(-5.37,y,0),Vector3(.11,.12,6),DARK)
