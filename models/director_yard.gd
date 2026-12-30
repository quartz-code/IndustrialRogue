extends Node3D
## Flat director's proving ground. Geometry only. Local axes match the plan in docs/burmalda.
const Art = preload("res://art.gd")
const Plant = preload("res://models/yard_plant.gd")
const RING := 49.0
const BEND := 16.5
const PAD_RADIUS := 5.0
const COVER := Vector3(12, 4.8, 10)
const ASPHALT := Color("555866")
const COOL := Color("4cd7d0")
var runway := false
var water := ShaderMaterial.new()

# Targeting uses the cover footprint even if a high-mounted gun could see the roof.
static func clear_path(a: Vector3, b: Vector3) -> bool:
	a.y = 0.
	b.y = 0.
	for x: float in [-25.,25.]:
		for z: float in [-25.,25.]:
			var box := AABB(Vector3(x,0,z)-COVER*.5,COVER)
			if box.intersects_segment(a,b) != null: return false
	return true

func build(art: Art) -> void:
	var horizon := art.model(self, "quarry")
	horizon.scale = Vector3(1.54, 1, 1.54)
	horizon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	art.surface(horizon, Color.WHITE, "horizon")
	# Layer 3 receives sight-line queries. Like Scrapyard, cars move on layer 1.
	var ground := art.solid(self, Vector3(0, -.5, 0), Vector3(122, 1, 122), Art.STEEL)
	ground.collision_layer = 4
	ground.collision_mask = 0
	art.surface(ground.get_child(0), Color("c29f77"), "concrete")
	var walls := StaticBody3D.new()
	add_child(walls)
	var steel := Plant.new()
	var lanes := Plant.new()
	var pads := Plant.new()
	for i in 4:
		var frame := Basis(Vector3.UP, -i * PI / 2)
		steel.frame = frame
		lanes.frame = frame
		if not runway: _ring_quarter(lanes)
		var wall := art.collider(walls, Vector3(122, 3, 1))
		wall.transform = Transform3D(frame, frame * Vector3(0, 1.5, -60.5))
		_perimeter(steel)
		if i == 0: _gate(steel, 0, 26, 22)
		if i == 1: _gate(steel, -14, 12, 8)
		if i == 2: _gate(steel, 0, 26, 10)
	steel.frame = Basis.IDENTITY
	lanes.frame = Basis.IDENTITY
	if runway: _airstrip(steel,lanes)
	for s: float in [-1, 1]:
		_cooling(lanes, pads, Vector3(RING*s, 0, 0))
		for t: float in [-1, 1]:
			var p := Vector3(25*s, 0, 25*t)
			art.collider(walls, COVER).position = p + Vector3.UP * COVER.y * .5
			_cover(steel, p, Plant.RUST if s*t < 0 else Plant.TEAL)
	_batch(art, steel, "workshop")
	_batch(art, lanes, "workshop").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_batch(art, pads, "indicator", COOL).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _batch(art: Art, builder: Plant, kind: String, tint := Color.WHITE) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = builder.bake()
	add_child(node)
	art.surface(node, tint, kind)
	return node

# Two triangles per strip, avoiding a separate mesh per paint mark.
func _strip(b: Plant, p: Vector3, width: float, length: float, tint: Color) -> void:
	var x := Vector3.RIGHT * width * .5
	var z := Vector3.BACK * length * .5
	b.quad(p-x-z, p-x+z, p+x+z, p+x-z, tint)

func _arc(b: Plant, p: Vector3, radius: float, width: float, steps: int, tint: Color, dashed := false) -> void:
	var prev := Vector3.FORWARD
	for i in steps:
		var angle := (i+1) * PI / (2*steps)
		var next := Vector3(sin(angle), 0, -cos(angle))
		if not dashed or i%4 < 2:
			b.quad(p+prev*radius, p+next*radius, p+next*(radius+width), p+prev*(radius+width), tint)
		prev = next

func _ring_quarter(b: Plant) -> void:
	var half := RING - BEND
	var corner := Vector3(half, .009, -half)
	_strip(b, Vector3(0, .009, -RING), 2*half, 12, ASPHALT)
	_arc(b, corner, BEND-6, 12, 24, ASPHALT)
	_strip(b, Vector3(0, .015, -32), 17.5, 56, ASPHALT)
	for s: float in [-1, 1]:
		_strip(b, Vector3(0, .023, -RING+s*5.84), 65, .18, Plant.STRIPE)
		_arc(b, corner+Vector3.UP*.014, BEND+s*5.84-.09, .18, 24, Plant.STRIPE)
		_strip(b, Vector3(8.42*s, .025, -30), .21, 24, Plant.GOLD)
	for i in range(-5, 6):
		_strip(b, Vector3(i*5.65, .024, -RING), 3, .32, Plant.STRIPE)
	_arc(b, corner+Vector3.UP*.015, BEND-.16, .32, 20, Plant.STRIPE, true)
	_arc(b, Vector3.UP*.021, 0, 19.25, 32, Plant.BEAM)
	_arc(b, Vector3.UP*.031, 18.9, .35, 40, Plant.GOLD, true)

func _cooling(b: Plant, light: Plant, p: Vector3) -> void:
	for i in 4:
		var frame := Basis(Vector3.UP, i*PI/2)
		b.frame = frame
		light.frame = frame
		var center := frame.inverse()*p
		_arc(b, center+Vector3.UP*.034, 0, PAD_RADIUS, 16, Plant.BLACK)
		_arc(light, center+Vector3.UP*.045, PAD_RADIUS-.43, .43, 16, COOL)
		_strip(light, center+Vector3(0, .045, -1.5), .7, 3, COOL)
	b.frame = Basis.IDENTITY
	light.frame = Basis.IDENTITY

func _cover(b: Plant, p: Vector3, tone: Color) -> void:
	b.plate(p+Vector3.UP*2.35, Vector3(11.9, 4.7, 9.84), Plant.BEAM, .32)
	b.plate(p+Vector3.UP*4.54, Vector3(12, .52, 10), Plant.BLACK, .12)
	b.bumpers(Vector4(p.x, p.z, 11.8, 9.72), 0)
	for s: float in [-1, 1]:
		b.plate(p+Vector3(0, 2.64, s*4.92), Vector3(10.9, 2.78, .12), tone)
		for j in 8:
			b.plate(p+Vector3((j-3.5)*1.3, 2.64, s*4.99), Vector3(.21, 2.68, .06), tone.darkened(.24))
		b.plate(p+Vector3(5.96*s, 2.6, 0), Vector3(.08, 2.6, 7.6), Plant.BLACK)
		for j in 5:
			b.plate(p+Vector3(6*s, 1.7+j*.44, 0), Vector3(.1, .21, 7.3), Plant.SILVER)
		b.plate(p+Vector3(5.96*s, .54, 0), Vector3(.11, .26, 9.3), Plant.GOLD)

func _perimeter(b: Plant) -> void:
	for i in 20:
		var p := Vector3(-57+i*6, 1.5, -60.5)
		b.plate(p, Vector3(5.97, 3, 1), Plant.BEAM, .12)
		b.plate(p+Vector3(0, .85, .5), Vector3(5.8, .26, .08), Plant.STRIPE)
	for s: float in [-1, 1]:
		b.floodlights(Vector3(49*s, 0, -62))
		b.plate(Vector3(36*s, 4, -66), Vector3(19, 8, 6), Plant.BEAM, .29)
		b.building(Vector3(36*s, 9.55, -66), 15, Plant.RUST if s < 0 else Plant.TEAL)
		b.girder(Vector3(26*s, 7.8, -62.7), Vector3(46*s, 7.8, -62.7), 1.45, 10)

# Shutter and gantry stay beyond the wall. Nothing crosses the driveable space.
func _gate(b: Plant, x: float, width: float, height: float) -> void:
	var p := Vector3(x, 0, -62)
	b.plate(p+Vector3.UP*height*.5, Vector3(width, height, 1), Plant.BLACK, .14)
	for i in range(3, int(height)):
		b.plate(p+Vector3(0, i+.43, .5), Vector3(width-.6, .82, .22), Plant.BEAM)
	for s: float in [-1, 1]:
		var edge := p+Vector3(width*.5*s, height*.5, 0)
		b.plate(edge, Vector3(1.65, height+1, 2.3), Plant.GOLD, .19)
		b.plate(edge+Vector3(0, 0, 1.15), Vector3(.69, height-.6, .12), Plant.BLACK)
		for j in 4:
			b.plate(edge+Vector3(0, height*.5-1-j, 1.24), Vector3(.7, .48, .1), Art.RED)
	b.plate(p+Vector3.UP*height, Vector3(width+3, 1.35, 2.6), Plant.GOLD, .14)
	b.girder(p+Vector3(-width*.5, height+.66, 0), p+Vector3(width*.5, height+.66, 0), 2.5, 12)

func _airstrip(b: Plant, paint: Plant) -> void:
	var film := MeshInstance3D.new()
	var surface := PlaneMesh.new()
	surface.size = Vector2(34.,120.)
	water.shader = preload("res://assets/shaders/kv_runway.gdshader")
	film.mesh = surface
	film.material_override = water
	film.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(film)
	film.position.y = .052
	_strip(paint,Vector3.UP*.021,34.,120.,Color("3a424f"))
	_strip(paint,Vector3.UP*.016,119.,18.,ASPHALT)
	for i in range(-6,7):
		_strip(paint,Vector3(0,.044,i*7.),.34,4.2,Plant.STRIPE)
	for s: float in [-1.,1.]:
		_strip(paint,Vector3(16.*s,.042,0),.24,119.,Plant.STRIPE)
		for j in 10:
			_strip(paint,Vector3((j-4.5)*2.71,.045,52.*s),1.31,9.2,Plant.STRIPE)
		for j in 20:
			var p := Vector3(s*16.76,.12,-57.+6.*j)
			b.plate(p,Vector3(.62,.27,.68),Plant.BLACK)
			b.plate(p+Vector3.UP*.17,Vector3(.52,.18,.46),Plant.GOLD)
		var signboard := Label3D.new()
		add_child(signboard)
		signboard.text = "V    В Е К Т О Р    /    02"
		signboard.font_size = 100
		signboard.pixel_size = .021
		signboard.position = Vector3(0,8. if s>0 else 17.,s*61.)
		signboard.rotation.y = PI if s>0 else 0.
		signboard.modulate = Color("ffc559")
	var tow := Vector3(-19.,0.,-69.)
	b.plate(tow+Vector3.UP*11.,Vector3(5.,22.,5.),Plant.BEAM,.44)
	for i in 3:
		b.plate(tow+Vector3.UP*(21.+i*2.),Vector3(10.,1.,9.),Plant.STRIPE,.34)
	b.plate(tow+Vector3.UP*23.,Vector3(9.,3.,8.),Plant.TEAL)
	b.rod(tow+Vector3.UP*25.,tow+Vector3.UP*32.,.14,Plant.SILVER)
