extends Control

# Shared 1280 x 720 layout for the two workshop screens.
const Ink = preload("res://ui/ink.gd")
const Parts = preload("res://parts.gd")
const BORDER := Color("414d5c")
const MUTED := Color("a8b7c6")
const TILE := Color("242e3b")
const PANEL := Color("1c232f")
const ALERT := Color("ff9271")
const PAGE := Color("121822")
var controls: Control
var game
var p

func reset_controls() -> void:
	if controls:
		remove_child(controls)
		controls.queue_free()
	controls=Control.new()
	add_child(controls)
	queue_redraw()

func button(label:String,x:int,y:int,width:int,callback:Callable,primary:=false,height:=44,px:=17) -> Button:
	var btn:=Button.new()
	controls.add_child(btn)
	btn.position=Vector2(x,y)
	btn.size=Vector2(width,height)
	btn.text=label
	btn.focus_mode=FOCUS_NONE
	btn.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size",px)
	for state in ["normal","hover","pressed"]:
		var frame:=StyleBoxFlat.new()
		var active:bool=state!="normal"
		frame.bg_color=(Ink.PAPER if active else Ink.GOLD) if primary else (BORDER if active else TILE)
		frame.border_color=Ink.MILK if active else BORDER
		frame.set_border_width_all(0 if primary else 1)
		frame.set_corner_radius_all(4)
		btn.add_theme_stylebox_override(state,frame)
		var key:String="font_color" if state=="normal" else "font_"+state+"_color"
		btn.add_theme_color_override(key,Ink.INK if primary else Ink.MILK)
	btn.pressed.connect(callback)
	return btn

func tab(label:String,x:int,y:int,w:int,callback:Callable,current:bool,h:=44,px:=17) -> void:
	var btn:=button(label,x,y,w,callback,false,h,px)
	var frame:=StyleBoxFlat.new()
	frame.bg_color=PANEL if current else PAGE
	frame.border_width_bottom=3 if current else 1
	frame.border_color=Ink.GOLD if current else BORDER
	btn.add_theme_stylebox_override("normal",frame)
	btn.add_theme_color_override("font_color",Ink.GOLD if current else MUTED)

func quiet(label:String,x:int,y:int,w:int,action:Callable,active:=false,h:=44,px:=17) -> Button:
	var btn:=button(label,x,y,w,action,false,h,px)
	var fill:=StyleBoxFlat.new()
	fill.bg_color=PANEL if active else Color.TRANSPARENT
	fill.border_width_left=3 if active else 0
	fill.border_color=Ink.GOLD
	btn.add_theme_stylebox_override("normal",fill)
	btn.add_theme_color_override("font_color",Ink.GOLD if active else MUTED)
	return btn

func frame(g:Ink,title:String) -> void:
	g.box(0,0,1280,720,PAGE)
	g.zenit(43,29,33,g.GOLD)
	g.text(93,56,title,28,g.MILK,210,g.LEFT,g.heavy)
	g.box(44,88,1192,1,PANEL)
	g.box(44,610,1192,1,PANEL)
	var amount:="%d кр."%p.credits
	var x:=1229-minf(g.heavy.get_string_size(amount,g.LEFT,-1,21).x,186)
	g.circle(x-21,48,9,g.GOLD)
	g.circle(x-21,48,5,PAGE)
	g.text(x,56,amount,21,g.PAPER,1236-x,g.RIGHT,g.heavy)

func short_text(value:String,font:Font,px:int,width:int) -> String:
	if font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x<=width: return value
	while not value.is_empty() and font.get_string_size(value+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width:
		value=value.left(-1)
	return value+"…"

func preview_stage(dimensions:Vector2i) -> SubViewport:
	var stage:=SubViewport.new()
	stage.size=dimensions
	stage.own_world_3d=true
	stage.transparent_bg=true
	stage.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(stage)
	var cam:=Camera3D.new()
	stage.add_child(cam)
	cam.fov=36
	cam.name="Camera"
	cam.environment=Environment.new()
	cam.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_color=Color("dfdfea")
	cam.environment.ambient_light_energy=.75
	var sun:=DirectionalLight3D.new()
	stage.add_child(sun)
	sun.rotation_degrees=Vector3(-50,-32,0)
	sun.light_energy=.78
	var fill:=DirectionalLight3D.new()
	stage.add_child(fill)
	fill.rotation_degrees=Vector3(-28,142,0)
	fill.light_color=Color("c4e1ff")
	fill.light_energy=.45
	var shadow:=MeshInstance3D.new()
	shadow.name="Contact"
	var plane:=PlaneMesh.new()
	plane.size=Vector2(4.5,5.7)
	shadow.mesh=plane
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://assets/shaders/contact.gdshader")
	shadow.material_override=mat
	stage.add_child(shadow)
	return stage
