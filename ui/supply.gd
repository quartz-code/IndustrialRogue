extends "res://ui/service_menu.gd"

const Product=preload("res://ui/sheet.gd")
var page:int
var receipt:String
var detailed:=false
var detail_button:Button
var back_button:Button
var cards:Array[Product]=[]

func open(host,message:String) -> void:
	game=host
	p=game.profile
	page=game.page
	receipt=message
	reset_controls()
	quiet("G   Гараж",302,24,144,game.open_fleet)
	back_button=quiet("Esc   В цех",44,635,140,go_back)
	detail_button=button("F   Подробнее",1035,635,201,toggle_details)
	var groups:={}
	for i in Parts.SHOP.size():
		var group:=Parts.department(i)
		if not groups.has(group): groups[group]=[]
		groups[group].append(i)
	var current:=Parts.department(page)
	var row_y:=184
	for group:int in groups:
		var label:="  %02d    %s"%[group+1,Parts.STATIONS[group]] if group<Parts.STATIONS.size() else "  Для всех машин"
		var row:=quiet(label,42,row_y,229,game.change_page.bind(groups[group][0]),group==current,53,19)
		row.alignment=HORIZONTAL_ALIGNMENT_LEFT
		row_y+=65
	var pages:Array=groups[current]
	if pages.size()>1:
		for i in pages.size():
			var section:int=pages[i]
			tab(Parts.SECTIONS[section],300+i*244,107,244,game.change_page.bind(section),section==page,46,17)
	var products:Array=Parts.SHOP[page]
	var shelf:=Showroom.shelf(self,game.art,products)
	var x:=int(768-products.size()*158+10)
	for i in products.size():
		var id:int=products[i]
		var card:=Product.new()
		card.setup_product(p,id)
		if shelf:
			card.preview=shelf.get_texture()
			if card.locate_button:
				card.locate_button.pressed.connect(game.locate_part.bind(Parts.PRODUCTS[id]))
		add_child(card)
		cards.append(card)
		card.position=Vector2(x+316*i,168 if pages.size()>1 else 135)
		card.size=Vector2(296,432)
		card.pressed.connect(game.purchase.bind(id))

func go_back() -> void:
	if detailed: toggle_details()
	else: game.resume(game.Mode.SHOP)

func toggle_details() -> void:
	detailed=not detailed
	back_button.text="Esc   Назад" if detailed else "Esc   В цех"
	detail_button.text="F   Свернуть" if detailed else "F   Подробнее"
	for card in cards:
		card.detailed=detailed
		if card.locate_button: card.locate_button.visible=not detailed
		card.queue_redraw()

func _unhandled_input(event:InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventKey or not event.pressed or event.echo: return
	var key:int=event.physical_keycode if event.physical_keycode else event.keycode
	if key==KEY_F or (detailed and key==KEY_ESCAPE):
		get_viewport().set_input_as_handled()
		toggle_details()

func _draw() -> void:
	var g:=Ink.new(self)
	frame(g,"Магазин")
	if receipt: g.text(210,663,receipt,18,g.CYAN if receipt.begins_with("Куплено") else g.GOLD,803,g.CENTER)
