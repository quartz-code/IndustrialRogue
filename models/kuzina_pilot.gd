extends "res://models/burmalda_pilot.gd"
## Same articulated feline anatomy, with Kuzina's uneven bib, white mittens
## and low amber gaze.
const WHITE := Color("e8dfd3")
var asleep := 0.

func _init() -> void:
	_fur = Color("13111e")
	_tip = Color("302b3e")
	_muzzle = WHITE
	_chin = WHITE

func build(art: Art) -> void:
	super.build(art)
	_head.name = "Kuzina"
	_head.scale = Vector3(.98,.94,.98)
	_tag.hide()
	for i in 2:
		_ears[i].scale.y = .87 if i==0 else .76
		_paws[i].scale = Vector3.ONE*.84
		_eyes[i].scale = Vector3(.92,.89,.92)
		_upper[i].scale = _eyes[i].scale
		_lower[i].scale = _eyes[i].scale

func _markings(p: Vector3, n: Vector3, cheek: float, socket: float, _bridge: float) -> Color:
	var edge := p.y+.06+absf(p.x)*.58+.04*sin(p.x*11.)+.07*p.x
	var blaze := (1.-smoothstep(-.12,.025,edge))*smoothstep(.2,.72,-n.z)
	var black := _fur.lerp(_tip,cheek*.35+.19*maxf(0.,n.y))
	return black.lerp(Color("090812"),socket*.69).lerp(WHITE,blaze)

func _eye() -> ArrayMesh:
	var b := CoatSurface.new()
	# Radial colour striations under a domed cornea. The pupil moves with the globe.
	for j in 33:
		var a := .61*PI*j/32.
		for i in 65:
			var angle := -TAU*i/64.
			var n := Vector3(cos(angle)*sin(a),sin(angle)*sin(a),-cos(a))
			var fleck := sin(41.*angle)+cos(23.*angle)
			var shade := smoothstep(-.72,.86,-n.y)
			var col := Color("b66b14").lerp(Color("ffcd55"),shade)
			col = col.lerp(Color("f4d696"),(.36+.14*fleck)*(1.-smoothstep(.79,1.25,a)))
			col = col.lerp(INK,smoothstep(1.02,1.18,a))
			var pupil := n.x*n.x*3.34+n.y*n.y*.75
			col = INK.lerp(col,smoothstep(.305,.336,pupil))
			col = col.lerp(Color("483730"),.36*smoothstep(.18,.43,n.y))
			b.put(n*RADIUS,n,col)
	b.join(0,64)
	for glint: Vector3 in [Vector3(.088,.141,.041),Vector3(.176,.074,.026),Vector3(-.14,-.188,.018)]:
		var first := b.start()
		for j in 3:
			for i in 17:
				var uv := Vector2(glint.x,glint.y)+Vector2.from_angle(TAU*i/16.)*glint.z*j*.5
				var p := Vector3(uv.x,uv.y,-sqrt(RADIUS*RADIUS-uv.length_squared()))
				b.put(p+Vector3.FORWARD*.006,Vector3.FORWARD,Color.WHITE)
		b.join(first,16)
	return b.mesh()

func _body() -> ArrayMesh:
	var b := CoatSurface.new()
	b.oval(Vector3.ZERO,Vector3(1.31,1.66,1.03),_fur,32,true)
	b.oval(Vector3(0,.28,-.77),Vector3(.82,.94,.46),WHITE,28,true)
	for side: float in SIDES:
		b.oval(Vector3(.97*side,-.14,-.38),Vector3(.55,.95,.79),_fur,22,true)
		for j in 9:
			var u := float(j)/8.
			var root := Vector3((.025+.58*u)*side,.11+.35*u*u,-1.13+.28*u*u)
			var tip := root+Vector3((.07+.15*u)*side,-.78+.12*cos(j*2.7+side),-.065)
			var first := b.start()
			for i in 2:
				b.put(root+Vector3((i-.5)*.23,0,0),Vector3.FORWARD,WHITE,true)
				b.put(tip+Vector3(.003*i,0,0),Vector3.FORWARD,WHITE,true)
			b.join(first,1)
	return b.mesh()

func _paw() -> ArrayMesh:
	var b := CoatSurface.new()
	b.oval(Vector3(0,.26,.45),Vector3(.4,.51,.66),_fur,22,true)
	b.oval(Vector3(0,.08,-.09),Vector3(.46,.395,.51),WHITE,24,true)
	for i in 4:
		var x := i-1.5
		b.oval(Vector3(x*.201,-.047,-.43+.06*x*x),Vector3(.165,.228,.21),WHITE,16,true)
	return b.mesh()

func pose(time: float, stage: int, gait: float) -> void:
	super.pose(time,stage,gait)
	_head.rotation.x -= .004+.23*asleep
	_head.rotation.z = .031+.024*sin(time*1.52)
	_head.position.y -= asleep*.24
	for i in 2:
		var side: float = SIDES[i]
		_ears[i].rotation.z -= side*(.18+.09*i+.25*asleep)
		_upper[i].rotation.x = lerpf(_upper[i].rotation.x*(.58 if stage==1 else .79),-.06,asleep)
		_lower[i].rotation.x = lerpf(_lower[i].rotation.x,-.05,asleep)
		_paws[i].position.z = -8.009+i*.025
		_paws[i].position.y += 1.31+.048*i + .044*gait
		_paws[i].position.x = side*.91
		_paws[i].rotation.z = 0.

func answer(t: float) -> void:
	var lift := smoothstep(0.,.28,t)-smoothstep(.87,1.42,t)
	_paws[1].position.y += lift*.48
	_paws[1].rotation.z = lift*.36*sin(t*12.)
	_head.rotation.x += .17*lift
