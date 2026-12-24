extends Node2D

const Card=preload("res://ui/cards/card.gd")
const SKY=Color("65ddf1")
const ROSE=Color("ff818b")
const GOLD=Color("dbba7b")
const INK=Color("0b1322")
var icons={}
@onready var field=get_parent()
@onready var game=field.game
var selected=-1
var editing=-1
var targets=[]
var pressed=-1
var hovered=-1
var resolving_spell=null
var casting=null
var preview=Card.new()

func _ready():
	z_index=72
	preview.setup(1)
	preview.scale=Vector2.ONE*.58
	preview.hide()
	add_child(preview)

func clear_selection():
	selected=-1
	editing=-1
	pressed=-1
	hovered=-1
	targets.clear()
	preview.hide()
	queue_redraw()

func escape():
	if selected>=0 or pressed>=0:
		clear_selection()
	elif game.pending and field.drag==null:
		while game.pending: game.cancel_spell(game.pending.size()-1)
		clear_selection()
	else: return false
	field.dirty=true
	return true

func selected_side():
	return game.target_side(field.hand[selected].data,0)

func target_at(point):
	if selected_side()==-1:
		for side in 2:
			if point.distance_to(field.reputation_pos(side))<=49: return side
	return field.at(point)

func target_pos(target):
	return field.reputation_pos(target) if target is int else target.pos

func accepts(unit):
	return game.valid_target(unit,selected_side())

func select_card(index,edit=-1):
	var data=field.hand[index].data
	if edit<0:
		if game.reserved(index):
			field.reject("Карта уже в очереди")
			return
		if !game.can_play(data):
			if !game.affordable(data): field.reject("Недостаточно Энергии")
			elif !game.enough_targets(data,0): field.reject("Нет подходящих целей")
			elif game.stack.size()+game.pending.size()>=game.MAX_STACK: field.reject("Очередь заполнена")
			else: field.reject("Медленное заклинание должно идти первым вне боя")
			return
	clear_selection()
	selected=index
	editing=edit
	field.hover=-1
	field.focus=null
	field.dirty=true
	if data.targets==0: complete()

func complete():
	var burst=field.hand[selected].data.speed=="Взрывное"
	if burst and field.hand[selected].data.has("target_damage"):
		var index=selected
		var victims=targets.duplicate()
		clear_selection()
		cast_burst(index,victims,0)
		return
	var ok=game.retarget(editing,targets) if editing>=0 else game.play(selected,targets)
	clear_selection()
	if !ok: return
	if burst:
		field.tell("Взрывное заклинание применено")
	field.schedule_turn()

func damage_origin(entry):
	if entry.speed!="Взрывное": return icon_pos(game.stack.size()-1)
	if entry.side:
		var count=game.enemy_hand.size()
		var offset=entry.index-(count-1)*.5
		return Vector2(640+offset*minf(73,588.0/maxi(1,count-1)),field.area.position.y+35)
	return field.to_local(field.hand[entry.index].to_global(Vector2(0,-99)))

func launch_damage(entry):
	var data=game.card_data(entry.kind)
	if !data.has("target_damage"): return
	var team=game.target_side(data,entry.side)
	var live=entry.targets.filter(func(u): return game.valid_target(u,team))
	if data.get("require_all",false) and live.size()!=data.targets: return
	for victim in live: field.flights.damage(entry,victim,damage_origin(entry))

func cast_burst(index,victims,side):
	var cards=game.enemy_hand if side else game.hand
	var entry={"index":index,"kind":cards[index],"side":side,"speed":"Взрывное","targets":victims}
	casting=entry
	field.busy=true
	field.auto_wait=0
	field.dirty=true
	launch_damage(entry)
	while field.flights.has_effects_from(entry):
		await field.flights.damage_arrived
		if !is_same(casting,entry): return
	var played=game.play(index,victims,side)
	field.dirty=true
	while field.impact_pending():
		await get_tree().process_frame
		if !is_same(casting,entry): return
	casting=null
	field.busy=false
	if played and !side: field.tell("Взрывное заклинание применено")
	field.schedule_turn()

func flight_origin(entry):
	if entry.speed=="Взрывное":
		return Vector2(640,345 if game.stack or game.pending else 400)
	# resolve_next уже снял верхнюю карту. Восстанавливаем её место до сдвига очереди.
	var index=game.stack.size()
	return icon_pos(index,index+1)

func icon_pos(index,count=game.stack.size()+game.pending.size()):
	return Vector2(640+((count-1)*.5-index)*58,400)

func icon_at(point):
	for i in game.stack.size()+game.pending.size():
		if point.distance_to(icon_pos(i))<=26: return i
	return -1

func handle(e):
	if game.ending: return false
	var point=field.pointer
	var click=e is InputEventMouseButton and e.pressed
	if selected>=0:
		queue_redraw()
		if click and e.button_index==MOUSE_BUTTON_RIGHT: escape()
		elif click and e.button_index==MOUSE_BUTTON_LEFT:
			var u=target_at(point)
			if u==null:
				escape()
			elif accepts(u) and !targets.any(func(t): return is_same(t,u)):
				targets.append(u)
				if targets.size()==field.hand[selected].data.targets: complete()
		return true
	var index=icon_at(point)
	if index!=hovered:
		hovered=index
		preview.hide()
		if index>=0 and pressed<0:
			var entry=(game.stack+game.pending)[index]
			preview.setup(entry.kind)
			preview.position=Vector2(870 if point.x<=640 else 410,390)
			preview.queue_redraw()
			preview.show()
		queue_redraw()
	var local=index-game.stack.size()
	if pressed>=0:
		queue_redraw()
		if click and e.button_index==MOUSE_BUTTON_RIGHT: escape()
		elif e is InputEventMouseButton and !e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
			var source=pressed
			clear_selection()
			if local==source:
				select_card(game.pending[source].index,source)
			elif local>=0 and !game.move_spell(source,local):
				field.reject("Перемещать можно только быстрые заклинания")
			field.dirty=true
		return true
	if index<0: return false
	field.hover=-1
	if click and local>=0:
		if e.button_index==MOUSE_BUTTON_RIGHT:
			game.cancel_spell(local)
			clear_selection()
			field.dirty=true
		elif e.button_index==MOUSE_BUTTON_LEFT:
			pressed=local
			preview.hide()
			queue_redraw()
	return true

func label_at(message,p):
	var font=Card.Fonts.body
	var w=font.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+28
	var style=StyleBoxFlat.new()
	style.bg_color=INK
	style.set_corner_radius_all(10)
	draw_style_box(style,Rect2(p-Vector2(w*.5,15),Vector2(w,30)))
	draw_string(font,p+Vector2(-w*.5,5),message,HORIZONTAL_ALIGNMENT_CENTER,w,15,GOLD)

func arrow(a,b):
	var points=PackedVector2Array()
	var control=(a+b)*.5+Vector2(0,-minf(115,a.distance_to(b)*.32))
	for i in 25:
		var t=i/24.0
		points.append(a.lerp(control,t).lerp(control.lerp(b,t),t))
	draw_polyline(points,Color(SKY,.25),9,true)
	draw_polyline(points,SKY,3,true)
	var d=(b-control).normalized()
	var n=d.orthogonal()*8
	draw_colored_polygon([b,b-d*18+n,b-d*18-n],SKY)

func draw_icon(p,entry,draft,active):
	if !icons.has(entry.kind):
		icons[entry.kind]=load("res://art/"+Card.Catalog.lookup(entry.kind).art+"_short.webp")
	var color=SKY if entry.side==0 else ROSE
	var points=PackedVector2Array()
	var uv=PackedVector2Array()
	for i in 48:
		var v=Vector2.from_angle(i*TAU/48)
		points.append(p+v*21)
		uv.append((v+Vector2.ONE)*.5)
	draw_circle(p,25,INK)
	draw_polygon(points,[Color(1,1,1,.58 if draft else 1.0)],uv,icons[entry.kind])
	draw_circle(p,23,color, false,2,true)
	if draft: draw_arc(p,26,0,TAU,48,Color(GOLD,.7),1,true)
	if active: draw_circle(p,27,GOLD,false,3,true)
	var badge=p+Vector2(15,14)
	draw_circle(badge,10,INK)
	Card.speed_icon(self,badge,entry.speed,20)

func _draw():
	if casting!=null and casting.side and field.flights.has_effects_from(casting): draw_icon(damage_origin(casting),casting,false,true)
	var burst=field.flights.charging_spell()
	if burst: draw_icon(burst.start,burst.source,false,true)
	var entries=game.stack+game.pending
	var left=Vector2((183+640-entries.size()*29)*.5,400)
	var right=Vector2((1077+640+entries.size()*29)*.5,400)
	if selected>=0:
		for u in game.units:
			if !accepts(u): continue
			var size=Vector2(field.card_width(u),field.unit_height(u))+Vector2.ONE*10
			draw_rect(Rect2(u.pos-size*.5,size),SKY,false,2)
		if selected_side()==-1:
			for side in 2: draw_circle(field.reputation_pos(side),50,SKY,false,2,true)
		for i in targets.size(): label_at(str(i+1),target_pos(targets[i]))
		var unit=target_at(field.pointer)
		var end=target_pos(unit) if unit!=null and accepts(unit) else field.pointer
		var start=icon_pos(game.stack.size()+editing) if editing>=0 else Vector2(field.hand_x(selected,false),field.area.end.y-125)
		if start.distance_to(end)>10: arrow(start,end)
		var count=field.hand[selected].data.targets
		var prompt="Выберите врага" if selected_side()==1 else "Выберите союзника"
		if selected_side()==-1: prompt="Выберите бойца или Репутацию"
		if count>1: prompt+=" %d из %d"%[targets.size()+1,count]
		label_at(prompt,Vector2(640,400) if !entries else left)
	if hovered>=0 and hovered<entries.size():
		for u in entries[hovered].targets: draw_line(icon_pos(hovered),target_pos(u),GOLD,3,true)
	if pressed>=0: draw_line(icon_pos(game.stack.size()+pressed),field.pointer,SKY,3,true)
	for i in entries.size():
		var active=is_same(entries[i],resolving_spell)
		draw_icon(icon_pos(i),entries[i],i>=game.stack.size(),active or i==hovered)
	if field.prediction!=null: return
	if entries and selected<0 and !field.busy:
		if game.pending:
			label_at("ЛКМ — цель",left)
			label_at("ПКМ — вернуть",right)
		elif game.phase==game.Phase.RESPONSE:
			label_at("Ваш ответ",left)
		elif game.phase==game.Phase.BLOCK:
			label_at("Ваша защита",left)
	elif entries and field.busy:
		label_at("Применение" if resolving_spell!=null else "Ход соперника",left)
