extends "res://models/burmalda_pilot.gd"
## Same articulated feline skeleton, black coat and luminous green irises.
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
		_paws[i].position.z = -7.52
		_paws[i].scale = Vector3(1.07,1.,1.)
	for part: MeshInstance3D in find_children("*","MeshInstance3D",true,false):
		var arrays := part.mesh.surface_get_arrays(0)
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		for i in colors.size():
			var c := colors[i]
			if part in _eyes:
				if c.r>c.b and c.g>c.b:
					c = Color("427564").lerp(Color("c2ffae"),minf(1.,c.g*1.36))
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

func watch(clock: float, turn: float, coil: float) -> void:
	pose(clock,1,coil)
	_head.rotation.y = clampf(turn,-.6,.6)+.09*sin(clock*1.6)
	_head.rotation.x = .065-.26*coil+.05*sin(clock*2.)
	_head.position.y -= .175+.195*coil
	for i in 2:
		_ears[i].rotation.z -= SIDES[i]*.32*coil
		_paws[i].position.y = 3.25+.064*sin(clock*2.7+i)
