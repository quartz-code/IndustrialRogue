extends "res://models/burmalda_pilot.gd"
## Same articulated feline skeleton, black coat and luminous green irises.
func build(art: Art) -> void:
	super.build(art)
	_head.name = "Kuzma"
	_head.scale = Vector3(.94,1.08,1.)
	_tag.hide()
	for ear in _ears: ear.scale = Vector3(.84,.72,.92)
	for eye in _eyes: eye.scale = Vector3.ONE*1.08
	for part: MeshInstance3D in find_children("*","MeshInstance3D",true,false):
		var arrays := part.mesh.surface_get_arrays(0)
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		for i in colors.size():
			var c := colors[i]
			if part in _eyes:
				if c.r>c.b and c.g>c.b:
					c = Color("41655a").lerp(Color("acff99"),c.g)
			elif part.name!="Whiskers":
				var fur := Color("060913").lerp(Color("38475a"),c.v*.71)
				c = Color(fur,c.a)
			colors[i] = c
		arrays[Mesh.ARRAY_COLOR] = colors
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		part.mesh = m

func watch(clock: float, turn: float, coil: float) -> void:
	pose(clock,1,coil)
	_head.rotation.y = clampf(turn,-.7,.7)+.09*sin(clock*1.6)
	_head.rotation.x = -.19-.19*coil+.07*sin(clock*2.)
	_head.position.y -= .32*coil
	for i in 2:
		_ears[i].rotation.z -= SIDES[i]*.32*coil
		_paws[i].position.y += .14
