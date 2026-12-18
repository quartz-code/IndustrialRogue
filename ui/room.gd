extends Control
const Ink=preload("res://ui/ink.gd")
const Spec=preload("res://net/spec.gd")
var workshop

func _draw() -> void:
	var g:=Ink.new(self)
	var s=workshop.session
	g.polygon([0,0,1080,0,1080,600,1044,636,0,636],g.INK,3,g.STEEL)
	g.polygon([0,0,289,0,258,76,0,76],g.GOLD)
	g.zenit(25,19,40,g.INK)
	g.text(88,52,"ЭКИПАЖ",31,g.INK,165,g.LEFT,g.slant)
	g.text(317,53,s.room,30,g.PAPER,555,g.LEFT,g.heavy)
	g.text(875,52,"%d / %d"%[s.members.size(),s.capacity],27,g.CYAN,156,g.RIGHT,g.heavy)
	var ip:String=", ".join(workshop.addresses()) if s.local_id==1 else "Соединение установлено"
	g.text(44,123,"UDP %d    /    %s"%[s.port,ip],19,g.MILK,707)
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
			if id!=s.local_id and (s.local_id==1 or id==1):
				var peer=s.peer.get_peer(id)
				if peer: g.text(762,y+37,"%d мс"%peer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME),15,g.PALE,69)
			var status:="Готов" if m.ready else ("Ожидание" if Spec.available(m.car) else "Обслуживание")
			g.text(835,y+37,status,19,g.CYAN if m.ready else g.PALE,178,g.RIGHT,g.heavy)
		if vacant: g.text(125,y+37,"Свободно" if i<s.capacity else "Закрыто",18,g.STEEL)
	g.text(48,476,"Экипаж готов к выезду" if workshop.all_ready() else "Совместная мастерская",25,g.CYAN,970,g.LEFT,g.heavy)
	g.text(48,504,"Обслуживайте свою машину. Совместные вылазки появятся в версии 0.4.1.",16,g.PALE)
