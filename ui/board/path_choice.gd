extends Node2D

signal decided(index,target,side,form)
const Card=preload("res://ui/cards/card.gd")
const CANCEL=Rect2(540,674,200,48)
const GOLD=Color("f4cc84")
const FLIGHT=0.52
const STAGGER=0.12
const AI_FINISH=1.55
var cards=[]
var index=-1
var target=null
var side=0
var options=[]
var elapsed=0.0
var hovered=-1
var selected=-1
var pointer=Vector2(INF,INF)

func _ready():
	z_index=110
	hide()

func center(i):
	return Vector2(640+(i-(options.size()-1)*.5)*370,386)

func open(slot,old,owner,ids,decision=-1):
	index=slot
	target=old
	side=owner
	options=ids
	selected=decision
	elapsed=0.0
	hovered=-1
	pointer=get_global_mouse_position()
	if !side:
		for i in options.size():
			var card=Card.new()
			card.setup(options[i])
			add_child(card)
			cards.append(card)
	show()
	queue_redraw()
	advance(0.0)

func finish(form):
	hide()
	for card in cards: card.queue_free()
	cards.clear()
	decided.emit(index,target,side,form)
	target=null

func arrival():
	return FLIGHT+STAGGER*maxi(options.size()-1,0)

func flight_progress(i):
	return smoothstep(0.0,FLIGHT,elapsed-i*STAGGER)

func advance(delta):
	var previous=elapsed
	elapsed+=delta
	if !side:
		if elapsed>=arrival(): hovered=cards.find(card_at(pointer))
		for i in cards.size():
			var progress=flight_progress(i)
			var card=cards[i]
			card.visible=elapsed>=i*STAGGER
			card.position=get_parent().DECK_POS[side].lerp(center(i),progress)
			var desired=lerpf(.32,.90,progress)
			if elapsed>=arrival():
				desired=.97 if i==hovered else .90
				card.scale=Vector2.ONE*(.90 if previous<arrival() else move_toward(card.scale.x,desired,delta*.7))
			else: card.scale=Vector2.ONE*desired
	if side: queue_redraw()
	if side and elapsed>=AI_FINISH: finish(selected)

func card_at(point):
	if elapsed<arrival(): return null
	for card in cards:
		if Rect2(-175,-252,350,504).has_point(card.to_local(point)): return card
	return null

func handle(e):
	if side: return
	if e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE:
		finish(-1)
	elif e is InputEventMouse:
		pointer=e.position
		var card=card_at(pointer) if elapsed>=arrival() else null
		hovered=cards.find(card)
		queue_redraw()
		if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
			if card: finish(card.card_id)
			elif CANCEL.has_point(to_local(e.position)): finish(-1)

func caption(value,y,size):
	draw_string(Card.Fonts.display,Vector2(0,y),value,HORIZONTAL_ALIGNMENT_CENTER,1280,size,GOLD)

func _draw():
	draw_rect(get_parent().area,Color("050b17e9"))
	caption("Соперник выбирает путь" if side else "Выберите путь",88,33)
	for x in [200,880]:
		draw_line(Vector2(x,76),Vector2(x+200,76),Color(GOLD,.45),2)
	if !side:
		draw_rect(CANCEL,Color("192942"))
		draw_rect(CANCEL,GOLD,false,1.5)
		caption("Отмена   ·   Esc",705,19)
		return
	# Рубашки не связаны с порядком форм. Выбор виден только после розыгрыша.
	for i in options.size():
		if elapsed<i*STAGGER: continue
		var progress=flight_progress(i)
		var rise=smoothstep(.90,1.20,elapsed) if i==options.size()/2 else 0.0
		var p=get_parent().DECK_POS[side].lerp(center(i),progress)+Vector2.UP*(rise*44+sin(elapsed*6-i)*5*progress)
		draw_set_transform(p,0,Vector2.ONE*lerpf(.32,1.0,progress)*(1+rise*.08))
		for j in 2:
			var rect=Rect2(-119,-169,238,338).grow(-13*j)
			draw_rect(rect,Color("193348") if j else Card.DARK)
			draw_rect(rect,GOLD,false,3 if !j else 1.5)
		for r in [86,65,36]:
			draw_polyline([Vector2(0,-r*1.45),Vector2(r,0),Vector2(0,r*1.45),Vector2(-r,0),Vector2(0,-r*1.45)],GOLD,3,true)
		draw_circle(Vector2.ZERO,38,Card.DARK)
		draw_circle(Vector2.ZERO,38,GOLD,false,3,true)
		draw_string(Card.Fonts.display,Vector2(-40,18),"S",HORIZONTAL_ALIGNMENT_CENTER,80,50,GOLD)
	draw_set_transform(Vector2.ZERO)
