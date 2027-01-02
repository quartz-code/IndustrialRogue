extends "res://ui/ink.gd"

# Тушь и плашки поверх технической бумаги. Центр рисунка — начало координат.
func paint(id:int,at:Vector2,tint:Color,scale := 1.0) -> void:
	canvas.draw_set_transform(at,0,Vector2.ONE*scale)
	polygon([-142,33,-92,8,-130,9,-65,-5,-118,-25,-33,-19,-78,-59,3,-27,
		57,-68,37,-28,139,-56,78,-16,144,-20,96,0,151,4,43,22,55,57,
		3,34,-66,66,-50,26],tint)
	for i in 5:
		line(-125+i*10,12+i*9,99-i*7,-31+i*10,Color(INK,.32),1.6)
	canvas.draw_set_transform(at, -.12,Vector2.ONE*scale)
	match id:
		0: coil()
		1: flywheel()
		2: magnet()
		3: plates()
		4: scope()
		5: shield()
		6: wrench()
		7: gears()
		8: manual()
		9: capacitor()
		10: plow()
		11: dish()
		18,19,20,21,22,23,24,25,26,27: weapon(id)
	canvas.draw_set_transform(Vector2.ZERO)

func stud(x:float,y:float) -> void:
	circle(x,y,5,MILK,2.4)
	line(x-2,y+2,x+2,y-2,INK,2)

func bolt() -> void:
	polygon([0,-45,25,-45,9,-10,28,-10,-14,44,-6,9,-24,9],GOLD,5)
	line(1,-29,-12,1,MILK,3)

func coil() -> void:
	polygon([-59,-29,-35,-49,48,-49,62,-33,62,35,38,51,-48,51,-59,39],STEEL,6)
	polygon([-57,-30,42,-30,42,49,-49,49,-57,37],GUN,4)
	polygon([-57,-30,-34,-48,50,-48,38,-30],MILK,3)
	for x in [-35,19]:
		box(x,-60,18,19,INK)
		box(x+3,-56,12,10,RUST)
		box(x-3,-47,22,5,INK)
	for i in 6:
		line(45,-25+i*11,60,-34+i*11,INK,4)
	circle(-6,10,29,INK,3,STEEL)
	polygon([-4,-20,10,-20,0,4,12,4,-17,41,-10,15,-23,15],GOLD,2)
	stud(-45,-20)
	stud(-45,34)

func fan(x:float,y:float,r:float) -> void:
	circle(x,y,r+3,INK,4)
	circle(x,y,r-2,IRON,3)
	circle(x,y,r*.78,GUN,3)
	for j in 9:
		var a := TAU*j/9
		var one := Vector2.from_angle(a)*r*.72
		var two := Vector2.from_angle(a+.42)*r*.69
		var three := Vector2.from_angle(a+.92)*r*.24
		polygon([x+one.x,y+one.y,x+two.x,y+two.y,x+three.x,y+three.y,x,y],MILK)
	circle(x,y,r*.244,GOLD,4)
	stud(x,y)

const IRON := Color("aab6b3")

func flywheel() -> void:
	polygon([-53,-27,34,-52,71,-30,73,30,27,51,-38,46],RUST,5)
	for i in 5:
		line(12,-36+i*17,55,-42+i*17,INK,5)
	fan(12,1,51)
	for i in 3:
		line(-76+i*4,-12+i*15,-42,-12+i*15,INK,5)

func magnet() -> void:
	canvas.draw_arc(Vector2(0,8),43,0,PI,32,INK,36,true)
	canvas.draw_arc(Vector2(0,8),43,0,PI,32,RUST,25,true)
	canvas.draw_arc(Vector2(0,8),49,.08,PI-.08,32,GOLD,4,true)
	for x in [-43,43]:
		box(x-18,-43,36,55,INK)
		box(x-12,-39,24,54,RUST)
		box(x-12,-19,4,33,GOLD)
		box(x-18,-46,36,30,INK)
		box(x-13,-42,26,22,MILK)
		box(x+4,-42,8,22,IRON)
		polygon([x-13,-52,x-7,-62,x-2,-52,x+10,-67,x+5,-52],INK)

func plates() -> void:
	for i in 3:
		var y := 10-i*26
		polygon([-61,y+14,-26,y-11,49,y-11,60,y,60,y+28,28,y+45,-47,y+45,-61,y+37],GUN,5)
		polygon([-61,y+14,-26,y-11,51,y-11,60,y,27,y+21,-52,y+21],[STEEL,IRON,GOLD][i],4)
		line(-22,y-6,43,y-6,MILK,3)
		for j in 3:
			line(-44+j*13,y+27,-38+j*13,y+37,RUST,6)
	for x in [-23,31]:
		stud(x,-38)

func scope() -> void:
	polygon([-74,-10,-38,-32,41,-47,71,-24,74,21,32,44,-54,29,-74,15],RUST,5)
	for x in [-41,-28,-15]:
		line(x,-30,x,30,INK,8)
	circle(31,-1,46,INK,5)
	circle(31,-1,39,IRON,2)
	circle(31,-1,32,Color("328481"),5)
	circle(31,-1,16,CYAN,4)
	circle(21,-13,8,MILK)
	for i in 4:
		var a := Vector2.from_angle(i*PI/2)
		line(31+a.x*21,-1+a.y*21,31+a.x*40,-1+a.y*40,INK,4)

func shield() -> void:
	polygon([0,-57,55,-35,50,17,28,44,0,59,-28,44,-50,17,-55,-35],STEEL,6)
	polygon([0,-44,43,-27,38,11,21,35,0,45,-21,35,-38,11,-43,-27],GOLD,4)
	polygon([0,-42,40,-26,36,12,19,33,0,43],RUST)
	polygon([-24,11,0,-18,24,11,13,16,0,0,-13,16],MILK,3)
	for x in [-32,32]:
		stud(x,-19)

func wrench() -> void:
	polygon([-53,43,-53,20,7,-24,9,-45,35,-56,26,-32,46,-22,64,-39,58,-14,37,-4,18,-7,-24,44],IRON,6)
	line(-37,31,11,-14,MILK,5)
	stud(-35,29)
	circle(38,25,26,VERM,4)
	box(34,8,9,34,MILK)
	box(21,21,35,9,MILK)

const VERM := Color("cc4026")

func gear(x:float,y:float,r:float,pigment:Color) -> void:
	var points := []
	for i in 36:
		var a := TAU*i/36
		var reach := r if i%4<2 else r*.75
		points.append(x+cos(a)*reach)
		points.append(y+sin(a)*reach)
	polygon(points,pigment,4)
	circle(x,y,.53*r,INK)
	circle(x,y,.34*r,IRON,3)
	stud(x,y)

func gears() -> void:
	gear(-27,13,46,GOLD)
	gear(36,-27,33,STEEL)
	canvas.draw_arc(Vector2(-4,2),59,3.8,4.7,12,INK,5,true)
	polygon([-11,-67,6,-57,-12,-50],INK)

func manual() -> void:
	polygon([-64,-37,-43,-47,55,-52,68,31,47,45,-49,53],GUN,5)
	polygon([-63,-33,32,-42,47,42,-48,50],MILK,3)
	polygon([-62,-43,32,-52,45,33,-47,40],Color("24616d"),4)
	for i in 5:
		line(-57,-30+12*i,29,-38+12*i,Color(MILK,.35))
	for i in 6:
		line(-47+i*12,-38,-37+i*12,32,Color(MILK,.35))
	circle(-15,-5,25,Color("24616d"),2,MILK)
	circle(-15,-5,16,GOLD,4)
	stud(-15,-5)
	polygon([13,19,55,-55,67,-47,27,23,10,34],GOLD,3)

func capacitor() -> void:
	for i in 4:
		var y := 31-i*21
		polygon([-56,y-6,-35,y-17,44,y-17,55,y-8,55,y+4,32,y+17,-44,y+17,-56,y+10],[STEEL,IRON,STEEL,GOLD][i],5)
		line(-49,y-3,35,y-3,MILK,4)
		line(35,y+7,49,y-3,INK,4)
	polygon([-37,-46,-22,-57,24,-57,34,-47,34,-34,-37,-34],INK,3)
	box(-24,-49,44,8,CYAN)
	circle(0,4,21,INK,3)
	polygon([0,-13,10,-13,3,1,11,1,-7,21,-4,6,-12,6],GOLD,2)

func plow() -> void:
	plates()
	polygon([-51,-28,-2,-46,56,-31,39,14,-3,44,-46,15],STEEL,5)
	polygon([-2,-42,50,-29,36,10,-2,40],GUN)
	line(-38,-19,36,-19,IRON,4)
	for x in [-23,0,23]:
		line(x,-10,x-7,9,GOLD,7)

func dish() -> void:
	polygon([-45,34,-22,19,33,19,51,43,50,53,-44,53],IRON,5)
	rod_line(-2,33,18,1)
	canvas.draw_arc(Vector2(-15,-45),65,-.04,2.3,25,INK,12,true)
	polygon([-58,1,51,-52,42,-20,14,9,-11,17,-40,10],IRON,4)
	line(-54,-3,49,-53,MILK,5)
	line(-10,1,-30,-43,INK,6)
	circle(-30,-43,9,GOLD,3)
	for i in 3:
		line(-30+i*14,33,-21+i*14,45,INK,7)

func rod_line(x:float,y:float,x2:float,y2:float) -> void:
	line(x,y,x2,y2,INK,18)
	line(x,y,x2,y2,STEEL,11)

func weapon(code:int) -> void:
	if code==27: code=18
	if code==22:
		polygon([-42,-27,-29,-38,37,-38,46,-28,46,26,34,36,-42,36],MILK,6)
		box(-39,-17,82,44,GUN)
		circle(-12,3,23,INK,4,STEEL)
		circle(-12,3,14,CYAN)
		circle(-17,-2,5,MILK)
		for y in [-9,1,11]: box(17,y,14,5,GOLD)
		return
	polygon([-37,22,32,22,47,37,47,46,-48,46,-48,36],STEEL,6)
	if code in [25,26]:
		var heavy:=code==25
		var tip:=Vector2(43,-60) if heavy else Vector2(76,-49)
		line(0,6,tip.x,tip.y,INK,33 if heavy else 21)
		line(0,6,tip.x,tip.y,STEEL,22 if heavy else 11)
		line(tip.x-10,tip.y+6,tip.x+9,tip.y+6,GOLD,7)
		polygon([-54,19,-48,-20,-24,-33,1,-29,36,19],GUN,5)
		circle(-10,1,16,STEEL,4)
		circle(-10,1,6,INK)
		if heavy:
			polygon([-62,18,-65,-18,-46,-22,-33,18],IRON,4)
			for i in 3: line(-58+i*6,-11,-54+i*6,5,GOLD,3)
		else:
			box(-66,-24,42,26,RUST)
			for i in 3: box(-62+i*13,-20,8,17,GOLD)
		return
	if code in [23,24]:
		box(-31,-49,36,23,INK)
		box(-14,-44,14,11,CYAN)
		line(12,-5,114,-5,INK,12)
		line(20,-7,109,-7,STEEL,4)
		if code==23:
			line(15,9,92,9,INK,15)
			line(19,7,90,7,IRON,6)
		else:
			box(-83,-36,53,20,INK)
			box(-79,-32,45,5,STEEL)
		polygon([-65,-10,-42,-29,26,-29,49,-7,35,22,-56,22],GUN,5)
		polygon([-57,-12,-39,-25,23,-25,32,-13],STEEL)
		for x in [-35,-24]: line(x,-5,x+6,11,GOLD,6)
		if code==24:
			for x in [8,30]: circle(x,3,11,STEEL,4)
		return
	if code==21:
		for x in [-47,1]:
			for y in [-48,-8]:
				box(x,y,46,39,INK)
				circle(x+23,y+19,15,RUST,3,MILK)
				circle(x+23,y+19,9,GUN)
		return
	var end:int=[75,107,56][code-18]
	var r:=16 if code==20 else 9
	box(20,-10-r,end-20,2*r,INK)
	line(22,-12,end-4,-12,STEEL,r*.8)
	if code==19:
		box(76,-26,38,33,GUN)
		for x in [80,90,100]: line(x,-19,x+4,0,MILK,4)
	elif code==18:
		for x in range(35,68,8): box(x,-19,4,18,MILK)
	polygon([-56,-22,-43,-34,24,-34,37,-19,32,17,-47,17,-56,8],GUN,5)
	box(-39,-30,59,11,MILK)
	circle(-7,10,19,STEEL,4)
	circle(-7,10,10,GOLD,3)
	if code==20:
		circle(-40,11,26,INK)
		circle(-40,11,19,CYAN)
		circle(-40,11,11,GUN)
	elif code==18:
		box(-25,-47,41,12,INK)
		box(8,-45,6,9,CYAN)
