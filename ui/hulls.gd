extends "res://ui/service_menu.gd"

const Chassis=preload("res://chassis.gd")
const Service=preload("res://models/service.gd")
const PREVIEW:=Rect2(342,151,562,365)
var viewport:SubViewport
var rig:Node3D
var model:Dictionary
var stats:Dictionary
var confirming:=false
var pending:=false
var message:=""
var rear:=false
const PER_PAGE:=4
var first:=0

func open(host) -> void:
	game=host
	p=game.profile
	viewport=preview_stage(Vector2i(1124,730))
	if game.session: game.session.hull_result.connect(completed)
	first=Chassis.TYPES.keys().find(p.current.model)/PER_PAGE*PER_PAGE
	select(p.current.model)

func select(key:String) -> void:
	if pending: return
	model=Chassis.TYPES[key]
	stats=p.stats(p.mounted,model)
	message=""
	confirming=false
	if rig: rig.free()
	rig=Node3D.new()
	viewport.add_child(rig)
	var car:Dictionary=p.current.merged({model=key},true)
	Service.preview(game.art,rig,p,car)
	angle(false)
	rebuild()

func angle(back:bool) -> void:
	rear=back
	var camera:=viewport.get_node("Camera") as Camera3D
	camera.position=Vector3(-5.65,4.14,5.08 if back else -5.08)
	camera.look_at(Vector3.UP*(model.bounds.y*.49+.1))
	viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
	queue_redraw()

func turn(back_view:bool) -> void:
	angle(back_view)
	rebuild()

func page(step:int) -> void:
	first+=step*PER_PAGE
	select(Chassis.TYPES.keys()[first])

func rebuild() -> void:
	reset_controls()
	if pending: return
	var y:=157
	var keys:=Chassis.TYPES.keys()
	if first>0: quiet("‹",209,102,46,page.bind(-1),false,40,26)
	if first+PER_PAGE<keys.size(): quiet("›",264,102,46,page.bind(1),false,40,26)
	for key:String in keys.slice(first,first+PER_PAGE):
		var item:Dictionary=Chassis.TYPES[key]
		var status:="Установлен" if key==p.current.model else ("Куплен" if key in p.hulls else "Доступен • %d кр."%item.hull_price)
		quiet(item.title+"\n"+status,44,y,269,select.bind(key),key==model.id,80,17)
		y+=91
	quiet("Спереди",475,537,142,turn.bind(false),not rear)
	quiet("Сзади",623,537,142,turn.bind(true),rear)
	button("Отмена" if confirming else "Esc    Назад",44,636,198,back)
	if model.id==p.current.model: return
	var owned:bool=model.id in p.hulls
	if not p.hull_error(model.id,owned).is_empty(): return
	var label:="Подтвердить установку" if confirming else "Установить"
	if not owned: label="Купить за %d кр."%model.hull_price
	button(label,925,633,311,apply_order,true,50,18)

func apply_order() -> void:
	if pending or game.mode!=game.Mode.FLEET or not game.can_switch(): return
	var owned:bool=model.id in p.hulls
	if not p.hull_error(model.id,owned).is_empty(): return
	if owned and not confirming:
		confirming=true
		rebuild()
		return
	pending=true
	rebuild()
	if game.session: game.session.request_hull(model.id,owned)
	else: completed(p.transact_hull(model.id,owned))

func completed(saved:bool) -> void:
	if not pending: return
	pending=false
	if saved and confirming:
		game.rebuild_vehicle()
		return
	confirming=false
	message="Куплен для всего парка. Теперь можно установить." if saved else "Операция отклонена. Проверьте соединение и сохранение."
	rebuild()

func back() -> void:
	if pending: return
	if confirming:
		confirming=false
		rebuild()
	else: game.resume(game.Mode.SHOP)

func _input(event:InputEvent) -> void:
	if is_visible_in_tree() and event is InputEventKey and event.pressed and not event.echo and (event.keycode==KEY_ESCAPE or event.physical_keycode==KEY_ESCAPE):
		get_viewport().set_input_as_handled()
		back()

func _draw() -> void:
	if model.is_empty(): return
	var g:=Ink.new(self)
	frame(g,"Корпуса")
	g.text(340,55,"Мастерская    /    "+p.current.title,18,MUTED,660)
	g.text(44,131,"КАТАЛОГ",16,g.GOLD,250,g.LEFT,g.heavy)
	g.text(342,131,model.maker+"    /    "+model.title,23,g.MILK,555,g.LEFT,g.heavy)
	g.box(342,151,562,365,PANEL)
	draw_texture_rect(viewport.get_texture(),PREVIEW,false)
	g.text(359,497,"С текущим оборудованием",15,MUTED)
	g.text(933,131,"ХАРАКТЕРИСТИКИ",16,g.GOLD,302,g.LEFT,g.heavy)
	var rows:=[["Корпус",str(model.hull_price)+" кр."],["Прочность",str(stats.hull)],["Масса","%d кг"%stats.mass],
		["Скорость","%.1f км/ч"%(stats.speed*3.6)],["Разгон","%.1f м/с²"%stats.accel],["Управляемость","%d %%"%roundi(stats.handling*100)]]
	var y:=182
	for row in rows:
		g.text(933,y,row[0],17,MUTED,155)
		g.text(1090,y,row[1],19,g.MILK,146,g.RIGHT,g.heavy)
		g.box(933,y+15,303,1,BORDER)
		y+=45
	g.text(933,472,model.category,18,g.PAPER,303)
	g.text(933,499,model.feature,17,MUTED,303)
	g.text(933,546,"Крыша, два борта и два гнезда",16,g.CYAN,303)
	g.text(933,573,"Оборудование сохраняется",16,MUTED,303)
	g.text(44,575,"Покупка для всего парка",16,MUTED,269)
	var hint:=message
	if hint.is_empty(): hint=p.hull_error(model.id,model.id in p.hulls)
	if pending: hint="Сохранение…"
	elif confirming: hint="Установить «%s» вместо «%s»?"%[model.title,p.chassis.title]
	elif hint.is_empty(): hint="Установка бесплатна" if model.id in p.hulls else "После покупки останется %d кр."%(p.credits-model.hull_price)
	g.text(270,666,hint,18,g.GOLD if confirming else g.MILK,631,g.CENTER)
