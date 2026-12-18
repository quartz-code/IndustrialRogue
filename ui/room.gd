extends Control
const Ink=preload("res://ui/ink.gd")
const Spec=preload("res://net/spec.gd")
var workshop

var refresh_at:=0

func _process(_delta:float) -> void:
	if is_visible_in_tree() and Time.get_ticks_msec()>=refresh_at:
		refresh_at=Time.get_ticks_msec()+500
		queue_redraw()

func _draw() -> void:
	var g:=Ink.new(self)
	var s=workshop.session
	g.polygon([0,0,1080,0,1080,600,1044,636,0,636],g.INK,3,g.STEEL)
	g.polygon([0,0,289,0,258,76,0,76],g.GOLD)
	g.zenit(25,19,40,g.INK)
	g.text(88,52,"ЭКИПАЖ",31,g.INK,165,g.LEFT,g.slant)
	g.text(317,53,s.room,30,g.PAPER,555,g.LEFT,g.heavy)
	g.text(875,52,"%d / %d"%[s.members.size(),s.capacity],27,g.CYAN,156,g.RIGHT,g.heavy)
	if s.local_id==1:
		var link:Dictionary=workshop.endpoints[workshop.address_index]
		g.text(44,110,"UDP   /   "+workshop.endpoint(),21,g.CYAN,510,g.LEFT,g.heavy)
		g.text(44,136,link.label,16,g.PALE,510)
	else:
		g.text(44,123,"UDP %d    /    Соединение установлено"%s.port,19,g.MILK,707)
	for i in 4:
		var y:=161+i*68
		g.box(42,y,994,59,g.GUN)
		g.box(42,y,8,59,Spec.COLORS[i])
		g.text(65,y+37,"%02d"%(i+1),20,Spec.COLORS[i])
		var vacant:=true
		for id in s.members:
			var m:Dictionary=s.members[id]
			if m.slot!=i: continue
			vacant=false
			g.text(125,y+37,m.nick,20,g.MILK,226,g.LEFT,g.heavy)
			g.text(360,y+37,("ХОСТ " if id==1 else "")+(" / ВЫ" if id==s.local_id else ""),15,g.GOLD,105)
			g.text(475,y+37,m.car.title,19,g.PAPER,276)
			if not s.stopping and id!=s.local_id and (s.local_id==1 or id==1) and id in s.multiplayer.get_peers():
				var peer=s.peer.get_peer(id)
				if peer:
					var rtt:=int(peer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))
					var measured:bool=Time.get_ticks_msec()-s.connected_at.get(id,0)>=1000
					g.text(755,y+37,"%d мс"%rtt if measured else "…",15,g.PALE,77)
			var status:="Готов" if m.ready else ("Ожидание" if Spec.available(m.car) else "Обслуживание")
			g.text(835,y+37,status,19,g.CYAN if m.ready else g.PALE,178,g.RIGHT,g.heavy)
		if vacant: g.text(125,y+37,"Свободно" if i<s.capacity else "Закрыто",18,g.STEEL)
	g.text(48,476,"Экипаж готов" if workshop.all_ready() else "Совместная мастерская",25,g.CYAN,970,g.LEFT,g.heavy)
	g.text(48,504,"Задержка ENet до собеседника указана в мс. Боевые вылазки доступны в одиночной игре.",16,g.PALE)
