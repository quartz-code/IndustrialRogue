extends SceneTree
# Bake once, not on entering a match. R = metres to centre / 7, G = road paint,
# B = contact darkening around the solid scrap islands.
const Yard=preload("res://models/scrapyard.gd")
const SCALE:=8
const SIZE:=int(Yard.LIMIT*2*SCALE)

func pixel(x:int,y:int) -> Vector2:
	return (Vector2(x,y)+Vector2(.5,.5))/SCALE-Vector2.ONE*Yard.LIMIT

func bounds(area:Rect2) -> Rect2i:
	return Rect2i((area.position+Vector2.ONE*Yard.LIMIT)*SCALE,area.size*SCALE).intersection(Rect2i(0,0,SIZE,SIZE))

func _initialize() -> void:
	var mask:=Image.create(SIZE,SIZE,false,Image.FORMAT_RGB8)
	mask.fill(Color(1,0,0))
	for route:Array in Yard.ROUTES:
		var length:=0.
		for i in range(1,route.size()):
			var a:Vector2=route[i-1]
			var b:Vector2=route[i]
			var dir:=a.direction_to(b)
			var box:=bounds(Rect2(a,b-a).abs().grow(7.))
			for y in range(box.position.y,box.end.y):
				for x in range(box.position.x,box.end.x):
					var p:=pixel(x,y)
					var q:=Geometry2D.get_closest_point_to_segment(p,a,b)
					var d:=p.distance_to(q)
					if d>=7.: continue
					var prior:=mask.get_pixel(x,y)
					if d>=prior.r*7.: continue
					var t:=length+(q-a).dot(dir)
					var ink:=float(d<.105 and fmod(t,5.)<2.8)
					if d>3.18 and d<3.36: ink=.7
					if d>3.42 and d<3.9 and fmod(t,19.)<6. and fmod(t+d,1.35)<.55: ink=.85
					# Keep the middle of junctions open.
					if ink>0.:
						for branch:Array in Yard.ROUTES:
							if branch==route: continue
							if p.distance_squared_to(branch.front())<30. or p.distance_squared_to(branch.back())<30.:
								ink=0.
					mask.set_pixel(x,y,Color(d/7.,ink,0))
			length+=a.distance_to(b)
	for item:Vector4 in Yard.BLOCKS:
		var area:=Yard.footprint(item)
		var box:=bounds(area.grow(2.))
		for y in range(box.position.y,box.end.y):
			for x in range(box.position.x,box.end.x):
				var p:=pixel(x,y)
				var c:=mask.get_pixel(x,y)
				c.b=1.-smoothstep(0.,1.85,p.distance_to(p.clamp(area.position,area.end)))
				mask.set_pixel(x,y,c)
	quit(mask.save_png("res://assets/yard_roads.png"))
