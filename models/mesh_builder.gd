extends RefCounted

# Грани задаются по обходу снаружи. Для Godot разворачиваем порядок вершин.
var verts := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var offset := Vector3.ZERO
var frame := Basis.IDENTITY

func face(a: Vector3,b: Vector3,c: Vector3,tint: Color) -> void:
	var n := (b-a).cross(c-a)
	if n.length_squared()<1e-18:
		return
	n = frame*n.normalized()
	for p: Vector3 in [a,c,b]:
		verts.append(offset+frame*p)
		normals.append(n)
		colors.append(tint)

func quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,tint: Color) -> void:
	face(a,b,c,tint)
	face(a,c,d,tint)

func plate(p: Vector3,size: Vector3,tint: Color,cut := .03,rot := Vector3.ZERO) -> void:
	var f := Basis.from_euler(rot)
	var h := size*.5
	var r := minf(cut,minf(h.x,minf(h.y,h.z))*.88)
	for axis in 3:
		var x := f[(axis+1)%3]
		var y := f[(axis+2)%3]
		var z := f[axis]
		var u := x*(h[(axis+1)%3]-r)
		var v := y*(h[(axis+2)%3]-r)
		for s: float in [-1.0,1.0]:
			var center := p+z*h[axis]*s
			quad(center-u-v*s,center+u-v*s,center+u+v*s,center-u+v*s,tint)
			for t: float in [-1.0,1.0]:
				var edge := p+u*s+v*t
				var a := edge+x*s*r
				var b := edge+y*t*r
				var k := z*(h[axis]-r)*s*t
				quad(a-k,b-k,b+k,a+k,tint.lightened(.045))
	for i: float in [-1.0,1.0]:
		for j: float in [-1.0,1.0]:
			for k: float in [-1.0,1.0]:
				var side := Vector3(i,j,k)
				var a := p+f*((h-Vector3.ONE*r)*side)
				var b := a+f.x*i*r
				var c := a+f.y*j*r
				var d := a+f.z*k*r
				if i*j*k>0:
					face(b,c,d,tint)
				else:
					face(c,b,d,tint)

func rod(a: Vector3,b: Vector3,r: float,tint: Color,count := 10,end := -1.0) -> void:
	var dir := (b-a).normalized()
	var x := dir.cross(Vector3.UP if absf(dir.y)<.98 else Vector3.RIGHT).normalized()
	var y := dir.cross(x)
	var tip := r if end<0 else end
	var u := x
	for i in count:
		var angle := TAU*(i+1)/count
		var v := x*cos(angle)+y*sin(angle)
		quad(a+u*r,a+v*r,b+v*tip,b+u*tip,tint)
		face(a,a+v*r,a+u*r,tint)
		face(b,b+u*tip,b+v*tip,tint)
		u = v

func bake() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = .72
	result.surface_set_material(0,mat)
	return result
