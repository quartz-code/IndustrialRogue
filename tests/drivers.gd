extends SceneTree
func _initialize() -> void:
	var p=preload("res://profile.gd").new()
	var d=preload("res://net/driver.gd").new()
	var world:=Node3D.new()
	root.add_child(world)
	d.setup(world,1,{slot=1,nick="Тест",car=preload("res://net/spec.gd").snapshot(p)},false)
	assert(p.stats(p.mounted)==d.run.systems.spec)
	assert(d.body.get_meta("axles").size()==4)
	print("DRIVER PASS")
	quit()
