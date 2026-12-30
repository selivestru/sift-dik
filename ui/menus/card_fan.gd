extends Node2D

signal illustration_requested
signal dismissed
signal original_toggled

const Card=preload("res://ui/cards/card.gd")
const Lang=Card.Lang
const GOLD=Color("e5bc76")
const IVORY=Color("fff2d6")
const INK=Color("101528")
const BAR_HEIGHT=78
const FAN_SCALE=0.8
const STEP=195.0
const DRAG_DISTANCE=150.0
const CLICK_SLOP=6.0
var screen:Rect2
var cards=[]
var index=0
var selected:
	get: return cards[index] if cards else null
var eye:Vector2
var eye_hover=false
# Кнопка «исходная карта» есть, только когда центральную карту есть с чем сравнить.
var toggle:Vector2
var toggle_hover=false
var comparable=false:
	set(value):
		if comparable==value: return
		comparable=value
		queue_redraw()
var original=false:
	set(value):
		if original==value: return
		original=value
		queue_redraw()
var press_origin=null
var pressed_card=-1
var last_x=0.0
var dragging=false
var offset=0.0
var motion:Tween

func resize(bounds):
	screen=bounds
	eye=Vector2(screen.end.x-58,screen.end.y-BAR_HEIGHT*.5)
	toggle=eye+Vector2.LEFT*68
	queue_redraw()

func open(ids):
	clear()
	for id in ids:
		var card=Card.new()
		card.setup(id)
		add_child(card)
		cards.append(card)
	show()
	arrange(0.0)
	queue_redraw()

func clear():
	if motion: motion.kill()
	for card in cards:
		card.hide()
		card.queue_free()
	cards.clear()
	index=0
	press_origin=null
	dragging=false
	eye_hover=false
	toggle_hover=false
	comparable=false
	original=false
	hide()

func arrange(cursor):
	offset=cursor
	for i in cards.size():
		var card=cards[i]
		var d=i-cursor
		var distance=absf(d)
		var side=signf(d)
		var first=minf(1,distance)
		card.visible=distance<4
		if !card.visible: continue
		var rest=maxf(0,distance-1)
		card.position=Vector2(640,365)+Vector2(side*(STEP*first+92*rest),22*first+17*rest)*FAN_SCALE
		card.scale=Vector2.ONE*(1.16-.25*first-.05*rest)*FAN_SCALE
		card.rotation=side*(.085*first+.07*rest)
		card.modulate=Color.WHITE.darkened(.18*first+.1*rest)
		card.z_index=50-roundi(distance*10)

func select(next):
	index=clampi(next,0,cards.size()-1)
	press_origin=null
	dragging=false
	if motion: motion.kill()
	motion=create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	motion.tween_method(arrange,offset,float(index),.22)
	queue_redraw()

func card_at(point):
	var hit=-1
	for i in cards.size():
		var card=cards[i]
		if !card.visible or (hit>=0 and cards[hit].z_index>card.z_index): continue
		var p=card.transform.affine_inverse()*point
		if card.spell and p.y<0:
			if p.distance_to(Vector2(0,-99))>134 and p.distance_to(Vector2(-113,-184))>40.8 and card.faction_at(p)=="": continue
		if Rect2(-174,-248,348,500).has_point(p): hit=i
	return hit

func drag_to(x):
	var dx=x-last_x
	if !dragging:
		if absf(dx)<CLICK_SLOP: return
		if motion: motion.kill()
		dragging=true
	last_x=x
	# На краях не накапливаем лишний ход мыши, чтобы сразу можно было вернуться.
	arrange(clampf(offset-dx/DRAG_DISTANCE,0,cards.size()-1))
	var nearest=roundi(offset)
	if nearest!=index:
		index=nearest
		queue_redraw()

func _notification(what):
	if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT and press_origin!=null:
		select(index)

func handle(e,close_rect):
	if e is InputEventKey and e.pressed and !e.echo:
		if e.keycode==KEY_LEFT: select(index-1)
		if e.keycode==KEY_RIGHT: select(index+1)
	if !(e is InputEventMouse): return
	var p=to_local(e.position)
	var hover=p.distance_to(eye)<=28
	if eye_hover!=hover:
		eye_hover=hover
		queue_redraw()
	var over=has_toggle() and p.distance_to(toggle)<=28
	if toggle_hover!=over:
		toggle_hover=over
		queue_redraw()
	if e is InputEventMouseMotion:
		if press_origin!=null and cards.size()>1:
			drag_to(p.x)
		return
	if !(e is InputEventMouseButton): return
	if e.button_index==MOUSE_BUTTON_WHEEL_UP and e.pressed: select(index-1)
	if e.button_index==MOUSE_BUTTON_WHEEL_DOWN and e.pressed: select(index+1)
	if e.button_index!=MOUSE_BUTTON_LEFT: return
	if e.pressed:
		# Листать можно с любой точки, в том числе с кнопок и нижней панели.
		press_origin=p
		pressed_card=card_at(p)
		last_x=p.x
		return
	if press_origin==null: return
	var origin=press_origin
	press_origin=null
	if cards.size()>1: drag_to(p.x)
	if dragging:
		select(index)
	elif origin.distance_to(p)>=CLICK_SLOP:
		return
	elif close_rect.has_point(origin) and close_rect.has_point(p):
		dismissed.emit()
	elif origin.distance_to(eye)<=28 and hover:
		illustration_requested.emit()
	elif toggle_hover and origin.distance_to(toggle)<=28:
		original=!original
		original_toggled.emit()
	elif pressed_card>=0:
		select(pressed_card)
	elif origin.y<screen.end.y-BAR_HEIGHT:
		dismissed.emit()

func has_toggle(): return comparable and index==0

func _draw():
	if !cards: return
	draw_rect(screen,Color("040915b0"))
	var y=screen.end.y-BAR_HEIGHT
	draw_rect(Rect2(screen.position.x,y,screen.size.x,BAR_HEIGHT),Color("070d1aec"))
	draw_line(Vector2(screen.position.x,y),Vector2(screen.end.x,y),GOLD,1.5)
	var name_text=Card.Catalog.title(selected.data).to_upper()
	if original and index==0: name_text+=Lang.t(" · ИСХОДНАЯ")
	var font=selected.title
	var n=26
	while n>14 and font.get_string_size(name_text,HORIZONTAL_ALIGNMENT_LEFT,-1,n).x>900: n-=1
	draw_string(font,Vector2(190,y+48),name_text,HORIZONTAL_ALIGNMENT_CENTER,900,n,IVORY)
	var tint=IVORY if eye_hover else GOLD
	draw_circle(eye,27,Color("34425a") if eye_hover else INK)
	draw_circle(eye,27,tint,false,1.6,true)
	for side in [-1,1]:
		var points=PackedVector2Array()
		for x in range(-17,18):
			points.append(eye+Vector2(x,side*10*cos(x*PI/34)))
		draw_polyline(points,tint,2,true)
	draw_circle(eye,6,tint)
	draw_circle(eye,3,INK)
	if has_toggle(): draw_toggle()

# Стрелка назад по кругу. Нажатая кнопка залита золотом.
func draw_toggle():
	var tint=IVORY if toggle_hover else GOLD
	var back=GOLD if original else (Color("34425a") if toggle_hover else INK)
	var mark=INK if original else tint
	draw_circle(toggle,27,back)
	draw_circle(toggle,27,tint,false,1.6,true)
	draw_arc(toggle,12,-PI*.75,PI*.85,32,mark,2.4,true)
	var tip=toggle+Vector2.from_angle(-PI*.75)*12
	draw_colored_polygon([tip+Vector2(-6,-5),tip+Vector2(6,3),tip+Vector2(-5,7)],mark)
	draw_circle(toggle,2.5,mark)
	if toggle_hover:
		var hint=Lang.t("Вернуть текущую" if original else "Исходная карта")
		draw_string_outline(Card.Fonts.body,Vector2(toggle.x-190,screen.end.y-BAR_HEIGHT-14),hint,HORIZONTAL_ALIGNMENT_CENTER,380,18,5,INK)
		draw_string(Card.Fonts.body,Vector2(toggle.x-190,screen.end.y-BAR_HEIGHT-14),hint,HORIZONTAL_ALIGNMENT_CENTER,380,18,IVORY)
