extends "res://models/burmalda_pilot.gd"
## Same articulated feline skeleton, black coat and luminous green irises.
var controls: Array[MeshInstance3D] = []
var arms: Array[MeshInstance3D] = []

static func handle(side: float) -> Vector3:
	return Vector3(-side*.12,.77,-.05)

func build(art: Art) -> void:
	super.build(art)
	_head.name = "Kuzma"
	_head.scale = Vector3(1.04,1.,1.)
	_tag.hide()
	for ear in _ears: ear.scale = Vector3(1.,1.14,1.)
	_chest.position = Vector3(0,3.17,-6.27)
	for eye in _eyes:
		eye.scale = Vector3(.89,.82,.87)
		eye.position.z = -.96
	for lid in _upper+_lower:
		lid.scale = Vector3(.89,.82,.87)
		lid.position.z = -.96
	for i in 2:
		var arm := CoatSurface.new()
		arm.oval(Vector3.ZERO,Vector3(.531,.615,.838),SMOKE,22,true)
		var forearm := _attach(self,arm.mesh(),"Forearm",Vector3(.92*SIDES[i],3.28,-7.03))
		forearm.rotation.x = .18
		arms.append(forearm)
		_paws[i].position.z = -7.52
		_paws[i].scale = Vector3(1.07,1.,1.)
	for part: MeshInstance3D in find_children("*","MeshInstance3D",true,false):
		var arrays := part.mesh.surface_get_arrays(0)
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		for i in colors.size():
			var c := colors[i]
			if part in _eyes:
				if c.r>c.b and c.g>c.b:
					c = Color("2c806e").lerp(Color("b2f6aa"),minf(1.,c.g*1.36))
			elif part.name!="Whiskers":
				var fur := Color("060913").lerp(Color("485367"),c.v*.69)
				if part in _ears and c.r>c.g*1.23: fur = Color("402d41")
				if part==_chest and c.r>c.g*2.: fur = Color("268479")
				c = Color(fur,c.a)
			colors[i] = c
		arrays[Mesh.ARRAY_COLOR] = colors
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		part.mesh = m

func _body() -> ArrayMesh:
	var b := CoatSurface.new()
	b.oval(Vector3.ZERO,Vector3(1.35,1.68,1.15),SMOKE,36,true)
	b.oval(Vector3(0,.64,-.25),Vector3(1.12,1.03,1.),CHARCOAL,28,true)
	for s: float in SIDES:
		b.oval(Vector3(.85*s,.1,-.38),Vector3(.65,.94,.64),SMOKE,22,true)
	return b.mesh()

func watch(clock: float, turn: float, coil: float, stage := 1, hit := 0., kick := 0.) -> void:
	pose(clock,1,coil)
	var listen := 1.-coil if stage==3 else 0.
	var tracking := clampf(turn,-.55,.55)
	var duck := smoothstep(.44,.9,hit)
	var flinch := smoothstep(.79,.94,hit)
	var intent := minf(1.,coil+absf(kick)*.36)
	var scan := listen*sin(clock*3.1)
	_head.rotation.y = tracking+.09*sin(clock*1.6)*(1.-intent)+scan*.16
	_head.rotation.x = .065-.26*coil+.05*sin(clock*2.)-.31*duck+.11*absf(kick)
	_head.rotation.z = .045*sin(clock*1.7)+.14*scan+.105*kick-.18*duck
	_head.position.y -= .175+.195*coil+.31*duck
	_head.position.z = ORIGIN.z-.13*coil+.17*duck
	_chest.position.y = 3.17-.09*coil-.16*duck
	var to_pilot := transform.affine_inverse()
	for i in 2:
		var s: float = SIDES[i]
		_ears[i].rotation.z -= s*(.33*intent+.64*duck+.13*s*scan)
		_ears[i].rotation.y += .31*scan+.27*tracking
		_eyes[i].rotation.y += .23*tracking+.13*listen*sin(clock*3.1+.44)
		# Preserve the inherited blink even while squinting at the target.
		_upper[i].rotation.x = lerpf(minf(_upper[i].rotation.x,1.02-.37*intent),-.073,flinch)
		_lower[i].rotation.x = lerpf(maxf(_lower[i].rotation.x,-.93+.15*intent),-.066,flinch)
		if controls.is_empty(): continue
		# The pilot faces local -Z and sits inside a +Z pod. Solve each paw
		# from the moving grip in pod space so the hand cannot slide off.
		var lever := controls[i]
		lever.rotation.x = .36*coil+.29*tracking*s-.35*duck-.32*maxf(0.,-s*kick)+.053*sin(clock*2.7+i)
		var grip := lever.transform*handle(s)
		var paw := _paws[1-i]
		paw.position = to_pilot*(grip+Vector3(0,.125,-.04))
		paw.rotation.x = .045-.48*lever.rotation.x
		var elbow := Vector3(-s*.88,_chest.position.y+.38,-6.61)
		var reach := paw.position-elbow
		arms[1-i].position = elbow.lerp(paw.position,.45)
		arms[1-i].rotation.x = atan2(reach.y,-reach.z)
		arms[1-i].scale.z = clampf(reach.length()*.94,.65,1.38)

# Applied after watch() so lid and ear motion never accumulates.
func spot(t: float) -> void:
	var alert := smoothstep(.44,.59,t)
	var follow := 1.-smoothstep(.04,.5,t)
	var pounce := smoothstep(.82,1.14,t)
	if t>1.5: return
	var squint := .82*(1.-alert)+.27*pounce
	_head.rotation.z += .19*sin(PI*smoothstep(.46,1.1,t))
	for i in 2:
		var side: float = SIDES[i]
		var release := 1.-smoothstep(1.14,1.5,t)
		_ears[i].rotation.z += side*(.31*sin(TAU*smoothstep(.37+i*.09,.75+i*.09,t))-.19*pounce)*release
		_eyes[i].rotation.y += (.27*follow+.15*side*alert)*release
		_upper[i].rotation.x = lerpf(_upper[i].rotation.x,-.073,squint*release)
		_lower[i].rotation.x = lerpf(_lower[i].rotation.x,-.066,squint*release)
