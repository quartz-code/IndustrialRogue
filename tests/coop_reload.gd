extends SceneTree
func _initialize() -> void:
	if not OS.get_environment("XDG_DATA_HOME").begins_with(ProjectSettings.globalize_path("res://.local-test/enet.")):
		quit(1)
		return
	var p:=preload("res://profile.gd").new()
	if not p.restore() or p.receipts.size()!=2 or p.outings!=2 or not p.blueprint:
		quit(1)
		return
	var before:=p.credits
	for key in p.receipts:
		if not p.settle(key,true,100,300,180.,12.,true) or p.credits!=before:
			quit(1)
			return
	var path:=p.path
	p.path="user://missing/profile.save"
	var token:="abcdef0123456789abcdef0123456789"
	if p.settle(token,false,2,6,2.,5.,false) or p.credits!=before or p.receipts.has(token) or p.outings!=2:
		quit(1)
		return
	p.path=path
	if not p.settle(token,false,2,6,2.,5.,false) or not p.restore() or p.credits!=before+6 or p.outings!=3:
		quit(1)
		return
	print("RELOAD, ROLLBACK, RETRY PASS")
	quit()
