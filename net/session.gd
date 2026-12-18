extends Node

const Spec=preload("res://net/spec.gd")
const VERSION:=400
const ERRORS:=["Хост недоступен","Комната заполнена","Несовместимая версия игры","Порт занят","Соединение потеряно","Хост завершил сессию","Неверные данные сессии"]
signal joined
signal changed
signal ended(reason:String)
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
var pending:Dictionary={}
var limits:Dictionary={}
var sequence:=0
var stopping:=false
var timeout_ms:=9000

func _ready() -> void:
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
		if peer.create_client(address,port)!=OK: fail(0); return
		multiplayer.multiplayer_peer=peer

func _connected() -> void:
	local_id=multiplayer.get_unique_id()
	hello.rpc_id(1,version,nickname,initial)

func _peer(id:int) -> void:
	if local_id==1:
		pending[id]=Time.get_ticks_msec()+timeout_ms
	var remote:=peer.get_peer(id)
	if remote: remote.set_timeout(8,2500,8000)

func _process(_delta:float) -> void:
	var now:=Time.get_ticks_msec()
	if deadline and now>=deadline: fail(0)
	for id in pending.keys():
		if now>pending[id]:
			pending.erase(id)
			if peer: peer.disconnect_peer(id)

func _lost() -> void:
	fail(0 if deadline else 4)

func fail(code:int) -> void:
	if stopping: return
	stopping=true
	ended.emit(ERRORS[code])

func close() -> void:
	stopping=true
	if peer:
		if local_id==1:
			for id in members:
				if id!=1: denied.rpc_id(id,5)
		elif members.has(local_id): goodbye.rpc_id(1)
		if peer.host: peer.host.flush()

func _exit_tree() -> void:
	if peer:
		peer.close()
		multiplayer.multiplayer_peer=OfflineMultiplayerPeer.new()

func _left(id:int) -> void:
	pending.erase(id)
	limits.erase(id)
	if local_id!=1 or not members.erase(id): return
	for other in members:
		if other!=1: remove_member.rpc_id(other,id)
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
	if local_id!=1 or not pending.has(id): return
	var reason:=-1
	if protocol!=VERSION: reason=2
	elif members.size()>=capacity: reason=1
	elif not Spec.title(nick,16) or not Spec.valid(car) or car.cabin or car.held!=-1: reason=6
	if reason>=0:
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
		if other!=1 and other!=skip: update_member.rpc_id(other,id,members[id])
	changed.emit()

@rpc("authority","reliable")
func update_member(id:int,m:Dictionary) -> void:
	if id<=0 or not entry_ok(id,m): fail(6); return
	if members.has(id) and (members[id].slot!=m.slot or members[id].rev>=m.rev): return
	members[id]=m
	changed.emit()
