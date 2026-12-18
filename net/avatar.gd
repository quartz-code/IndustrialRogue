extends Node3D
# Socket contract for a future visual rig. No skeleton or camera is required.
var head:Node3D
var socket:Node3D
var label:Label3D
var part:Node3D
var carried:=-1
var velocity:=Vector3.ZERO
var member:Dictionary
var art
var color:Color

func anchor(parent:Node3D,key:String,pos:Vector3) -> Node3D:
	var node:Node3D=art.group(parent,pos)
	node.name=key
	return node

func setup(factory,m:Dictionary) -> void:
	art=factory
	color=preload("res://net/spec.gd").COLORS[m.slot]
	anchor(self,"Visual",Vector3.ZERO)
	head=anchor(self,"Head",Vector3.UP*1.58)
	anchor(self,"RightHand",Vector3(.34,1.12,-.32))
	anchor(self,"LeftHand",Vector3(-.34,1.12,-.32))
	socket=anchor(self,"Carried",Vector3(0,1.1,-.72))
	anchor(self,"Seat",Vector3.UP*.85)
	label=art.sign3(self,Vector3.UP*1.98,m.nick,color,.0037)
	label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	label.double_sided=true
	var diamond:MeshInstance3D=art.box(head,Vector3.ZERO,Vector3.ONE*.15,color)
	diamond.rotation=Vector3(.76,.6,.78)
	art.box(head,Vector3(0,0,-.25),Vector3(.038,.038,.34),color)
	for s in [-1,1]:
		art.box(head,Vector3(.044*s,0,-.38),Vector3(.035,.035,.15),color).rotation.y=s*.77
	position=m.pos
	update_state(m)

func update_state(m:Dictionary) -> void:
	member=m
	if carried==m.car.held: return
	carried=m.car.held
	if is_instance_valid(part): part.free()
	if carried>=0:
		part=preload("res://models/service.gd").component(art,socket,carried)
		part.scale=Vector3.ONE*.72
		if m.car.linked:
			preload("res://models/service.gd").component(art,part,22).position=preload("res://parts.gd").adapter(carried)

func _process(delta:float) -> void:
	var t:=1.-exp(-delta*17)
	var seated:bool=member.car.cabin
	var goal:Vector3=Vector3(0,0,-.48) if seated else member.pos
	position=position.lerp(goal,t)
	rotation.y=lerp_angle(rotation.y,0. if seated else member.look.x,t)
	head.rotation.x=lerpf(head.rotation.x,member.look.y,t)
	velocity=member.velocity
	label.position.y=2.65 if seated else 1.98
	var text:String=member.nick+("  /  В кабине" if seated else ("  /  Монтаж" if member.busy else ("  /  Готов" if member.ready else "")))
	if label.text!=text: label.text=text
