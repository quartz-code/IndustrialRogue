extends "res://tests/smoke.gd"

const Coat=preload("res://livery.gd")
const Rendering=preload("res://rendering.gd")

func press_at(pos:Vector2) -> void:
	for down in [true,false]:
		var click:=InputEventMouseButton.new()
		click.position=pos
		click.button_index=MOUSE_BUTTON_LEFT
		click.pressed=down
		root.push_input(click,true)

func material(node:MeshInstance3D) -> ShaderMaterial:
	return node.material_override as ShaderMaterial

func run() -> void:
	game=Game.new()
	var p:=game.profile
	p.path="user://customization.save"
	root.add_child(game)
	game.set_physics_process(false)
	await physics_frame
	p.credits=500
	check(p.buy_car(),"second car")
	var stats:=p.stats(p.mounted)
	var old:Dictionary=p.current.style.duplicate(true)
	var other:Dictionary=p.cars[2].style.duplicate(true)
	check(Coat.valid(old) and Coat.resolved(old,p.chassis)==Coat.preset(0),"legacy v3 default")
	Action.use(game,6)
	game.open_fleet()
	var fleet=game.hud.panel.get_child(-1)
	await process_frame
	press_at(fleet.global_position+Vector2(756,654))
	check(fleet.editor!=null,"open from garage button")
	if not fleet.editor:
		quit(1)
		return
	var e=fleet.editor
	var cam:Camera3D=fleet.viewport.get_node("Camera")
	var start:=cam.transform
	var click:=InputEventMouseButton.new()
	click.position=fleet.global_position+Vector2(490,290)
	click.pressed=true
	click.button_index=MOUSE_BUTTON_LEFT
	root.push_input(click,true)
	var motion:=InputEventMouseMotion.new()
	motion.position=click.position+Vector2(110,220)
	motion.relative=Vector2(110,220)
	root.push_input(motion,true)
	click.pressed=false
	root.push_input(click,true)
	check(not e.dragging and e.pitch<=1.18 and cam.transform!=start,"mouse orbit and pitch clamp")
	click.button_index=MOUSE_BUTTON_WHEEL_UP
	click.pressed=true
	root.push_input(click,true)
	click.pressed=false
	root.push_input(click,true)
	check(e.zoom<1.,"wheel zoom")
	e.view(0)
	check(cam.transform.is_equal_approx(start),"reset camera")
	await process_frame
	press_at(fleet.global_position+Vector2(1011,229))
	check(e.draft==Coat.preset(1),"click preset")
	var mat:=material(fleet.rig.get_node("Suspension").get_child(1))
	var wheel:=material(game.objects[12])
	var shared:=Rendering._palette.size()
	for i in 8:
		e.preset(i)
		check(e.draft==Coat.preset(i) and mat.get_shader_parameter("coat_primary")==Color(e.draft.primary),"preset %d"%i)
	for i in 6:
		e.pattern(i)
		check(mat.get_shader_parameter("design")==i,"pattern %d"%i)
	for i in 4:
		e.select(i)
		e.color("#a1b2c%d"%i)
		var k:String=Coat.CHANNELS[i]
		check(e.draft[k]=="a1b2c%d"%i and mat.get_shader_parameter("coat_"+k)==Color(e.draft[k]),k)
	e.copy_color()
	e.select(0)
	e.color(fleet.clipboard)
	check(e.draft.primary==e.draft.rims,"paste")
	e.change_mode(true)
	e.sliders[2].value=50
	check(e.draft.primary!=e.draft.rims and e.hex.text==e.draft.primary.to_upper(),"HSV to HEX")
	e.back()
	await process_frame
	check(e.confirming and e.sliders.is_empty(),"confirm from advanced color editor")
	e.back()
	check(e.advanced and e.sliders.size()==3 and e.hex.text==e.draft.primary.to_upper(),"resume advanced color editor")
	e.color("##x")
	check(e.message!="","invalid hex")
	e.select(5)
	for n in [-1,0,9,99]:
		e.plate(n)
		var mark:Label3D=fleet.rig.get_node("FleetMark0")
		check(mark.visible==(n>=0) and (n<0 or mark.text.ends_with("%02d"%n)),"mark %d"%n)
	e.back()
	check(e.confirming and p.current.style==old,"pending changes")
	e.back()
	e.discard()
	check(p.current.style==old and mat.get_shader_parameter("design")==0,"undo")
	fleet.customize()
	e=fleet.editor
	e.preset(4)
	e.preset(0)
	check(e.draft==e.original,"factory reset")
	e.preset(5)
	var real:=p.path
	p.path="user://missing-directory/cannot-save"
	e.apply()
	check(p.current.style==old and e.message!="" and fleet.editor==e,"rollback failed write")
	p.path=real
	for key in ["plate","accent","pattern","decals"]:
		var bad:=Coat.preset(3)
		bad[key]=[1] if key=="decals" else "BAD!"
		check(not p.set_style(1,bad),"reject "+key)
	e.apply()
	check(p.current.style==Coat.preset(5) and p.cars[2].style==other and p.credits==250,"free independent save")
	check(p.stats(p.mounted)==stats,"all engineering stats unchanged")
	check(wheel.get_shader_parameter("coat_rims")==Color(p.current.style.rims),"live rim")
	check(material(game.hood).get_shader_parameter("design")==4,"live hood")
	await process_frame
	await process_frame
	var baseline:=get_node_count()
	for i in 10:
		fleet.customize()
		fleet.editor.preset(i%8)
		fleet.editor.discard()
		await process_frame
	await process_frame
	check(get_node_count()==baseline and material(fleet.rig.get_node("Suspension").get_child(1))==mat and Rendering._palette.size()==shared,"stable nodes and materials")
	fleet.browse(2)
	fleet.customize()
	fleet.editor.preset(1)
	fleet.editor.apply()
	check(wheel.get_shader_parameter("coat_rims")==Color(p.current.style.rims),"inactive save isolated")
	fleet.browse(1)
	fleet.choose()
	Action.use(game,12)
	Action.store(game)
	check(game.switch_car(2),"select second")
	Action.use(game,12)
	Action.store(game)
	Action.use(game,25)
	Action.use(game,12)
	check(p.at(12)==9 and material(game.objects[12]).get_shader_parameter("coat_rims")==Color(p.current.style.rims),"transferred wheel takes recipient finish")
	var loaded:=Game.Profile.new()
	loaded.path=p.path
	check(loaded.restore() and loaded.cars==p.cars,"saved liveries")
	var file:=FileAccess.open(p.path,FileAccess.READ)
	var data:Dictionary=file.get_var()
	file.close()
	data.cars[0].style.plate="100"
	file=FileAccess.open(p.path,FileAccess.WRITE)
	file.store_var(data)
	file.close()
	var digest:=FileAccess.get_sha256(p.path)
	check(not loaded.restore() and loaded.blocked and not loaded.save() and loaded.cars==p.cars and FileAccess.get_sha256(p.path)==digest,"protect corrupt style")
	game.queue_free()
	await create_timer(.4).timeout
	quit(1 if failed else 0)
