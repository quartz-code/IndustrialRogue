extends Node

const Spec=preload("res://net/spec.gd")
const VERSION:=434 # Supply crews, magazines and discarded containers.
const ERRORS:=["Хост недоступен","Комната заполнена","Несовместимая версия игры","Порт занят","Соединение потеряно","Хост завершил сессию","Неверные данные сессии","Экипаж на вылазке. Дождитесь возвращения."]
signal joined
signal changed
signal ended(reason:String)
var sortie:=preload("res://net/sortie.gd").new()
var peer:ENetMultiplayerPeer
var members:Dictionary={}
var local_id:=0
var room:=""
var capacity:=0
var port:=24560
var nickname:=""
var initial:Dictionary
var version:=VERSION
var deadline:=0
var resolver:=IP.RESOLVER_INVALID_ID
var refused:Dictionary={}
var pending:Dictionary={}
var connected_at:Dictionary={}
var limits:Dictionary={}
var waiting_ready:Dictionary[int,int]={}
var sequence:=0
var stopping:=false
var closing_peers:Dictionary={}
var timeout_ms:=9000
var max_frame_ms:=0
var previous_poll:=0

func _ready() -> void:
	sortie.name="Sortie"
	add_child(sortie)
	multiplayer.server_relay=false
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(fail.bind(0))
	multiplayer.server_disconnected.connect(_lost)
	multiplayer.peer_connected.connect(_peer)
	multiplayer.peer_disconnected.connect(_left)

func start(nick:String,car:Dictionary,udp:int,address:="",title:="",slots:=4) -> void:
	if peer: return
	if not Spec.title(nick,16) or not Spec.valid(car) or udp<1 or udp>65535 or slots<2 or slots>4:
		fail(6)
		return
	port=udp
	nickname=nick
	initial=car
	peer=ENetMultiplayerPeer.new()
	if address=="":
		if not Spec.title(title): fail(6); return
		if peer.create_server(port,8)!=OK: fail(3); return
		room=title
		capacity=slots
		multiplayer.multiplayer_peer=peer
		local_id=1
		register(1,nickname,car)
		joined.emit()
	else:
		deadline=Time.get_ticks_msec()+timeout_ms
		if address.is_valid_ip_address(): dial(address)
		else:
			resolver=IP.resolve_hostname_queue_item(address,IP.TYPE_IPV4)
			if resolver==IP.RESOLVER_INVALID_ID: fail(0)

func dial(address:String) -> void:
	if peer.create_client(address,port)!=OK: fail(0); return
	multiplayer.multiplayer_peer=peer

func _connected() -> void:
	_peer(1)
	local_id=multiplayer.get_unique_id()
	hello.rpc_id(1,version,nickname,initial)

func _peer(id:int) -> void:
	connected_at[id]=Time.get_ticks_msec()
	if local_id==1:
		pending[id]=Time.get_ticks_msec()+timeout_ms
	var remote:=peer.get_peer(id)
	if remote: remote.set_timeout(12,maxi(2500,timeout_ms-6500),maxi(timeout_ms,8000))

func _process(_delta:float) -> void:
	var now:=Time.get_ticks_msec()
	if previous_poll:
		var gap:=now-previous_poll
		if gap>max_frame_ms and gap>=500: print("ENet frame gap ",gap," ms")
		max_frame_ms=maxi(gap,max_frame_ms)
	previous_poll=now
	if stopping: return
	if deadline and now>=deadline: fail(0); return
	if resolver!=IP.RESOLVER_INVALID_ID:
		var status:=IP.get_resolve_item_status(resolver)
		if status==IP.RESOLVER_STATUS_DONE:
			var address:=IP.get_resolve_item_address(resolver)
			IP.erase_resolve_item(resolver)
			resolver=IP.RESOLVER_INVALID_ID
			dial(address)
		elif status!=IP.RESOLVER_STATUS_WAITING: fail(0)
	for id in pending.keys():
		if now>pending[id]:
			pending.erase(id)
			if peer: peer.disconnect_peer(id)

func _lost() -> void:
	fail(0 if deadline else 4)
	# SceneMultiplayer clears the path cache immediately after this signal.
	# Let its one-shot tree_exited handlers run before clear() tries to disconnect them.
	if is_inside_tree(): get_parent().remove_child(self)

func fail(code:int) -> void:
	if stopping: return
	stopping=true
	ended.emit(ERRORS[code])

func close() -> void:
	stopping=true
	if peer and peer.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED:
		if local_id==1:
			for id in members:
				if id!=1:
					closing_peers[id]=true
					denied.rpc_id(id,5)
		elif members.has(local_id): goodbye.rpc_id(1)
		if peer.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED: peer.host.flush()

func _exit_tree() -> void:
	if resolver!=IP.RESOLVER_INVALID_ID: IP.erase_resolve_item(resolver)
	if peer and peer.get_connection_status()!=MultiplayerPeer.CONNECTION_DISCONNECTED: peer.close()

func connected(id:int) -> bool:
	if not multiplayer.get_peers().has(id): return false
	var remote:=peer.get_peer(id)
	return remote!=null and remote.get_state()==ENetPacketPeer.STATE_CONNECTED

func _left(id:int) -> void:
	closing_peers.erase(id)
	if stopping: return
	pending.erase(id)
	connected_at.erase(id)
	refused.erase(id)
	limits.erase(id)
	hull_orders.accounts.erase(id)
	waiting_ready.erase(id)
	if local_id!=1 or not members.erase(id): return
	for other in members:
		if other!=1 and connected(other): remove_member.rpc_id(other,id)
	changed.emit()

@rpc("any_peer","reliable")
func goodbye() -> void:
	if local_id!=1: return
	var id:=multiplayer.get_remote_sender_id()
	_left(id)
	peer.disconnect_peer(id)

@rpc("authority","reliable")
func remove_member(id:int) -> void:
	if members.erase(id): changed.emit()

@rpc("authority","reliable")
func denied(reason:int) -> void:
	if reason>=0 and reason<ERRORS.size(): fail(reason)

@rpc("any_peer","reliable")
func hello(protocol:int,nick:String,car:Dictionary) -> void:
	var id:=multiplayer.get_remote_sender_id()
	if local_id!=1 or refused.has(id) or not pending.has(id): return
	var reason:=-1
	if protocol!=VERSION: reason=2
	elif sortie.phase!=0 or stopping: reason=7
	elif members.size()>=capacity: reason=1
	elif not Spec.title(nick,16) or not Spec.valid(car) or car.cabin or car.held!=-1: reason=6
	if reason>=0:
		refused[id]=true
		denied.rpc_id(id,reason)
		pending[id]=Time.get_ticks_msec()+1500
		return
	pending.erase(id)
	register(id,nick,car)

func register(id:int,nick:String,car:Dictionary) -> void:
	var used:=members.values().map(func(m): return m.slot)
	var slot:=0
	while slot in used: slot+=1
	members[id]={slot=slot,nick=nick,car=car,ready=false,rev=0,pos=Vector3(2.44,0,4.35),look=Vector2(.568,-.113),velocity=Vector3.ZERO,busy=false}
	if id!=1: welcome.rpc_id(id,room,capacity,members)
	publish(id,id)

@rpc("authority","reliable")
func welcome(title:String,slots:int,roster:Dictionary) -> void:
	if not deadline or not Spec.title(title) or slots<2 or slots>4 or roster.size()>slots or not roster.has(1) or not roster.has(local_id): fail(6); return
	capacity=slots
	room=title
	for id in roster:
		if not id is int or id<=0 or not entry_ok(id,roster[id]): fail(6); return
		members[id]=roster[id]
	deadline=0
	joined.emit()

func entry_ok(id:int,m:Variant) -> bool:
	if not m is Dictionary or m.size()!=9 or not Spec.title(m.get("nick"),16) or not Spec.valid(m.get("car")): return false
	if not m.get("slot") is int or m.slot<0 or m.slot>=capacity or not m.get("ready") is bool or not m.get("rev") is int or m.rev<0: return false
	for key in members:
		if key!=id and members[key].slot==m.slot: return false
	if not m.get("pos") is Vector3 or not m.get("look") is Vector2 or not m.get("velocity") is Vector3 or not m.get("busy") is bool: return false
	return Spec.pose_ok(m.pos,m.look,m.velocity,m.slot) and (not m.ready or Spec.available(m.car))

func publish(id:int,skip:=0) -> void:
	for other in members:
		if other!=1 and other!=skip and connected(other): update_member.rpc_id(other,id,members[id])
	changed.emit()

@rpc("authority","reliable")
func update_member(id:int,m:Dictionary) -> void:
	if id<=0 or not entry_ok(id,m): fail(6); return
	if members.has(id) and (members[id].slot!=m.slot or members[id].rev>=m.rev): return
	members[id]=m
	changed.emit()

var sent:Dictionary={}
var hz:=18
var next_pose:=0
var last_pose:=[]
var heartbeat:=0
var rejected:=0
var pose_packets:=0

func allowed(id:int,key:String,maximum:int) -> bool:
	if not members.has(id): return false
	var now:=Time.get_ticks_msec()
	if not limits.has(id): limits[id]={}
	var bucket:Dictionary=limits[id]
	if not bucket.has(key) or now>=bucket[key].end:
		bucket[key]={end=now+1000,count=0}
	bucket[key].count+=1
	return bucket[key].count<=maximum

func submit(car:Dictionary,want:=false) -> void:
	if stopping or not members.has(local_id): return
	sequence+=1
	sent=car
	if local_id==1: accept(1,sequence,car,want)
	else: propose.rpc_id(1,sequence,car,want)

@rpc("any_peer","reliable")
func propose(seq:int,car:Dictionary,want:bool) -> void:
	if local_id==1: accept(multiplayer.get_remote_sender_id(),seq,car,want)

func accept(id:int,seq:int,car:Dictionary,want:bool) -> void:
	if not members.has(id) or stopping: return
	# A final workshop edit may cross the host's preparation request.
	if sortie.phase in [sortie.Phase.PREPARING,sortie.Phase.LOADING]:
		sortie.return_home(true)
	if sortie.phase!=sortie.Phase.WORKSHOP: return
	var m:Dictionary=members[id]
	var previous:int=waiting_ready.get(id,m.rev)
	if not allowed(id,"event",24) or seq!=previous+1 or not Spec.valid(car) or not hull_orders.permits(id,m.car,car,m.pos):
		rejected+=1
		if id!=1:
			denied.rpc_id(id,6)
			_left(id)
			refused[id]=true
			pending[id]=Time.get_ticks_msec()+500
		else: fail(6)
		return
	# The reliable click may overtake the end-of-service pose on channel 1.
	# Hold its acknowledgement until idle. A newer edit supersedes the click.
	var ready:bool=want and Spec.available(car) and m.car==car
	if ready and m.busy and not m.ready:
		waiting_ready[id]=seq
		return
	waiting_ready.erase(id)
	m.rev=seq
	m.ready=ready and not m.busy
	m.car=car
	publish(id)

func motion(pos:Vector3,look:Vector2,velocity:Vector3,busy:bool) -> void:
	var now:=Time.get_ticks_msec()
	if stopping or not members.has(local_id): return
	# Send the end of service promptly even when stationary.
	if now<next_pose and not last_pose.is_empty() and last_pose[3]==busy: return
	next_pose=now+roundi(1000./clampi(hz,10,20))
	var data:=[pos,look,velocity,busy]
	if data==last_pose and now<heartbeat: return
	last_pose=data
	heartbeat=now+800
	if local_id==1: relay(1,pos,look,velocity,busy)
	else:
		store_pose(local_id,pos,look,velocity,busy)
		move.rpc_id(1,pos,look,velocity,busy)
		pose_packets+=1

@rpc("any_peer","call_remote","unreliable_ordered",1)
func move(pos:Vector3,look:Vector2,velocity:Vector3,busy:bool) -> void:
	var id:=multiplayer.get_remote_sender_id()
	if local_id==1 and allowed(id,"motion",40): relay(id,pos,look,velocity,busy)

func relay(id:int,pos:Vector3,look:Vector2,velocity:Vector3,busy:bool) -> void:
	# Members stay listed while close() waits for the remaining goodbyes.
	if stopping or not store_pose(id,pos,look,velocity,busy): return
	if not busy and waiting_ready.has(id):
		members[id].rev=waiting_ready[id]
		waiting_ready.erase(id)
		members[id].ready=true
		publish(id)
	for target in members:
		if target!=id and target!=1 and connected(target):
			pose.rpc_id(target,id,pos,look,velocity,busy)
			pose_packets+=1

func store_pose(id:int,pos:Vector3,look:Vector2,velocity:Vector3,busy:bool) -> bool:
	if not members.has(id): return false
	var m:Dictionary=members[id]
	if not Spec.pose_ok(pos,look,velocity,m.slot): return false
	m.pos=pos
	m.look=look
	m.velocity=velocity
	m.busy=busy
	return true

@rpc("authority","call_remote","unreliable_ordered",1)
func pose(id:int,pos:Vector3,look:Vector2,velocity:Vector3,busy:bool) -> void:
	store_pose(id,pos,look,velocity,busy)

# Orders and acknowledgements use the same reliable channel as submit().
# A failed disk write releases the reservation before any change is published.
var hull_orders:=preload("res://net/hull_orders.gd").new()
var hull_profile
var order_serial:=0
var order:Dictionary={}
signal hull_result(saved:bool)

func bind_hulls(profile) -> void:
	if hull_profile: return
	hull_profile=profile
	var fleet:={}
	for car:Dictionary in profile.cars.values(): fleet[car.id]=car.model
	if local_id==1: hull_orders.register(1,members[1].car,profile.credits,profile.hulls,fleet)
	else: register_hulls.rpc_id(1,profile.credits,profile.hulls,fleet)

@rpc("any_peer","reliable")
func register_hulls(credits:int,owned:Array,fleet:Dictionary) -> void:
	var id:=multiplayer.get_remote_sender_id()
	if local_id==1 and members.has(id) and sortie.phase==sortie.Phase.WORKSHOP:
		hull_orders.register(id,members[id].car,credits,owned,fleet)

func request_hull(key:String,install:bool) -> void:
	if stopping or not order.is_empty() or sortie.phase!=sortie.Phase.WORKSHOP:
		hull_result.emit(false)
		return
	order_serial+=1
	order={key=key,install=install,car=hull_profile.active}
	if local_id==1: process_hull(1,order_serial,order.car,key,install,hull_profile.credits)
	else: propose_hull.rpc_id(1,order_serial,order.car,key,install,hull_profile.credits)

@rpc("any_peer","reliable")
func propose_hull(serial:int,car_id:int,key:String,install:bool,balance:int) -> void:
	if local_id==1: process_hull(multiplayer.get_remote_sender_id(),serial,car_id,key,install,balance)

func process_hull(id:int,serial:int,car_id:int,key:String,install:bool,balance:int) -> void:
	if stopping or not members.has(id): return
	var remaining:=-1
	if sortie.phase==sortie.Phase.WORKSHOP and not waiting_ready.has(id) and allowed(id,"hulls",8):
		remaining=hull_orders.reserve(id,members[id],serial,car_id,key,install,balance)
	if id==1: hull_reply(serial,remaining)
	else: hull_reply.rpc_id(id,serial,remaining)

@rpc("authority","reliable")
func hull_reply(serial:int,remaining:int) -> void:
	if order.is_empty() or serial!=order_serial: return
	var saved:=false
	if remaining>=0:
		var price:=0
		if order.key=="drone": price=Spec.Parts.drone_cost(hull_profile.drones)
		elif not order.install: price=Spec.Chassis.TYPES[order.key].hull_price
		if not stopping and sortie.phase==sortie.Phase.WORKSHOP and hull_profile.active==order.car and hull_profile.credits-price==remaining:
			saved=hull_profile.buy(Spec.Parts.DRONE_PRODUCT) if order.key=="drone" else hull_profile.transact_hull(order.key,order.install)
		if local_id==1: hull_orders.finish(1,serial,saved)
		else: confirm_hull.rpc_id(1,serial,saved)
	order={}
	hull_result.emit(saved)

@rpc("any_peer","reliable")
func confirm_hull(serial:int,saved:bool) -> void:
	if local_id==1: hull_orders.finish(multiplayer.get_remote_sender_id(),serial,saved)
