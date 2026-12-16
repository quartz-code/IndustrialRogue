extends RefCounted

# Координаты в логическом окне 1280×720. Годится и для чертежей на кнопках.
const INK := Color("151923")
const GUN := Color("252932")
const STEEL := Color("667782")
const PAPER := Color("f4e7c5")
const MILK := Color("fff7de")
const GOLD := Color("f4a62a")
const RUST := Color("d86428")
const CYAN := Color("4cd7d0")
const RED := Color("e84c42")
const PALE := Color("b8c5c6")
const CENTER := HORIZONTAL_ALIGNMENT_CENTER
const LEFT := HORIZONTAL_ALIGNMENT_LEFT
const RIGHT := HORIZONTAL_ALIGNMENT_RIGHT

static var heavy: FontVariation
static var slant: FontVariation

var canvas: CanvasItem

func _init(item: CanvasItem) -> void:
	canvas = item
	if not heavy:
		heavy = FontVariation.new()
		heavy.base_font = ThemeDB.fallback_font
		heavy.variation_embolden = .75
		heavy.spacing_glyph = 1
		slant = heavy.duplicate()
		slant.variation_transform = Transform2D(Vector2.RIGHT, Vector2(-.18,1), Vector2.ZERO)

func text(x:float,y:float,s:String,px:int,color:Color,width := 0.0,align := LEFT,font:Font = null) -> void:
	if not font:
		font = ThemeDB.fallback_font
	if width>0:
		while px>11 and font.get_string_size(s,LEFT,-1,px).x>width:
			px -= 1
	canvas.draw_string(font, Vector2(x,y), s, align, width if width>0 else -1,px,color)

func block(x:float,y:float,width:float,s:String,px:int,color:Color) -> void:
	canvas.draw_multiline_string(ThemeDB.fallback_font, Vector2(x,y), s, CENTER,width,px,2,color)

func polygon(points:Array,fill:Color,outline := 0.0,stroke := INK) -> void:
	var vertices := PackedVector2Array()
	for i in range(0,points.size(),2):
		vertices.append(Vector2(points[i],points[i+1]))
	canvas.draw_colored_polygon(vertices,fill)
	if outline>0:
		vertices.append(vertices[0])
		canvas.draw_polyline(vertices,stroke,outline,true)

func line(x:float,y:float,x2:float,y2:float,c:Color,w := 1.0) -> void:
	canvas.draw_line(Vector2(x,y),Vector2(x2,y2),c,w,true)

func box(x:float,y:float,w:float,h:float,col:Color) -> void:
	canvas.draw_rect(Rect2(x,y,w,h),col)

func circle(x:float,y:float,r:float,col:Color,edge := 0.0,stroke := INK) -> void:
	canvas.draw_circle(Vector2(x,y),r,col,true,-1,true)
	if edge>0:
		canvas.draw_circle(Vector2(x,y),r,stroke,false,edge,true)

static var screen_tone: ImageTexture

# One shared print screen for all cards, including hover redraws.
func dots(x:float,y:float,col:Color) -> void:
	if not screen_tone:
		var image := Image.create(338,72,false,Image.FORMAT_RGBA8)
		for j in 8:
			var radius := maxf(.45,2.61*(1.0-j/8.0))
			for i in 37:
				for v in range(-3,4):
					for u in range(-3,4):
						var coverage := clampf(radius+.5-Vector2(u,v).length(),0,1)
						image.set_pixel(3+i*9+j%2*4+u,3+j*9+v,Color(1,1,1,coverage))
		screen_tone = ImageTexture.create_from_image(image)
	canvas.draw_texture(screen_tone,Vector2(x-3,y-3),col)

func stripes(x:float,y:float,n:int,height:float,col:Color) -> void:
	for i in n:
		var u := x+i*14
		polygon([u,y+height,u+height*.7,y,u+height*.7+7,y,u+7,y+height],col)

func key(x:float,y:float,charcode:String,col := GOLD) -> void:
	polygon([x,y,x+33,y,x+30,y+29,x-3,y+29],col)
	text(x-2,y+21,charcode,19,INK,33,CENTER,slant)

func zenit(x:float,y:float,size:float,col:Color) -> void:
	canvas.draw_set_transform(Vector2(x,y),0,Vector2.ONE*size/32)
	polygon([0,31,16,2,33,31,24,31,16,16,8,31],col)
	polygon([12,31,16,23,20,31],col)
	line(1,8,31,8,col,3)
	canvas.draw_set_transform(Vector2.ZERO)
