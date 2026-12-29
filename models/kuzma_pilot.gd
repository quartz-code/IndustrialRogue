extends "res://models/burmalda_pilot.gd"
## Same articulated feline skeleton, black coat and luminous green irises.
func build(art: Art) -> void:
	super.build(art)
	_head.name = "Kuzma"
	_head.scale = Vector3(.986,.99,.97)
	_tag.hide()
	for ear in _ears: ear.scale = Vector3(1.,1.14,1.)
	_chest.position.z = -6.31
	for eye in _eyes:
		eye.scale = Vector3(.89,.82,.87)
		eye.position.z = -.96
	for lid in _upper+_lower:
		lid.scale = Vector3(.89,.82,.87)
		lid.position.z = -.96
	for i in 2:
		var arm := CoatSurface.new()
		arm.oval(Vector3.ZERO,Vector3(.454,.527,.838),SMOKE,22,true)
		var forearm := _attach(self,arm.mesh(),"Forearm",Vector3(.92*SIDES[i],3.24,-7.03))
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
				if part in _ears and c.r>c.g*1.23: fur = Color("583d51")
				if part==_chest and c.r>c.g*2.: fur = Color("268479")
				c = Color(fur,c.a)
			colors[i] = c
		arrays[Mesh.ARRAY_COLOR] = colors
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		part.mesh = m

func watch(clock: float, turn: float, coil: float) -> void:
	pose(clock,1,coil)
	_head.rotation.y = clampf(turn,-.6,.6)+.09*sin(clock*1.6)
	_head.rotation.x = .065-.26*coil+.05*sin(clock*2.)
	_head.position.y -= .32*coil
	for i in 2:
		_ears[i].rotation.z -= SIDES[i]*.32*coil
		_paws[i].position.y = 3.25+.064*sin(clock*2.7+i)
