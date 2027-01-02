extends RefCounted
## The two game exports share a fixed Mount, a yawing Traverse and local
## +X pitch hinges. Their forward axis is -Z. Offsets below are relative
## to the roof socket, in the same model space used by Arsenal.

const Parts = preload("res://parts.gd")
const RM127=preload("res://models/turrets/rm127.glb")
const SCALE:=Parts.TURRET_SCALE
const BAKHCHA = preload("res://models/turrets/bakhcha.glb")
const BEREZHOK = preload("res://models/turrets/berezhok.glb")
const DRAGON=preload("res://models/mortars/dragonfire.tscn")
const VASILEK=preload("res://models/mortars/vasilek.tscn")
const PRIMARY_FLASH := .115
const SECONDARY_FLASH := .28
const BAKHCHA_AXIS := Vector3(0,.2196,-.342)
const BEREZHOK_AXIS := Vector3(0,.1952,-.3136)
const AGS_AXIS := Vector3(.04736,.3872,.2464)

static func bounds(code:int) -> AABB:
	# The assembly preview needs the complete silhouette, including children.
	if code in Parts.MORTARS: return AABB(Vector3(-.89,0,-1.2),Vector3(1.78,1.99,2.02))
	if code==27: return AABB(Vector3(-.46,0,-1.16),Vector3(.92,.8,1.66))
	if code==23: return AABB(Vector3(-.47,0,-1.61)*SCALE,Vector3(.94,.59,2.1)*SCALE)
	return AABB(Vector3(-.56,0,-1.16)*SCALE,Vector3(1.12,.56,1.62)*SCALE)

static func create(root:Node3D,code:int) -> MeshInstance3D:
	if code in Parts.MORTARS:
		var mortar:=(DRAGON if code==25 else VASILEK).instantiate() as MeshInstance3D
		root.add_child(mortar)
		return mortar
	if code==27:
		var model:=RM127.instantiate()
		var base:=model.find_child("Mount",true,false) as MeshInstance3D
		var yaw:=model.find_child("Traverse",true,false) as Node3D
		base.get_parent().remove_child(base)
		yaw.get_parent().remove_child(yaw)
		model.free()
		root.add_child(base)
		base.add_child(yaw)
		yaw.rotation.y=-PI/2
		return base
	var scene:Node = (BAKHCHA if code==23 else BEREZHOK).instantiate()
	var head:=scene.find_child("Traverse",true,false) as Node3D
	var mount:=head.get_parent() as MeshInstance3D
	# Keep the same MeshInstance3D contract as every other garage part.
	if mount!=scene:
		mount.get_parent().remove_child(mount)
		scene.free()
	root.add_child(mount)
	mount.scale=Vector3.ONE*SCALE
	(head.get_node("Elevation") as Node3D).rotation.x=deg_to_rad(7. if code==23 else 10.)
	if code==24:
		(head.get_node("AGS") as Node3D).rotation.x=atan(.53)
	return mount

static func pivot(code:int) -> Vector3:
	return Vector3.UP*SCALE*(BAKHCHA_AXIS.y if code==23 else BEREZHOK_AXIS.y)

static func optic(code:int,yaw:float) -> Vector3:
	var center:=Vector3(.144,.486,-.1152) if code==23 else Vector3(-.1376,.3776,.128)
	return center.rotated(Vector3.UP,yaw)*SCALE

static func launch_direction(code:int,yaw:float,pitch:float) -> Vector3:
	# Bakhcha fires through Elevation. Berezhok's side pods sit on Traverse.
	var axis:=Vector3.FORWARD.rotated(Vector3.RIGHT,pitch) if code==23 else Vector3.FORWARD
	return axis.rotated(Vector3.UP,yaw)

static func muzzle(code:int,channel:int,yaw:float,pitch:float) -> Vector3:
	# Channels 0, 1, 2 are the primary, secondary and guided-round effects.
	var tip:Vector3
	if code==23:
		var offset:=Vector3(.0558,0,-1.0944) if channel==0 else Vector3(-.0252,0,-1.2564)
		tip=BAKHCHA_AXIS+offset.rotated(Vector3.RIGHT,pitch)
	elif channel==0:
		tip=BEREZHOK_AXIS+Vector3.FORWARD.rotated(Vector3.RIGHT,pitch)*.8416
	elif channel==1:
		tip=AGS_AXIS+Vector3.FORWARD.rotated(Vector3.RIGHT,clampf(pitch,.2,1.28))*.319
	else:
		tip=Vector3(.4928,.2624,-.31)
	return tip.rotated(Vector3.UP,yaw)*SCALE

static func pose(node:Node3D,g:Dictionary,_dt:float) -> void:
	var turn:=node.get_node("Traverse") as Node3D
	var guns:=turn.get_node("Elevation") as Node3D
	turn.rotation.y=g.yaw
	guns.rotation.x=g.pitch
	# The sight yaw is absolute in the vehicle frame. Subtract the turret's
	# yaw so independent tracking continues when the gun traverses away.
	var tracking:=Basis.from_euler(Vector3(g.optic_pitch,g.optic_yaw-g.yaw,0.))
	(turn.get_node("Panorama") as Node3D).basis=tracking
	(turn.get_node("Observer") as Node3D).basis=tracking
	var primary:=.028*pow(clampf(g.flash/PRIMARY_FLASH,0.,1.),2.)
	var secondary:=.048*pow(clampf(g.secondary_flash/SECONDARY_FLASH,0.,1.),2.)
	if g.code==23:
		(guns.get_node("Companion") as Node3D).position.z=primary
		(guns.get_node("Barrel") as Node3D).position.z=secondary
	else:
		(guns.get_node("Barrel") as Node3D).position.z=primary
		(guns.get_node("Tip") as Node3D).position.z=primary
		var ags:=turn.get_node("AGS") as Node3D
		ags.rotation.x=clampf(g.get("arc_pitch",g.pitch+.24),.2,1.28)
		(ags.get_node("Tube") as Node3D).position.z=secondary*.45
	if g.chip:
		var chip:=node.get_parent().get_node_or_null("roof_ai") as Node3D
		if chip:
			chip.basis=turn.basis
			chip.position=node.position+turn.basis*Parts.adapter(g.code)
