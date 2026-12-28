extends Node
const Game=preload("res://main.gd")
const Session=preload("res://net/session.gd")
const Form=preload("res://ui/start.gd")
const RECENT:="user://network.cfg"
var hud:=Game.Hud.new()
var prefs:=Game.Preferences.new()
var net:Session
var game:Game
var profile
var page:="home"
var nickname:="Механик"
var address:="127.0.0.1"
var room:="Смена Зенита"
var port:=24560
var capacity:=4
var inputs:Dictionary={}
var message:=""
var exiting:=false
var protocol:=Session.VERSION
var timeout_ms:=9000

func _ready() -> void:
	get_window().title="IndustrialRogue"
	get_tree().auto_accept_quit=false
	add_child(hud)
	hud.workshop.hide()
	hud.status.hide()
	hud.hint.hide()
	prefs.restore()
	var cfg:=ConfigFile.new()
	if cfg.load(RECENT)==OK:
		nickname=str(cfg.get_value("net","nick",nickname)).left(16)
		address=str(cfg.get_value("net","address",address)).left(128)
	show_page("home")

func show_page(next:String,note:="") -> void:
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	page=next
	message=note
	inputs.clear()
	hud.show()
	if next=="settings":
		hud.pause(prefs.values,change_setting,show_page.bind("home"))
		hud.panel.get_child(0).text="НАСТРОЙКИ"
		hud.panel.get_child(-1).text="Назад"
		return
	hud.menu("")
	var form:=Form.new()
	hud.place(form,-640,-360,1280,720)
	form.setup(self)

func change_setting(key:String,value:Variant) -> void:
	prefs.update(key,value)
	prefs.save()
	if key=="fullscreen":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if value else DisplayServer.WINDOW_MODE_WINDOWED)

func connect_form() -> void:
	nickname=inputs.nick.text.strip_edges()
	var udp:String=inputs.port.text
	port=int(udp) if udp.is_valid_int() else 0
	if page=="create":
		room=inputs.room.text.strip_edges()
		capacity=inputs.slots.selected+2
	else:
		address=inputs.address.text.strip_edges()
		if address.count(":")==1 and address.get_slice(":",1).is_valid_int():
			port=int(address.get_slice(":",1))
			address=address.get_slice(":",0)
	if not Session.Spec.title(nickname,16) or (page=="create" and not Session.Spec.title(room)):
		show_page(page,"Введите имя и название комнаты")
		return
	if port<1 or port>65535 or (page=="join" and address.is_empty()):
		show_page(page,"Проверьте адрес и порт 1–65535")
		return
	begin(page=="create")

func begin(server:bool) -> void:
	if net or game: return
	var cfg:=ConfigFile.new()
	cfg.set_value("net","nick",nickname)
	cfg.set_value("net","address",address)
	cfg.save(RECENT)
	profile=Game.Profile.new()
	if not profile.restore():
		show_page("network","Ошибка профиля. Запись отключена.")
		return
	show_page("waiting","Подключение…")
	net=Session.new()
	net.name="Session"
	add_child(net)
	net.version=protocol
	net.timeout_ms=timeout_ms
	net.joined.connect(start_game)
	net.ended.connect(leave.call_deferred)
	net.start(nickname,Session.Spec.snapshot(profile),port,"" if server else address,room,capacity)

func start_trial() -> void:
	if game or net or page!="home": return
	if get_tree().change_scene_to_file("res://director/arena.tscn")!=OK:
		show_page("home","Не удалось загрузить полигон")

func start_game() -> void:
	if game: return
	hud.hide()
	page="play"
	game=Game.new()
	if net:
		game.session=net
		game.profile=profile
	game.leave_session.connect(leave.call_deferred)
	add_child(game)
	if net:
		net.sortie.setup(net,game)
		game.hud.note("Соединение установлено")
		game.cooperative.toggle()

func leave(note:="") -> void:
	if exiting: return
	exiting=true
	if net: print("SESSION exit ",note," max_gap_ms=",net.max_frame_ms)
	if net:
		net.close()
		# Wait for clients to acknowledge the shutdown via goodbye, bounded even on loss.
		var until:=Time.get_ticks_msec()+2500
		while not net.closing_peers.is_empty() and Time.get_ticks_msec()<until:
			await get_tree().process_frame
	if game:
		if game.assembly.busy(): game.assembly.cancel(game)
		game.return_hand()
		game.queue_free()
		game=null
	if net:
		# Let Godot evict the RPC path on tree_exited before clearing its cache.
		if net.is_inside_tree(): remove_child(net)
		multiplayer.multiplayer_peer=OfflineMultiplayerPeer.new()
		net.queue_free()
		net=null
	profile=null
	await get_tree().process_frame
	get_viewport().scaling_3d_scale=1.
	prefs.restore()
	show_page("home",note)
	exiting=false

func _unhandled_input(event:InputEvent) -> void:
	if game or not event is InputEventKey or not event.pressed or event.echo or event.keycode!=KEY_ESCAPE: return
	if net: leave()
	elif page in ["create","join"]: show_page("network")
	else: show_page("home")

func _notification(what:int) -> void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST and not game: get_tree().quit()
