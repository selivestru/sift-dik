extends Node2D

# Экран стартовой замены. Карты остаются узлами руки, здесь меняется их расстановка.
signal confirmed(indices)
signal finished
enum Stage { DEAL, CHOOSE, RETURN, DRAW, HOLD }
const Card=preload("res://ui/cards/card.gd")
const Lang=Card.Lang
const Controls=preload("res://ui/menus/menu_controls.gd")
const GOLD=Color("f4cc84")
const ROSE=Color("ff818b")
const SKY=Color("65ddf1")
const CONFIRM=Rect2(510,684,260,56)
const ZOOM=.76
const STEP=290
const FLIGHT=.62
const STAGGER=.12
const RETURN_TIME=.36
const HOLD_TIME=.55
var stage=Stage.DEAL
var elapsed=0.0
var marked=[]
var hovered=-1
var pointer=Vector2(-500,-500)
# Метки рисуются выше карт, фон — ниже.
var marks=Node2D.new()

func _ready():
	z_index=110
	marks.z_index=10
	marks.draw.connect(draw_marks)
	add_child(marks)
	hide()

func cards():
	return get_parent().hand

func open():
	marked.clear()
	for card in cards():
		marked.append(false)
		card.hide()
	hovered=-1
	pointer=get_local_mouse_position()
	show()
	enter(Stage.DEAL)
	advance(0.0)

func close():
	hide()
	for card in cards():
		card.modulate=Color.WHITE
		card.face_down=false
		card.skew=0
		card.show()

func enter(next):
	stage=next
	elapsed=0.0
	redraw()

func redraw():
	queue_redraw()
	marks.queue_redraw()

func center(i):
	return Vector2(640+(i-(marked.size()-1)*.5)*STEP,374)

func button_rect(i):
	return Rect2(center(i)+Vector2(-92,212),Vector2(184,42))

func chosen():
	return range(marked.size()).filter(func(i): return marked[i])

func arrival(count):
	return FLIGHT+STAGGER*maxi(count-1,0)

func place(i,progress):
	var card=cards()[i]
	# Карта летит по дуге от колоды и по пути переворачивается лицом.
	var lift=sin(PI*progress) if progress<1 else 0.0
	var angle=PI*(1-smoothstep(.15,.85,progress))
	card.position=get_parent().DECK_POS[0].lerp(center(i),progress)-Vector2(0,70*lift)
	card.scale=Vector2(maxf(.02,absf(cos(angle))),1)*lerpf(.22,ZOOM,progress)
	card.skew=.10*sin(angle)*signf(cos(angle)) if progress<1 else 0.0
	card.rotation=-.16*lift
	card.face_down=cos(angle)<0
	card.z_index=z_index+1+i

func advance(delta):
	elapsed+=delta
	var moving=range(marked.size()) if stage==Stage.DEAL else chosen()
	match stage:
		Stage.DEAL,Stage.DRAW:
			for order in moving.size():
				var i=moving[order]
				var time=elapsed-order*STAGGER
				if time>=0 and !cards()[i].visible:
					cards()[i].show()
					get_parent().sounds.draw_card(0)
				place(i,smoothstep(0.0,FLIGHT,time))
			if elapsed>=arrival(moving.size()):
				enter(Stage.CHOOSE if stage==Stage.DEAL else Stage.HOLD)
				update_hover()
		Stage.CHOOSE:
			for i in marked.size():
				var card=cards()[i]
				var zoom=ZOOM+(.03 if i==hovered else 0.0)
				card.scale=Vector2.ONE*move_toward(card.scale.x,zoom,delta*.5)
		Stage.RETURN:
			for i in moving:
				place(i,1.0-smoothstep(0.0,RETURN_TIME,elapsed))
			if elapsed>=RETURN_TIME:
				for i in moving:
					cards()[i].modulate=Color.WHITE
					cards()[i].hide()
				confirmed.emit(moving)
				enter(Stage.DRAW)
		Stage.HOLD:
			if elapsed>=HOLD_TIME:
				close()
				finished.emit()

func card_index(point):
	for i in marked.size():
		# Карту можно посмотреть и на лету, когда она повернулась лицом.
		if !cards()[i].visible or cards()[i].face_down: continue
		if Rect2(-175,-252,350,504).has_point(cards()[i].to_local(to_global(point))): return i
	return -1

# Для общих подсказок. Точка в глобальных координатах.
func card_at(point):
	var i=card_index(to_local(point))
	return cards()[i] if i>=0 else null

func option_at(point):
	if stage!=Stage.CHOOSE: return -1
	var i=card_index(point)
	if i>=0: return i
	for j in marked.size():
		if button_rect(j).has_point(point): return j
	return -1

func update_hover():
	hovered=option_at(pointer)
	redraw()

func toggle(i):
	if stage!=Stage.CHOOSE or i<0 or i>=marked.size(): return
	marked[i]=!marked[i]
	cards()[i].modulate=Color(.5,.5,.56) if marked[i] else Color.WHITE
	redraw()

func confirm():
	if stage!=Stage.CHOOSE: return
	if chosen(): enter(Stage.RETURN)
	else:
		confirmed.emit([])
		enter(Stage.HOLD)

func handle(e):
	if e is InputEventKey:
		if e.pressed and !e.echo and e.keycode==KEY_SPACE: confirm()
		return
	if !(e is InputEventMouse): return
	pointer=get_parent().to_local(e.position)
	update_hover()
	if !(e is InputEventMouseButton) or !e.pressed: return
	if e.button_index==MOUSE_BUTTON_RIGHT:
		var i=card_index(pointer)
		if i>=0: get_parent().inspect.emit(cards()[i].card_id)
	elif e.button_index==MOUSE_BUTTON_LEFT:
		if CONFIRM.has_point(pointer): confirm()
		else: toggle(hovered)

func caption(canvas,value,middle,size,color,font=Card.Fonts.display):
	var y=middle.y+(font.get_ascent(size)-font.get_descent(size))*.5
	canvas.draw_string(font,Vector2(middle.x-400,y),value,HORIZONTAL_ALIGNMENT_CENTER,800,size,color)

func draw_button(canvas,rect,value,fill,edge,size,color=Card.WHITE):
	canvas.draw_style_box(Controls.box(fill,edge,10),rect)
	caption(canvas,value,rect.get_center(),size,color)

func _draw():
	var field=get_parent()
	draw_rect(field.area,Color("050b17e4"))
	caption(self,Lang.t("Стартовая рука"),Vector2(640,66),36,GOLD)
	var enemy=field.game.round_owner==1
	caption(self,Lang.t("Первая атака — соперника" if enemy else "Первая атака — ваша"),Vector2(640,108),19,ROSE if enemy else SKY)
	if stage!=Stage.CHOOSE: return
	caption(self,Lang.t("Отметьте карты, которые хотите заменить. Замена доступна один раз."),Vector2(640,140),17,Card.WHITE,Card.Fonts.body)
	for i in marked.size():
		var edge=ROSE if marked[i] else (SKY if i==hovered else field.EDGE)
		draw_button(self,button_rect(i),Lang.t("Оставить" if marked[i] else "Заменить"),Color("300f1a") if marked[i] else Color("142235"),edge,17)
	var count=chosen().size()
	var over=CONFIRM.has_point(pointer)
	draw_button(self,CONFIRM,Lang.t("Заменить карты: %d")%count if count else Lang.t("Оставить все"),Color("206184") if over else Color("154162"),SKY,21)

func draw_marks():
	if stage!=Stage.CHOOSE: return
	for i in chosen():
		draw_button(marks,Rect2(center(i)-Vector2(75,110),Vector2(150,48)),Lang.t("Замена"),Color("300f1af0"),ROSE,22,ROSE)
