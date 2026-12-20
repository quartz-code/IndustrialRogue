extends "res://models/bots.gd"

const MODEL:=preload("res://models/thistle.glb")
const SIZE:=.88
const MUZZLE_Y:=3.06*SIZE
const INTERVAL:=5
const MAX_RANK:=6
const REACH:=23.
const WIDTH:=1.55
const FAN:=.25
var rank:int
var crew:int
var hull:int
var cannon:Dictionary
var ram:Dictionary
var shooting:=false
var title:Label3D
var lanes:Array[MeshInstance3D]=[]
var plating:Array[MeshInstance3D]=[]
var tractor:Node3D
var last_text:=""
signal fired(pos:Vector3)

func deploy(art:Art,level:int,players:int) -> void:
	rank=clampi(level,1,MAX_RANK)
	crew=clampi(players,1,4)
	var allies:=crew-1
	var upgrades:=rank-1
	heavy=true
	footprint=2.85*SIZE
	clearance=2.55*SIZE
	hull=roundi((180+65*upgrades)*(1.+.65*allies))
	hp=hull
	var rest:=2.1-.12*upgrades-.1*allies
	cannon={range=REACH,wind=1.25-.06*allies,duration=.22,speed=0.,rest=rest,retreat=0.,damage=14+2*upgrades+2*allies}
	ram={range=10.,wind=1.,duration=.64,speed=17.+upgrades+allies,rest=rest,retreat=4.,damage=20+2*upgrades+allies}
	tractor=MODEL.instantiate()
	add_child(tractor)
	tractor.rotation.y=PI/2
	tractor.scale=Vector3.ONE*SIZE
	for part:MeshInstance3D in tractor.find_children("*","MeshInstance3D"):
		plating.append(part)
	title=art.sign3(self,Vector3.UP*(3.56*SIZE+.54),"",Art.GOLD,.005)
	title.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	title.outline_size=10
	title.visibility_range_end=48
	for angle:float in ([0.,-FAN,FAN] if rank>=3 or (rank>=2 and crew==4) else [0.]):
		var lane:=art.box(self,Vector3.ZERO,Vector3.ONE,Color.WHITE)
		lane.rotation.y=angle
		lane.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lane.visible=false
		lanes.append(lane)
	_animate(0.,0.)

# Local volumes follow the hull, cab and gun shield when the tractor turns.
const VOLUMES:=[
	AABB(Vector3(-1.61,0,-3.73),Vector3(3.22,2.05,7.7)),
	AABB(Vector3(-1.21,2.05,-.15),Vector3(2.42,1.49,2.67)),
	AABB(Vector3(-.72,2.05,-2.91),Vector3(1.44,.81,1.29))]

func intersection(a:Vector3,b:Vector3) -> Vector3:
	var start:=to_local(a)/SIZE
	var end:=to_local(b)/SIZE
	var closest:=Vector3.INF
	for volume:AABB in VOLUMES:
		var point:Variant=volume.intersects_segment(start,end)
		if point!=null and start.distance_squared_to(point)<start.distance_squared_to(closest):
			closest=point
	return closest if closest==Vector3.INF else to_global(closest*SIZE)

func contact_radius(origin:Vector3) -> float:
	var axis:=basis.z.dot((origin-position).normalized())
	return SIZE*sqrt(1.6*1.6+(3.9*3.9-1.6*1.6)*axis*axis)

func tuning() -> Dictionary:
	return cannon if shooting else ram

func impact() -> void:
	flash=.14
	for mesh in plating: mesh.material_overlay=_glow(Color("fff3bb70"))

func _chase(dt:float,aim:Vector3,v:Vector3,pressure:float,d:float) -> Vector3:
	return super._chase(dt,aim,v,pressure,d)*(1.+.07*(crew-1)+.055*(rank-1))

func _wind(direction:Vector3,car:Node3D) -> void:
	super._wind(direction,car)
	_update_lanes()

# One locked salvo. Only the host resolves hits, with a second cover check.
func advance(dt:float,target:Vector3,velocity:Vector3,pressure:float,car:Node3D=null,bodies:Array=[]) -> bool:
	if phase==Phase.CHASE:
		shooting=(rank<2 and crew<3) or position.distance_to(target)>ram.range
	var primed:=phase==Phase.WINDUP
	var contact:=super.advance(dt,target,velocity,pressure,car,bodies)
	if not shooting: return contact
	if not primed or phase!=Phase.STRIKE or not car: return false
	fired.emit(position)
	var offset:=target-position
	offset.y=0.
	for lane in lanes:
		var forward:=basis*lane.basis.z.normalized()
		var along:=offset.dot(forward)
		if along>0. and along<=REACH and (offset-forward*along).length()<=WIDTH:
			if _clear_lane(offset.normalized(),offset.length()):
				hit_point=position+Vector3.UP*MUZZLE_Y
				return true
	return false

func _update_lanes() -> void:
	for lane in lanes:
		var extent:=REACH
		var forward:=lane.basis.z.normalized()
		if yard:
			for i in range(1,ceili(REACH/.6)):
				var p:=position+basis*forward*(i*.6)
				if not Yard.clear(Vector2(p.x,p.z),.92):
					extent=i*.6
					break
		lane.position=forward*(extent*.5)+Vector3.UP*.34
		lane.scale=Vector3(WIDTH*2.,.04,extent)

func _animate(dt:float,_distance_to_car:float) -> void:
	if flash>0:
		flash=maxf(0.,flash-dt)
		if flash==0:
			for mesh in plating: mesh.material_overlay=null
	var armed:=phase==Phase.WINDUP
	var firing:=phase==Phase.STRIKE and shooting
	var text:="ЧЕРТОПОЛОХ %d  •  %d%%" % [rank,ceili(100.*hp/hull)]
	if armed: text+="  /  ВМ-23К" if shooting else "  /  ТАРАН"
	if text!=last_text:
		title.text=text
		title.modulate=ALERT if armed else Art.GOLD
		last_text=text
	if armed and not shooting and not warning: _warning()
	if warning:
		warning.visible=armed and not shooting
		warning.position.z=4.15*SIZE
		warning.material_override=_glow(ALERT)
	if armed and shooting and not lanes[0].visible: _update_lanes()
	for lane in lanes:
		lane.visible=(armed and shooting) or firing
		if not lane.visible: continue
		lane.scale.x=.075 if firing else WIDTH*2.
		lane.position.y=MUZZLE_Y if firing else .34
		lane.material_override=_glow(Color("ffdd83") if firing else Color("ff521962"))
