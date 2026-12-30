extends Node3D
## Кадр собирается заново после reset(). Источник времени — сам босс.
const Art = preload("res://art.gd")
const Builder = preload("res://models/mesh_builder.gd")
const Bot = preload("res://models/bots.gd")
const COPPER := Color("ea762e")
const CERAMIC := Color("ffdfa6")
const BLUE := Color("087dfd")
const ICE := Color("95f8ff")
const HOT := Color("fff5c3")
const RED := Color("ff2538")
const MAROON := Color("701a2d")
const FLOOR := .105
const SEGMENTS := 320

var pins: Array[MeshInstance3D] = []
var lamps: Array[MeshInstance3D] = []
var halos: Array[MeshInstance3D] = []
var strokes := MultiMesh.new()
var glow := MultiMesh.new()
var glowing := 0
var used := 0
var live := Bot._glow(ICE)
var idle := Bot._glow(COPPER)
var active_ring := Bot._glow(BLUE)
var idle_ring := Bot._glow(Art.INK)

func build(art: Art) -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	var shell := _anchor()
	var lights := Builder.new()
	lights.rod(Vector3.UP*2.045,Vector3.UP*2.296,.524,ICE,12)
	lights.rod(Vector3.UP*.43,Vector3.UP*.54,.47,ICE,12)
	var strip := lights.bake()
	var halo := Builder.new()
	for i in 32:
		if i%8>=6: continue
		var p := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/32.)
		var q := Vector3.RIGHT.rotated(Vector3.UP,(i+1)*TAU/32.)
		halo.quad(p*.87,p,q,q*.87,BLUE)
	var ring := halo.bake()
	for i in 2:
		var pole := MeshInstance3D.new()
		pole.mesh = shell
		add_child(pole)
		art.surface(pole,Color.WHITE,"crawler")
		pins.append(pole)
		var lamp := _marker(pole,strip)
		lamps.append(lamp)
		var pulse := _marker(pole,ring)
		pulse.position.y = FLOOR
		halos.append(pulse)
	# Два пакета на всю сцену. Меняются только матрицы и цвет.
	_batch(strokes,SEGMENTS, false)
	_batch(glow,120, true)
	reset()

func _batch(batch: MultiMesh, capacity: int, halo: bool) -> void:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	if halo:
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		paint.albedo_color = Color(.16,.66,1.,.51)
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = not halo
	batch.mesh = BoxMesh.new()
	batch.custom_aabb = AABB(Vector3(-64,-4,-64),Vector3(128,28,128))
	batch.instance_count = capacity
	var lines := MultiMeshInstance3D.new()
	lines.multimesh = batch
	lines.material_override = paint
	lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lines)

func _marker(parent: Node3D, model: Mesh) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = model
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece)
	return piece

func _anchor() -> ArrayMesh:
	# Высота 2,5 м, диаметр у опор 1,5 м. Изоляторы, открытая обмотка и контакт.
	var b := Builder.new()
	b.rod(Vector3.ZERO,Vector3.UP*.32,.72,Art.INK,8,.55)
	b.rod(Vector3.UP*.28,Vector3.UP*.44,.58,COPPER,8,.51)
	b.rod(Vector3.UP*.43,Vector3.UP*2.45,.34,Art.INK,12)
	b.rod(Vector3.UP*.54,Vector3.UP*.77,.52,Art.INK,12,.43)
	b.rod(Vector3.UP*.69,Vector3.UP*1.72,.38,Color("772f21"),12)
	for i in 6:
		var base := Vector3.UP*(.79+i*.15)
		b.rod(base,base+Vector3.UP*.116,.486,COPPER,12,.458)
		b.rod(base,base+Vector3.UP*.029,.495,CERAMIC,12)
	b.rod(Vector3.UP*1.67,Vector3.UP*1.87,.42,CERAMIC,12,.58)
	b.rod(Vector3.UP*1.87,Vector3.UP*2.05,.589,Art.INK,12)
	b.rod(Vector3.UP*2.29,Vector3.UP*2.42,.61,Art.INK,12,.57)
	b.rod(Vector3.UP*2.42,Vector3.UP*2.5,.51,COPPER,12,.38)
	for i in 4:
		b.frame = Basis(Vector3.UP,i*PI*.5)
		b.plate(Vector3(.573,.32,0),Vector3(.28,.65,.25),Art.STEEL,.044,Vector3(0,0,.26))
		b.rod(Vector3(.665,.264,0),Vector3(.74,.264,0),.084,Art.INK,6)
		b.plate(Vector3(.51,1.215,0),Vector3(.136,1.334,.143),Art.INK)
		b.plate(Vector3(.58,1.22,0),Vector3(.031,.71,.074),Art.GOLD)
	return b.bake()

func reset() -> void:
	used = 0
	glowing = 0
	_flush()
	for pole in pins: pole.hide()

func hide_pin(i: int) -> void:
	pins[i].hide()

func pin(i: int, pos: Vector3, lit: bool, clock: float) -> void:
	pins[i].position = pos
	pins[i].show()
	lamps[i].material_override = live if lit else idle
	halos[i].material_override = active_ring if lit else idle_ring
	halos[i].rotation.y = clock*2.8 if lit else 0.
	halos[i].scale = Vector3.ONE*(1.32+.14*sin(clock*12.) if lit else 1.05)

func _flush() -> void:
	strokes.visible_instance_count = used
	glow.visible_instance_count = glowing

func _stroke(a: Vector3, b: Vector3, width: float, color: Color, height := 0., bloom := 0.) -> void:
	var axis := b-a
	if axis.length_squared()<.0001 or used>=SEGMENTS: return
	var up := Vector3.RIGHT if absf(axis.normalized().y)>.99 else Vector3.UP
	var size := Vector3(width,height if height>0. else width,axis.length()+width*.25)
	var frame := Basis.looking_at(axis,up).scaled_local(size)
	strokes.set_instance_transform(used,Transform3D(frame,(a+b)*.5))
	strokes.set_instance_color(used,color)
	used += 1
	if bloom>0. and glowing<glow.instance_count:
		var outer := frame.scaled_local(Vector3(bloom,bloom,1.08))
		glow.set_instance_transform(glowing,Transform3D(outer,(a+b)*.5))
		glowing += 1

func _arc(a: Vector3, b: Vector3, clock: float, spread: float, width: float, color: Color, forks := false) -> void:
	var count := clampi(ceili(a.distance_to(b)*1.6),7,36)
	var side := a.direction_to(b).cross(Vector3.UP).normalized()
	var prev := a
	# Обе клеммы остаются на месте, рисунок меняется ступенчато при 18 Гц.
	var phase := floorf(clock*18.)*3.71
	for j in count:
		var t := float(j+1)/count
		var end := a.lerp(b,t)
		var signal_phase := phase+2.7*j+.69*j*j
		var sway := sin(signal_phase)+.54*cos(phase+4.4*j)
		if j<count-1:
			end += (Vector3.UP*sway+side*cos(signal_phase*.67))*spread*sin(PI*t)
		_stroke(prev,end,width,color,0.,2.8 if forks else 0.)
		if forks and j%5==1:
			var dir := (end-prev).normalized()
			var branch := (side*cos(signal_phase)+Vector3.UP*sin(signal_phase)).normalized()
			var knee := end+dir*.43+branch*.87
			var tip := knee+branch*.21-dir*.3
			_stroke(end,knee,.082,ICE)
			_stroke(knee,tip,.062,ICE)
			_stroke(tip,tip+branch*.61+dir*.41,.043,Color.WHITE)
		prev = end

func tether(a: Vector3, b: Vector3, clock: float) -> void:
	# На безопасном зацепе виден импульс, бегущий вдоль натянутой тяги.
	_stroke(a,b,.096,BLUE,0.,2.35)
	_arc(a,b,clock,.165,.062,ICE)
	var t := fposmod(clock*2.2,1.)
	_stroke(a.lerp(b,t),a.lerp(b,minf(1.,t+.11)),.176,Color.WHITE)
	_flush()

func _warning(a: Vector3, b: Vector3, progress: float, fence: bool) -> void:
	var start := Vector3(a.x,FLOOR,a.z)
	var end := Vector3(b.x,FLOOR,b.z)
	var axis := start.direction_to(end)
	var side := axis.cross(Vector3.UP)
	var count := clampi(roundi(start.distance_to(end)/1.62),2,30)
	var size := .17 if fence else .09
	_stroke(start,end,size*2.1,MAROON,.033)
	for j in count:
		var u := float(j)/count
		var v := (j+.69)/count
		var lift := Vector3.UP*.036
		_stroke(start.lerp(end,u)+lift,start.lerp(end,v)+lift,size*1.68,RED,.02)
		if fence:
			_stroke(a.lerp(b,u),a.lerp(b,v),size*.86,RED)
	# Сходящиеся стрелки дублируют отсчёт на земле и в поле зрения водителя.
	for k in (2 if fence else 1):
		var t := (.085+.373*progress) if fence else (.23+.71*progress)
		var dir := axis if k==0 else -axis
		if k==1: t = 1.-t
		var tip := start.lerp(end,t)+Vector3.UP*.08
		var high := a.lerp(b,t)
		for s in 2:
			var signum := 1. if s else -1.
			_stroke(tip,tip-dir*.68+side*signum*.78,.235,HOT,.037)
			if fence:
				_stroke(high,high-dir*.48+Vector3.UP*signum*.445,.107,HOT)

func danger(a: Vector3, b: Vector3, progress: float, hit: bool, clock: float) -> void:
	if hit:
		_arc(a,b,clock,.44,.17,Color.WHITE,true)
		_arc(a,b,clock+.173,.61,.087,ICE)
		_arc(a,b,clock+.47,.24,.093,BLUE)
	else:
		_warning(a,b,clampf(progress,0.,1.),true)
	_flush()

func sight(a: Vector3, b: Vector3, progress: float) -> void:
	var u := clampf(progress,0.,1.)
	_warning(a,b,u,false)
	_stroke(a,b,.043+u*.046,RED)
	var axis := a.direction_to(b).cross(Vector3.UP).normalized()
	for i in 2:
		var side := axis if i==0 else -axis
		var p := b+side*lerpf(1.7,.42,u)
		_stroke(p,p+side*.37+Vector3.UP*.42,.094,RED)
		_stroke(p,p+side*.37+Vector3.DOWN*.42,.094,RED)
	_flush()

func shot(i: int, a: Vector3, b: Vector3) -> void:
	_stroke(a,b,.169,Color.WHITE,0.,2.78)
	_arc(a,b,i*.43,.235,.087,BLUE)
	var axis := a.direction_to(b)
	var side := axis.cross(Vector3.UP).normalized()
	for j in 4:
		var spoke := side.rotated(axis,j*PI*.5+PI*.25)
		_stroke(a,a+axis*.82+spoke*.44,.105,ICE)
	_flush()

func trail(i: int, a: Vector3, b: Vector3) -> void:
	var side := a.direction_to(b).cross(Vector3.UP)*(.16 if i==0 else -.16)
	_stroke(a,b,.062,BLUE,0.,2.35)
	_stroke(a,a.lerp(b,.55),.099,ICE)
	_stroke(a.lerp(b,.26)+side,a.lerp(b,.87)+side,.037,ICE)
	_flush()
