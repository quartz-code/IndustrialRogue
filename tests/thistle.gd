extends "res://tests/arsenal.gd"
const Replicas=preload("res://net/replicas.gd")
const Boss=Run.Thistle
const DT:=1./60.
var car:=CharacterBody3D.new()

func shot(b:Boss,evade:float) -> int:
	b.position=Vector3.ZERO
	b.phase=0
	b.stun=0.
	b.locked_id=0
	car.position=Vector3(0,0,16)
	var hits:=0
	for i in 100:
		if i==5: car.position.x=evade
		if b.advance(DT,car.position,Vector3.ZERO,0.,car): hits+=1
	return hits

func exercise() -> void:
	var field:=Run.new()
	root.add_child(field)
	root.add_child(car)
	field.setup(Profile.new())
	field.seconds=119.9
	field.waves(DT,car)
	check(field.bots.is_empty(),"rest before fifth wave")
	field.waves(.1,car)
	var boss:Boss=field.bots.front()
	check(boss.hull==180 and field.bots.size()==7,"boss joins regular pack")
	field.waves(.3,car)
	check(field.bots.size()==7,"one arrival")
	check(shot(boss,0.)==1 and shot(boss,4.)==0,"locked aim, dodge and single hit")
	boss.rotation.y=0.
	check(field.guns.contacts([boss],Vector3(-4,.8,2),Vector3(4,.8,2)).size()==1,"front corner")
	check(field.guns.contacts([boss],Vector3(-4,3.3,2),Vector3(4,3.3,2)).is_empty(),"above hull")
	boss.yard=true
	boss.position=Run.Yard.on_ground(Vector3(-13,0,11))
	boss.phase=0
	boss.rotation.y=PI
	boss.locked_id=0
	var target:=Run.Yard.on_ground(Vector3(-13,0,-12))
	var gap:=INF
	var free_path:=true
	for i in 1100:
		boss.advance(DT,target,Vector3.ZERO,.6)
		gap=minf(gap,boss.position.distance_to(target))
		if not Run.Yard.clear(Vector2(boss.position.x,boss.position.z),boss.clearance): free_path=false
	check(free_path and gap<4.2,"large boss clears central block and reaches target")
	var damage:int=boss.cannon.damage
	field.strike(boss,Vector3.ZERO,9999)
	check(field.kills==1 and field.drops.front().get_meta("count")==5,"boss reward")
	for i in 40: field.spawn(car)
	field.seconds=269.99
	field.waves(.02,car,1.,1.,4)
	var duo:Boss=field.bots.back()
	check(duo.hull>255 and duo.cannon.damage>damage and duo.lanes.size()==3,"crew and rank")
	check(field.bots.size()==40 and field.kills==1,"full pack replacement")
	duo.position=Vector3.ZERO
	car.position=Vector3(0,0,8)
	duo.advance(DT,car.position,Vector3.ZERO,0.,car)
	check(not duo.shooting and duo.phase==1,"close ram")
	duo.push_away(car.position)
	check(duo.stun>0 and duo.phase==3,"interrupt")
	check(shot(duo,4.)==1,"fan covers side lane")
	var client:=Run.new()
	root.add_child(client)
	client.setup(Profile.new())
	var stream:=Replicas.new(client)
	stream.change(0,[42,9,0])
	duo.phase=1
	duo.remaining=.7
	duo.hp=410
	stream.update([42,Replicas.point(Vector3.ZERO),Replicas.pack_bot(duo)],[])
	var replica:Boss=stream.bots[42]
	check(replica.shooting and replica.rank==2 and replica.crew==4 and absi(replica.hp-410)<4 and replica.phase==1,"replica health and warning")
	stream.change(0,[-42,0,0])
	check(stream.bots.is_empty(),"replica removal")
	field.strike(duo,Vector3.ZERO,9999)
	field.seconds=419.99
	field.waves(.02,car)
	field.waves(10.,car)
	check(field.bots.filter(func(b): return b is Boss).size()==2,"staggered pair")
	field.free()
	client.free()
	car.free()
	print("THISTLE checks=",checks," failed=",failures)
	quit(int(failures>0))
