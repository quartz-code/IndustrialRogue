extends RefCounted

const Service=preload("res://models/service.gd")
const Parts=preload("res://parts.gd")
const Ink=preload("res://ui/ink.gd")
const CELL:=Vector2i(444,296)

# One static render for the entire shelf. Only the garage camera needs to orbit.
static func studio(parent:Control,resolution:Vector2i) -> SubViewport:
	var viewport:=SubViewport.new()
	viewport.size=resolution
	viewport.own_world_3d=true
	viewport.transparent_bg=true
	viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
	parent.add_child(viewport)
	var cam:=Camera3D.new()
	cam.name="Camera"
	viewport.add_child(cam)
	cam.fov=36
	cam.environment=Environment.new()
	cam.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_color=Color("dfdfea")
	cam.environment.ambient_light_energy=.75
	var sun:=DirectionalLight3D.new()
	viewport.add_child(sun)
	sun.rotation_degrees=Vector3(-50,-32,0)
	sun.light_energy=.78
	var fill:=DirectionalLight3D.new()
	viewport.add_child(fill)
	fill.rotation_degrees=Vector3(-28,142,0)
	fill.light_color=Color("c4e1ff")
	fill.light_energy=.45
	return viewport

static func shelf(parent:Control,art,products:Array) -> SubViewport:
	if Parts.PRODUCTS[products[0]]<0: return null
	var viewport:=studio(parent,Vector2i(CELL.x*products.size(),CELL.y))
	var stand:=Node3D.new()
	viewport.add_child(stand)
	var cam:Camera3D=viewport.get_node("Camera")
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=2.
	cam.position.z=4.
	# Each cell spans 3 × 2 world units. Fit the projected bounds, including the gun base.
	for i in products.size():
		var code:int=Parts.PRODUCTS[products[i]]
		var part:=Service.component(art,stand,code)
		var bounds:=part.get_aabb()
		for child in part.get_children():
			if child is MeshInstance3D: bounds=bounds.merge(child.transform*child.get_aabb())
		var yaw:float={"wheel":1.02,"gun":1.04,"motor":2.58,"cooler":2.62}.get(Parts.spec(code).kind,-.56)
		var basis:=Basis(Vector3.RIGHT,.32)*Basis(Vector3.UP,yaw)
		var box:AABB=Transform3D(basis,Vector3.ZERO)*bounds
		var scale:=minf(2.6/box.size.x,1.63/box.size.y)
		part.basis=basis.scaled(Vector3.ONE*scale)
		part.position=Vector3(3.*(i-(products.size()-1)*.5),0,0)-box.get_center()*scale
	return viewport

static func background(canvas:Control,rect:Rect2) -> void:
	var a:=rect.position
	var b:=rect.end
	canvas.draw_polygon(PackedVector2Array([a,Vector2(b.x,a.y),b,Vector2(a.x,b.y)]),
		PackedColorArray([Color("344655"),Color("273642"),Color("627c88"),Color("8ca2a6")]))
