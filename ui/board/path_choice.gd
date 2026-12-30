extends Node2D

# Выбор формы. Сыгранная карта вылетает в центр, раскручивается и раскрывается
# в несколько путей. Выбранный путь сам опускается на скамейку.
# Так же выбирают сторону монеты: карта-сторона уходит в значок заклинания в очереди.
# Ответ на «Сделку» тоже выбирают картами. Они вылетают из её значка, отменить выбор нельзя.
signal decided(index,target,side,form)
enum Stage { OPEN, CHOOSE, REVEAL, LEAVE }
const Card=preload("res://ui/cards/card.gd")
const Lang=Card.Lang
const Controls=preload("res://ui/menus/menu_controls.gd")
const CANCEL=Rect2(540,674,200,48)
const GOLD=Color("f4cc84")
const ZOOM=.90
const HOVER=.98
const STEP=370
# Полёт в центр, раскрытие веером и задержка между картами.
const MERGE=.40
const SPLIT=.66
const STAGGER=.07
const LEAVE_TIME=.56
const CANCEL_TIME=.26
# Посадка общая с обычным бойцом: карта белеет, вспышка скрывает подмену.
const Flight=preload("res://ui/board/deploy_flight.gd")
# Соперник думает и приподнимает выбранную рубашку. Форма видна только на пути к скамейке:
# карта переворачивается в первой половине спуска и белеет позже, чем своя.
const AI_THINK=.25
const AI_PICK=.40
const AI_HOLD=.15
const AI_LEAVE=.95
const AI_FLIP=Vector2(.12,.50)
const AI_WHITEN=.58
# Над «Сделкой» соперник думает дольше.
const OFFER_THINK=.90
const SPARKS=26
var stage=Stage.OPEN
var cards=[]
var played=null
var index=-1
var target=null
var side=0
var options=[]
var elapsed=0.0
var clock=0.0
var hovered=-1
var selected=-1
var picked=-1
var pointer=Vector2(INF,INF)
var focus=[]
var poses=[]
var origin=Vector2.ZERO
var origin_zoom=.4
# Место на скамейке, куда опускается выбранная карта.
var landing=null
# Точка, к которой летит выбранная карта: место бойца или значок заклинания.
var goal=Vector2.ZERO
var spell=false
# Запись «Сделки», на которую сейчас отвечают.
var offer=null
var halo=Node2D.new()
var light=Node2D.new()
var labels=Node2D.new()
# Белый блок поверх выбранной карты перед посадкой.
var cover=Node2D.new()
@onready var field=get_parent()

func _ready():
	z_index=110
	light.material=ShaderMaterial.new()
	light.material.shader=preload("res://shaders/flight_glow.gdshader")
	light.draw.connect(draw_light)
	add_child(light)
	halo.material=ShaderMaterial.new()
	halo.material.shader=preload("res://shaders/aura.gdshader")
	halo.draw.connect(draw_halo)
	add_child(halo)
	labels.z_index=8
	labels.draw.connect(draw_labels)
	add_child(labels)
	cover.z_index=10
	cover.draw.connect(draw_cover)
	add_child(cover)
	hide()

func center(i):
	return Vector2(640+(i-(options.size()-1)*.5)*STEP,386)

func middle():
	return (options.size()-1)/2

# Карта руки спрятана, пока её изображает этот экран.
func holds(slot):
	return visible and side==0 and slot==index

func make_card(kind,face_down=false):
	var card=Card.new()
	card.setup(kind)
	card.face_down=face_down
	add_child(card)
	return card

# Варианты соперника лежат рубашкой вверх. Форма бойца открывается по пути к скамейке,
# ответ на «Сделку» не открывается совсем: игрок видит только её итог.
func concealed():
	return side==1

# Отвечает противник того, кто сыграл «Сделку». decision — решение соперника, у игрока его нет.
func open_offer(entry,decision=-1):
	offer=entry
	open(-1,null,1-entry.side,Card.Catalog.ANSWERS,decision)

func open(slot,old,owner,ids,decision=-1):
	index=slot
	target=old
	side=owner
	options=ids
	selected=decision
	stage=Stage.OPEN
	elapsed=0.0
	clock=0.0
	hovered=-1
	picked=-1
	landing=null
	pointer=get_global_mouse_position()
	if offer!=null:
		origin=field.spells.shown_pos(offer)
		origin_zoom=.15
	elif side:
		origin=Vector2(640,field.area.position.y+35)
		origin_zoom=.30
	else:
		origin=field.hand[slot].position
		origin_zoom=field.hand[slot].scale.x
	focus.clear()
	for i in options.size():
		# Рубашки соперника не выдают порядок форм: в центре всегда выбранная.
		var card=make_card(selected if concealed() and i==middle() else options[i],concealed())
		if offer==null: card.show_grants(field.game,slot,side)
		card.hide()
		card.material=ShaderMaterial.new()
		card.material.shader=preload("res://shaders/shine.gdshader")
		cards.append(card)
		focus.append(0.0)
	var source=field.game.enemy_hand if side else field.game.hand
	played=make_card(source[slot] if offer==null else offer.kind,concealed() and offer==null)
	spell=played.spell
	if offer==null: played.show_grants(field.game,slot,side)
	show()
	advance(0.0)

func finish(form):
	# Запоминаем посадку только после полёта, иначе боец появляется как обычно.
	if stage!=Stage.LEAVE or form<0: landing=null
	hide()
	for card in cards: card.queue_free()
	if played!=null: played.queue_free()
	played=null
	cards.clear()
	if offer!=null:
		var entry=offer
		offer=null
		if form>=0: field.game.answer_offer(entry,form==Card.Catalog.ACCEPT)
		return
	decided.emit(index,target,side,form)
	if landing!=null: field.deployment.flash(landing)
	target=null
	landing=null

func arrival():
	return MERGE+SPLIT+STAGGER

func flight_progress(i):
	return clampf((elapsed-MERGE-STAGGER*absi(i-middle()))/SPLIT,0,1)

# Мягкая остановка с лёгким заходом за точку.
static func settle(t):
	var s=1.25
	return 1+(s+1)*pow(t-1,3)+s*pow(t-1,2)

static func glide(t):
	return t*t*t*(t*(t*6-15)+10)

# Поворот вокруг вертикальной оси: ширина сжимается, наклон создаёт объём.
func turn(card,angle,zoom,face_down=null):
	var c=cos(angle)
	card.scale=Vector2(maxf(.02,absf(c)),1)*zoom
	card.skew=.10*sin(angle)*signf(c)
	card.face_down=c<0 if face_down==null else face_down

func advance(delta):
	elapsed+=delta
	clock+=delta
	match stage:
		Stage.OPEN:
			place_opening()
			if elapsed>=arrival():
				enter(Stage.REVEAL if side else Stage.CHOOSE)
				hovered=cards.find(card_at(pointer))
		Stage.CHOOSE: place_choice(delta)
		Stage.REVEAL:
			place_reveal()
			if elapsed>=think()+AI_PICK+AI_HOLD: leave(selected)
		Stage.LEAVE:
			place_leaving()
			if elapsed>=leave_time():
				finish(cards[picked].card_id if picked>=0 else -1)
				return
	redraw()

func think():
	return AI_THINK if offer==null else OFFER_THINK

func leave_time():
	if picked<0: return CANCEL_TIME
	return AI_LEAVE if concealed() and offer==null else LEAVE_TIME

func enter(next):
	stage=next
	elapsed=0.0

func redraw():
	for node in [self,light,halo,labels,cover]: node.queue_redraw()

func place_opening():
	# Сыгранная карта взлетает по дуге и встаёт ребром в центре.
	var t=glide(clampf(elapsed/MERGE,0,1))
	var goal=center(middle())
	if options.size()%2==0: goal=Vector2(640,386)
	played.visible=elapsed<MERGE
	played.position=origin.lerp(goal,t)+Vector2(0,(1 if side else -1)*sin(PI*t)*34)
	played.rotation=.10*sin(PI*t)
	turn(played,smoothstep(.55,1.0,t)*PI*.5,lerpf(origin_zoom,.80,t),true if concealed() and offer==null else null)
	for i in cards.size():
		var card=cards[i]
		var raw=flight_progress(i)
		card.visible=elapsed>=MERGE and (raw>0 or i==middle())
		var move=settle(raw)
		var offset=i-(cards.size()-1)*.5
		card.position=goal.lerp(center(i),move)+Vector2(0,-46*sin(PI*raw)*absf(offset))
		card.rotation=offset*.16*sin(PI*raw)
		var spin=lerpf(PI*.5,TAU,1-pow(1-raw,2.6))
		turn(card,spin,lerpf(.80,ZOOM,smoothstep(0,1,raw)),true if concealed() else null)
		card.z_index=1 if i==middle() else 0
		card.material.set_shader_parameter("sweep",-1.0)

func drift(i):
	return Vector2(0,sin(clock*1.7+i*1.9)-sin((clock-elapsed)*1.7+i*1.9))*3*smoothstep(0,.6,elapsed)

func place_choice(delta):
	hovered=cards.find(card_at(pointer))
	var k=1-exp(-delta*11)
	for i in cards.size():
		focus[i]=lerpf(focus[i],1.0 if i==hovered else 0.0,k)
	var any=focus.max()
	for i in cards.size():
		var card=cards[i]
		card.position=center(i)+drift(i)+Vector2(0,-13*focus[i])
		card.scale=Vector2.ONE*(ZOOM+(HOVER-ZOOM)*focus[i]-.025*(any-focus[i]))
		card.rotation=0
		card.skew=0
		card.face_down=false
		card.z_index=int(i==hovered)
		card.modulate=Color.WHITE.lerp(Color(.60,.62,.70),any-focus[i])
		card.material.set_shader_parameter("sweep",-.4+2.2*clampf((elapsed-i*.09)/.75,0,1))

func place_reveal():
	var t=glide(clampf((elapsed-think())/AI_PICK,0,1))
	for i in cards.size():
		var card=cards[i]
		var own=i==middle()
		card.position=center(i)+drift(i)+Vector2(0,-16*t if own else 10*t)
		card.rotation=0
		focus[i]=t if own else 0.0
		card.modulate=Color.WHITE if own else Color.WHITE.lerp(Color(.42,.45,.55),t)
		turn(card,0,lerpf(ZOOM,HOVER if own else .84,t),true)
		card.z_index=int(own)

func leave(form):
	if stage==Stage.LEAVE: return
	picked=-1
	for i in cards.size():
		if form>=0 and cards[i].card_id==form: picked=i
	if concealed() and picked>=0: picked=middle()
	hovered=-1
	# Продолжаем движение с того места, где карты застал щелчок.
	poses=cards.map(func(c): return [c.position,c.scale,c.modulate,c.visible,c.rotation])
	if picked>=0:
		var count=field.game.group(side).size()
		if offer!=null: goal=field.spells.shown_pos(offer)
		elif spell: goal=field.spells.choice_pos()
		else: landing=target.pos if target!=null else Vector2(field.bench_x(count,count+1),132 if side else field.BENCH.get_center().y)
		if !spell: goal=landing
	enter(Stage.LEAVE)

func place_leaving():
	var t=clampf(elapsed/leave_time(),0,1)
	if played.visible: played.modulate.a=1-t
	for i in cards.size():
		var card=cards[i]
		var pose=poses[i]
		card.skew=lerpf(card.skew,0.0,t)
		if i==picked:
			# Короткий подъём, затем карта уменьшается до размера бойца.
			var lift=smoothstep(0,.24,t)
			var fall=glide(clampf((t-.20)/.80,0,1))
			card.position=(pose[0]+Vector2(0,-20*lift)).lerp(goal,fall)
			card.rotation=(goal.x-pose[0].x)*.00035*sin(PI*fall)
			card.scale=(pose[1]*(1+.05*lift)).lerp(Vector2.ONE*.15 if spell else field.deployment.seat_size()/Flight.BODY.size,fall)
			card.modulate=Color.WHITE
			if concealed() and offer==null: flip(card)
			# Заклинание растворяется в своём значке, белеет только боец.
			if spell: card.modulate.a=1-smoothstep(.82,1.0,t)
			else: Flight.whiten(card,whiten_progress())
			# Выше гаснущей кнопки отмены.
			card.z_index=9
			focus[i]=lerpf(1.0,0.0,smoothstep(.3,.9,t))
			continue
		focus[i]=0.0
		var away=glide(minf(1,t*(1.7 if picked>=0 else 1.0)))
		var tint=pose[2]
		tint.a=1-away
		card.modulate=tint
		if picked>=0:
			card.position=pose[0]+Vector2(signf(i-picked)*46,26)*away
			card.scale=pose[1]*(1-.14*away)
		else:
			card.position=pose[0].lerp(Vector2(640,400),away)
			card.scale=pose[1]*lerpf(1,.45,away)

# Карта соперника раскрывается только на пути к скамейке.
func flip(card):
	var angle=PI*(1+smoothstep(AI_FLIP.x,AI_FLIP.y,landing_progress()))
	card.face_down=cos(angle)<0
	card.scale.x*=maxf(.02,absf(cos(angle)))
	card.skew=.10*sin(angle)*signf(cos(angle))

# Доля пути вниз после короткого подъёма.
func landing_progress():
	return clampf((elapsed/leave_time()-.20)/.80,0,1)

func whiten_progress():
	return clampf((landing_progress()-AI_WHITEN)/(1-AI_WHITEN),0,1) if side else landing_progress()

func draw_cover():
	if !spell and stage==Stage.LEAVE and picked>=0 and picked<cards.size(): Flight.draw_cover(cover,cards[picked],whiten_progress())

func card_at(point):
	if side or stage!=Stage.CHOOSE: return null
	# Область не двигается вместе с картой, поэтому подсветка не дрожит у края.
	var p=to_local(point)
	for i in cards.size():
		if Rect2(center(i)-Vector2(158,239),Vector2(316,468)).has_point(p): return cards[i]
	return null

func can_cancel():
	return !side and offer==null and stage!=Stage.LEAVE

func handle(e):
	if side or stage==Stage.LEAVE: return
	if e is InputEventKey:
		if can_cancel() and e.pressed and e.keycode==KEY_ESCAPE: leave(-1)
	elif e is InputEventMouse:
		pointer=e.position
		var card=card_at(pointer)
		hovered=cards.find(card)
		if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
			if card: leave(card.card_id)
			elif can_cancel() and CANCEL.has_point(to_local(e.position)): leave(-1)

# Общая видимость фона и подписей.
func shade():
	if stage==Stage.OPEN: return smoothstep(0,MERGE,elapsed)
	if stage==Stage.LEAVE: return 1-smoothstep(.25,1.0,elapsed/leave_time())
	return 1.0

func _draw():
	draw_rect(field.area,Color(Color("050b17"),(.90 if offer==null else .74)*shade()))
	# У рубашки нет выступающих значков, поэтому ореол повторяет её ровный край.
	for i in cards.size():
		if !cards[i].face_down or focus[i]<=.01: continue
		draw_set_transform_matrix(cards[i].transform)
		Flight.rounded(self,Flight.BODY,Flight.BODY_RADIUS,Color(Flight.GLOW,.6*focus[i]),Color(Flight.GLOW,.6*focus[i]),24)
		draw_set_transform_matrix(Transform2D.IDENTITY)

func glow(p,size,tint):
	light.draw_texture_rect(field.white_pixel,Rect2(p-size*.5,size),false,tint)

func draw_light():
	var k=shade()
	glow(Vector2(640,386),Vector2(1500,820),Color(Color("2f6fae"),.20*k))
	if stage==Stage.OPEN:
		var near=smoothstep(.45,1.0,elapsed/MERGE)
		var after=clampf((elapsed-MERGE)/.55,0,1)
		var p=Vector2(640,386)
		glow(p,Vector2(520,760)*(.5+.5*near+.9*after),Color(GOLD,.85*near*pow(1-after,2)))
		if after>0 and after<1:
			for i in SPARKS:
				var kick=fposmod(sin(i*78.233)*437.58,1.0)
				var direction=Vector2.from_angle(i*2.39996)*Vector2(1.5,1)
				var at=p+direction*(60+(1-pow(1-after,3))*(130+190*kick))+Vector2(0,40*after*after)
				glow(at,Vector2.ONE*(12+16*kick)*(1-after*.6),Color(Color("ffe3a6"),1-after))
	for i in cards.size():
		if !cards[i].visible: continue
		var strength=(.16+.40*focus[i])*k*cards[i].modulate.a
		glow(cards[i].position,Vector2(660,860)*cards[i].scale.y,Color(GOLD,strength))

func draw_halo():
	for i in cards.size():
		if focus[i]<=.01 or cards[i].face_down: continue
		halo.draw_set_transform_matrix(cards[i].transform)
		# Ореол соперника одинаков для любой формы.
		var kind=1.0 if spell else .66 if !side and cards[i].data.factions.size()==2 else .33
		halo.draw_texture_rect(field.white_pixel,Rect2(-220,-300,440,600),false,Color(1,1,kind,focus[i]*cards[i].modulate.a))
	halo.draw_set_transform_matrix(Transform2D.IDENTITY)

func caption(value,y,size,tint):
	labels.draw_string(Card.Fonts.display,Vector2(0,y),value,HORIZONTAL_ALIGNMENT_CENTER,1280,size,tint)

func draw_labels():
	var k=shade()
	labels.modulate.a=k
	var y=88-14*(1-k)
	if offer!=null:
		var unit=Card.Catalog.title(field.game.card_data(offer.targets[0].card_id))
		caption(Lang.t("Соперник обдумывает сделку: %s" if side else "Соперник предлагает сделку: %s")%unit,y,33,GOLD)
		return
	caption(Lang.t("Выберите сторону монеты" if spell else "Соперник выбирает путь" if side else "Выберите путь"),y,33,GOLD)
	for direction in [-1,1]:
		var a=Vector2(640+direction*(280 if spell else 240),y-12)
		labels.draw_line(a,a+Vector2(direction*200*k,0),Color(GOLD,.45),2,true)
	if side: return
	var over=stage==Stage.CHOOSE and CANCEL.has_point(to_local(pointer))
	labels.draw_style_box(Controls.box(Color("28466b") if over else Color("192942"),GOLD,10),CANCEL)
	caption(Lang.t("Отмена   ·   Esc"),705,19,GOLD)
