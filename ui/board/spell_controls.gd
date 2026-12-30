extends Node2D

const Card=preload("res://ui/cards/card.gd")
const Lang=Card.Lang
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
# Взрывное заклинание, показанное в очереди до применения.
var casting=null
# Разыгрываемая карта занимает место в очереди, пока игрок выбирает цели.
var draft=null
# Цель уже выбрана, игрок решает, какой вариант карты сыграть (сторона монеты).
var choosing=null
# Плавное положение значков. Расчёты и щелчки используют icon_pos.
var views=[]
var morph=0.0
var beams=Node2D.new()
# Рамки целей. Вместе с лучами лежат под плашками навыков и картами руки.
var frames=Node2D.new()
var outlines=[]
var preview=Card.new()
const ICON_RADIUS=33.0
const ICON_STEP=78.0
const PLAYER_HOLD=.70
const OPPONENT_HOLD=1.35

func _ready():
	z_index=72
	beams.material=ShaderMaterial.new()
	beams.material.shader=preload("res://shaders/target_beam.gdshader")
	beams.draw.connect(draw_beams)
	frames.draw.connect(draw_frames)
	for layer in [beams,frames]:
		layer.z_as_relative=false
		layer.z_index=field.badges.z_index-1
		add_child(layer)
	preview.setup(1)
	preview.scale=Vector2.ONE*.58
	preview.hide()
	add_child(preview)

func clear():
	clear_selection()
	resolving_spell=null
	casting=null
	choosing=null
	views.clear()
	morph=0.0

func dragging():
	return field.drag is Card and field.drag.spell

func over_board():
	return dragging() and field.DROP_ZONE.has_point(field.pointer)

# Подтверждённые, подготовленные и ещё не оформленные заклинания в порядке показа.
func queue():
	var entries=game.stack+game.pending
	if casting!=null: entries.append(casting)
	elif draft!=null: entries.append(draft)
	return entries

# Карта руки, которая уже лежит на поле значком.
func holds(index):
	if game.reserved(index) or field.choice.holds(index) or field.swap.holds(index) or field.picker.holds(index) or field.deployment.holds(index): return true
	if draft!=null and draft.index==index: return true
	return casting!=null and casting.side==0 and casting.index==index

func hidden_enemy_cards():
	return int(casting!=null and casting.side==1)+int(field.choice.visible and field.choice.side==1 and field.choice.offer==null)+int(field.swap.active() and field.swap.side==1)

func hand_origin(entry):
	if entry.side:
		var count=game.enemy_hand.size()
		var offset=entry.index-(count-1)*.5
		return Vector2(640+offset*minf(73,588.0/maxi(1,count-1)),field.area.position.y+35)
	return field.pointer

func _process(delta):
	morph=move_toward(morph,1.0 if over_board() else 0.0,delta/.14)
	var entries=queue()
	var count=entries.size()+int(dragging())
	var kept=[]
	var moving=false
	var k=1-exp(-delta*13)
	for i in entries.size():
		var view=null
		for v in views:
			if is_same(v.entry,entries[i]): view=v
		if view==null: view={"entry":entries[i],"pos":hand_origin(entries[i]),"age":0.0}
		var goal=icon_pos(i,count)
		if view.pos.distance_squared_to(goal)>.01: moving=true
		view.pos=view.pos.lerp(goal,k)
		view.age+=delta
		kept.append(view)
	var kicking=field.flights.active or field.flights.styles.marks
	if field.swap.active() or field.picker.active() or kicking or moving or kept.size()!=views.size() or dragging(): queue_redraw()
	views=kept

# Новая запись модели продолжает движение прежнего значка.
func hand_over(old,entry):
	for v in views:
		if is_same(v.entry,old): v.entry=entry

func shown_pos(entry):
	for v in views:
		if is_same(v.entry,entry): return v.pos
	return hand_origin(entry)

func clear_selection():
	selected=-1
	editing=-1
	pressed=-1
	hovered=-1
	draft=null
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
	return game.target_side(field.hand[selected].data,0,targets.size())

func target_at(point):
	if selected_side()==game.ANY_TARGET:
		for side in 2:
			if point.distance_to(field.reputation_pos(side))<=49: return side
	return field.at(point)

func target_pos(target):
	return field.reputation_pos(target) if target is int else target.pos

# Выбранные цели, которые ещё на поле: к погибшим луч не ведём.
func live_targets(entry):
	return entry.targets.filter(func(u): return game.valid_target(u,game.ANY_TARGET))

func accepts(unit):
	return game.suits_spell(unit,field.hand[selected].data,selected_side())

func can_pick(index):
	var data=field.hand[index].data
	if game.reserved(index):
		field.reject(Lang.t("Карта уже в очереди"))
	elif game.can_play(data): return true
	elif !game.affordable(data): field.reject(Lang.t("Недостаточно Энергии"))
	elif !game.enough_targets(data,0): field.reject(Lang.t("Нет подходящих целей"))
	elif game.stack.size()+game.pending.size()>=game.MAX_STACK: field.reject(Lang.t("Очередь заполнена"))
	else: field.reject(Lang.t("Медленное заклинание должно идти первым вне боя"))
	return false

func select_card(index,edit=-1):
	if edit<0 and !can_pick(index): return
	var data=field.hand[index].data
	clear_selection()
	selected=index
	editing=edit
	if edit<0:
		draft={"kind":field.hand[index].card_id,"index":index,"side":0,"speed":data.speed,"targets":targets,
			"grants":field.hand[index].grants}
	field.hover=-1
	field.focus=null
	field.dirty=true
	if data.targets==0: complete()

func complete():
	var entry=draft
	var index=selected
	var victims=targets.duplicate()
	var options=game.Abilities.choices(field.hand[index].data)
	if options:
		choosing={"index":index,"targets":victims,"editing":editing,"entry":entry}
		clear_selection()
		if entry!=null:
			# Значок остаётся в очереди, пока открыт выбор.
			entry.targets=victims
			draft=entry
		field.busy=true
		field.dirty=true
		field.choice.open(index,null,0,options)
		return
	if editing<0 and entry.speed=="Взрывное":
		clear_selection()
		cast_burst(index,victims,0,entry)
		return
	var ok=game.retarget(editing,victims) if editing>=0 else game.play(index,victims)
	if ok and entry!=null: hand_over(entry,game.pending.back())
	clear_selection()
	field.dirty=true
	if ok: field.schedule_turn()

# Куда уходит карта выбранной стороны.
func choice_pos():
	return shown_pos(choosing.entry if choosing.entry!=null else game.pending[choosing.editing])

# Сторона выбрана или выбор отменён (-1). Без выбора новая карта возвращается в руку,
# а у подготовленной остаются прежние цель и сторона.
func finish_choice(option):
	var plan=choosing
	choosing=null
	clear_selection()
	field.dirty=true
	if option<0: return
	var ok=game.retarget(plan.editing,plan.targets,option) if plan.editing>=0 else game.play(plan.index,plan.targets,0,option)
	if !ok: return
	if plan.entry!=null: hand_over(plan.entry,game.pending.back())
	field.schedule_turn()

# Какую карту показывать в очереди: выбранный вариант или саму карту.
func shown_kind(entry):
	return entry.get("choice",entry.kind)

func damage_origin(entry):
	if is_same(entry,casting): return icon_pos(queue().size()-1)
	return icon_pos(game.stack.size()-1)

func launch_damage(entry):
	var data=game.card_data(entry.kind)
	if !data.has("target_damage") and !data.get("silence",false): return
	var live=game.affected(entry)
	if data.get("require_all",false) and live.size()!=data.targets: return
	# Волна одна на всё поле, даже если бойцов нет.
	if data.get("everyone",false):
		field.flights.damage(entry,null,damage_origin(entry))
		return
	for victim in live: field.flights.damage(entry,victim,damage_origin(entry))

# Взрывное тоже сначала ложится в очередь, чтобы игрок увидел карту и её цель.
# Ответить на него нельзя: правила не меняются, пауза только для показа.
func cast_burst(index,victims,side,entry=null):
	var cards=game.enemy_hand if side else game.hand
	if entry==null: entry={"index":index,"kind":cards[index],"side":side,"speed":"Взрывное"}
	entry.targets=victims
	casting=entry
	field.busy=true
	field.dirty=true
	if side:
		field.sounds.play("spell_play")
		show_preview(entry.kind,Vector2(930,390))
	await get_tree().create_timer(OPPONENT_HOLD if side else PLAYER_HOLD,false).timeout
	if !is_same(casting,entry): return
	preview.hide()
	launch_damage(entry)
	while field.flights.has_effects_from(entry):
		await field.flights.damage_arrived
		if !is_same(casting,entry): return
	# Полёты эффектов стартуют из значка, поэтому снимаем его после применения.
	resolving_spell=entry
	game.play(index,victims,side)
	casting=null
	field.dirty=true
	while field.flights.active or field.places.blocking() or field.impact_pending():
		await get_tree().process_frame
		if !is_same(resolving_spell,entry): return
	resolving_spell=null
	field.busy=false
	field.dirty=true
	field.schedule_turn()

func flight_origin(entry):
	if entry.speed=="Взрывное":
		if casting!=null: return icon_pos(queue().size()-1)
		return Vector2(640,345 if game.stack or game.pending else 400)
	# resolve_next уже снял верхнюю карту. Восстанавливаем её место до сдвига очереди.
	var index=game.stack.size()
	return icon_pos(index,index+1)

# При длинной очереди значки сжимаются, чтобы уместиться между сторонами.
func icon_step(count):
	return minf(ICON_STEP,680.0/maxi(1,count))

func icon_radius(count=slot_count()):
	return minf(ICON_RADIUS,icon_step(count)*.44)

func slot_count():
	return queue().size()+int(dragging())

func icon_pos(index,count=slot_count()):
	return Vector2(640+((count-1)*.5-index)*icon_step(count),400)

func icon_at(point):
	var shown=queue().size()
	var count=shown+int(dragging())
	var radius=icon_radius(count)+3
	for i in shown:
		if point.distance_to(icon_pos(i,count))<=radius: return i
	return -1

func show_preview(kind,at,grants=[]):
	preview.setup(kind)
	preview.grants=grants
	preview.position=at
	preview.queue_redraw()
	preview.show()

# Карта заклинания под курсором. Работает и во время эффектов.
func hover(point):
	var index=icon_at(point)
	if index!=hovered:
		hovered=index
		preview.hide()
		if index>=0 and pressed<0:
			show_preview(shown_kind(queue()[index]),Vector2(870 if point.x<=640 else 410,390),queue()[index].get("grants",[]))
		queue_redraw()
	return index

func handle(e):
	if game.ending: return false
	var point=field.pointer
	var click=e is InputEventMouseButton and e.pressed
	if selected>=0:
		queue_redraw()
		if click and e.button_index==MOUSE_BUTTON_RIGHT: escape()
		elif click and e.button_index==MOUSE_BUTTON_LEFT:
			var u=target_at(point)
			# Щелчок по самому заклинанию возвращает его в руку, промах ничего не меняет.
			if icon_at(point)==active_index(): escape()
			elif u!=null and accepts(u) and !targets.any(func(t): return is_same(t,u)):
				targets.append(u)
				if targets.size()==field.hand[selected].data.targets: complete()
		return true
	var index=hover(point)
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
				field.reject(Lang.t("Перемещать можно только быстрые заклинания"))
			elif index<0 and point.y>=field.BENCH.position.y:
				game.cancel_spell(source)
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

func active_index():
	return game.stack.size()+editing if editing>=0 else queue().size()-1

# Заклинание, о котором сейчас нужно рассказать игроку.
func spotlight():
	# Во время поединка смотрим на бойцов.
	if field.duelists: return null
	if selected>=0: return queue()[active_index()]
	if casting!=null: return casting
	return resolving_spell if game.stack.any(func(e): return is_same(e,resolving_spell)) else null

func beam(a,b,tint,strength=1.0):
	var delta=b-a
	if delta.length()<24: return
	beams.draw_set_transform((a+b)*.5,delta.angle())
	var size=Vector2(delta.length()+44,76)
	# Длина луча нужна шейдеру, чтобы узор не растягивался.
	beams.draw_texture_rect(field.white_pixel,Rect2(-size*.5,size),false,Color(tint,strength),false)
	beams.draw_set_transform(Vector2.ZERO)

# Луч упирается в край цели, чтобы не закрывать портрет и числа.
func beam_end(start,target):
	var center=target_pos(target)
	var delta=start-center
	if target is int: return center+delta.normalized()*46
	var half=Vector2(field.card_width(target),field.unit_height(target))*.5
	var ratio=minf(half.x/maxf(.01,absf(delta.x)),half.y/maxf(.01,absf(delta.y)))
	return center+delta*minf(1,ratio*.94)

func outline(target,tint):
	outlines.append({"target":target,"tint":tint})

func draw_frames():
	for item in outlines: draw_frame(item.target,item.tint)

func draw_frame(target,tint):
	if target is int:
		for i in 7: frames.draw_circle(target_pos(target),50+i*1.6,Color(tint,.24*(1-i/7.0)),false,2.4,true)
		return
	var size=Vector2(field.card_width(target),field.unit_height(target))+Vector2.ONE*2*field.RIM
	var style=StyleBoxFlat.new()
	style.draw_center=false
	style.set_corner_radius_all(field.UNIT_RADIUS+1)
	style.border_color=tint
	style.set_border_width_all(2)
	style.shadow_color=Color(tint,.5)
	style.shadow_size=9
	frames.draw_style_box(style,Rect2(field.unit_center(target)-size*.5,size).grow(1))

# Замена бойца: луч от карты к тому, кого она вытеснит.
func draw_swap_beam():
	var swap=field.swap
	if swap.falling or field.prediction!=null: return
	var tint=ROSE if swap.side else SKY
	if swap.aimed==null and (swap.side or swap.hit(field.pointer)): return
	var center=swap.card.position
	var end=beam_end(center,swap.aimed) if swap.aimed!=null else field.pointer
	# Луч выходит из края карты и не закрывает её текст.
	var delta=end-center
	var half=Vector2(165,238)*swap.card.scale
	var ratio=minf(half.x/maxf(.01,absf(delta.x)),half.y/maxf(.01,absf(delta.y)))
	beam(center+delta*minf(1,ratio),end,tint)

func draw_swap():
	var swap=field.swap
	if field.prediction!=null: return
	if swap.aimed!=null:
		outline(swap.aimed,ROSE)
		# Удар наискосок показывает, что боец будет уничтожен.
		var half=Vector2(field.card_width(swap.aimed),field.unit_height(swap.aimed))*Vector2(.44,.36)
		var a=swap.aimed.pos+half*Vector2(-1,1)
		var b=a.lerp(swap.aimed.pos+half*Vector2(1,-1),1-pow(1-clampf(swap.aim_age/.16,0,1),3))
		var side=(b-a).normalized().orthogonal()
		var middle=(a+b)*.5
		for layer in [[24.0,Color(1,.30,.08,.30)],[14.0,Color(1,.48,.12,.80)],[6.0,Color(1,.95,.80)]]:
			if a.distance_to(b)>4: draw_colored_polygon([a,middle+side*layer[0]*.5,b,middle-side*layer[0]*.5],layer[1])
	if swap.falling: return
	var edge=swap.CENTER.x-165*swap.ZOOM-26
	var message=Lang.t("Соперник\nзаменяет бойца" if swap.side else "Выберите бойца\nдля замены")
	var font=Card.Fonts.display
	var rect=Rect2(edge-300,400-6,300,60)
	write(font,message,rect,27,Card.WHITE)
	if !swap.side: label_at(Lang.t("ПКМ — вернуть"),Vector2(swap.CENTER.x+165*swap.ZOOM+110,400))

# Лучи от карты бойца к выбранным целям и к курсору.
func draw_picker_beams():
	var picker=field.picker
	if field.prediction!=null: return
	var center=picker.card.position
	var ends=picker.targets.map(func(u): return beam_end(center,u))
	var aimed=picker.pick(field.pointer)
	if aimed!=null and !picker.chosen(aimed): ends.append(beam_end(center,aimed))
	elif aimed==null and !picker.hit(field.pointer): ends.append(field.pointer)
	var half=Vector2(165,238)*picker.card.scale
	for end in ends:
		var delta=end-center
		var ratio=minf(half.x/maxf(.01,absf(delta.x)),half.y/maxf(.01,absf(delta.y)))
		beam(center+delta*minf(1,ratio),end,SKY)

func draw_picker():
	var picker=field.picker
	if field.prediction!=null: return
	if picker.replaced!=null: outline(picker.replaced,ROSE)
	var aimed=picker.pick(field.pointer)
	if aimed!=null: outline(aimed,SKY)
	for i in picker.targets.size():
		outline(picker.targets[i],SKY)
	var count=game.Abilities.chosen_rule(picker.card.data).count
	var edge=picker.CENTER.x-165*picker.ZOOM-26
	write(Card.Fonts.display,Lang.t("Выберите союзника") if picker.ally else Lang.t("Выберите до %d врагов") % count,Rect2(edge-330,397,330,34),27,Card.WHITE)
	write(Card.Fonts.body,Lang.t("Выбрано %d из %d") % [picker.targets.size(),picker.limit],Rect2(edge-330,424,330,20),15,SKY)
	label_at(Lang.t("ПКМ — вернуть"),Vector2(picker.CENTER.x+165*picker.ZOOM+110,400))

func draw_beams():
	if field.picker.active():
		draw_picker_beams()
		return
	if field.swap.active():
		draw_swap_beam()
		return
	var entry=spotlight()
	if entry==null or field.prediction!=null: return
	var start=shown_pos(entry)
	var tint=Color(ROSE if entry.side else SKY)
	if selected<0:
		# Луч гаснет, как только монета улетает к бойцу.
		if !field.flights.has_effects_from(entry) and !field.toss.leaving():
			for target in live_targets(entry): beam(start,beam_end(start,target),tint)
		return
	for target in targets: beam(start,beam_end(start,target),tint,.75)
	var aimed=target_at(field.pointer)
	beam(start,beam_end(start,aimed) if aimed!=null and accepts(aimed) else field.pointer,tint)

func icon_texture(kind):
	if !icons.has(kind): icons[kind]=load("res://art/"+Card.Catalog.lookup(kind).art+"_short.webp")
	return icons[kind]

func draw_icon(p,entry,waiting,active,radius=ICON_RADIUS,alpha=1.0):
	var color=SKY if entry.side==0 else ROSE
	var points=PackedVector2Array()
	var uv=PackedVector2Array()
	for i in 64:
		var v=Vector2.from_angle(i*TAU/64)
		points.append(p+v*(radius-5))
		uv.append((v+Vector2.ONE)*.5)
	if active:
		for i in 9: draw_circle(p,radius+1.5+i*1.4,Color(color,.20*(1-i/9.0)*alpha),false,2.2,true)
	draw_circle(p+Vector2(0,3),radius+1,Color(0,0,0,.4*alpha),true,-1,true)
	draw_circle(p,radius,Color(INK,alpha),true,-1,true)
	draw_polygon(points,[Color(1,1,1,alpha*(.72 if waiting else 1.0))],uv,icon_texture(shown_kind(entry)))
	draw_circle(p,radius-4,Color(GOLD,alpha),false,1.6,true)
	draw_circle(p,radius-1,Color(color,alpha*(.65 if waiting and !active else 1.0)),false,3,true)
	if alpha<=.6: return
	var badge=p+Vector2(.69,.69)*radius
	draw_circle(badge,11.5,Color(INK,alpha),true,-1,true)
	draw_circle(badge,11.5,Color(GOLD,alpha),false,1.2,true)
	Card.speed_icon(self,badge,entry.speed,21)

# При ударе летит сам значок: замах, рывок и отскок с затуханием.
func draw_kicks():
	var flights=field.flights
	var styles=flights.styles
	for f in flights.active:
		if f.get("style","")!=styles.KICK: continue
		var t=flights.progress(f)
		draw_icon(styles.point(f,t),f.source,false,true,icon_radius()*lerpf(1.0,1.22,smoothstep(0,styles.WINDUP,t)))
	for m in styles.marks:
		if m.style!=styles.KICK or m.age>=styles.RETURN: continue
		var t=m.age/styles.RETURN
		draw_icon(m.pos-m.direction*(16+70*(1-pow(1-t,2))),m.source,false,false,icon_radius()*lerpf(1.22,.85,t),1-t)

# Место в центре, куда ляжет перетаскиваемое заклинание.
func draw_landing():
	var p=icon_pos(queue().size())
	var r=icon_radius()
	var light=.45+.55*morph
	for i in 8: draw_circle(p,r+i*1.7,Color(SKY,.13*(1-i/8.0)*light),false,2.4,true)
	draw_circle(p,r-2,Color(Color("0d3b63"),.85),true,-1,true)
	draw_circle(p,r-2,Color(SKY,light),false,2.4,true)
	draw_circle(p,r-7,Color(SKY,.35*light),false,1.2,true)
	Card.speed_icon(self,p,field.drag.data.speed,r*1.15)

func write(font,message,rect,size,tint):
	draw_multiline_string_outline(font,rect.position,message,HORIZONTAL_ALIGNMENT_RIGHT,rect.size.x,size,-1,7,Color(INK,.95))
	draw_multiline_string(font,rect.position,message,HORIZONTAL_ALIGNMENT_RIGHT,rect.size.x,size,-1,tint)

# Слева от очереди пишем, что делает заклинание и чего ждёт игра.
func draw_caption(entry,edge):
	var data=game.card_data(shown_kind(entry))
	var width=minf(330,edge-field.FIGHT.position.x-8)
	var note=Card.Catalog.title(data)
	if selected>=0:
		note=Lang.t("Выберите врага" if selected_side()==1 else "Выберите союзника")
		if selected_side()==game.ANY_TARGET: note=Lang.t("Выберите бойца или Репутацию")
		elif selected_side()==game.ANY_FIGHTER: note=Lang.t("Выберите любого бойца")
		elif data.get("blocker",false): note=Lang.t("Выберите блокирующего союзника")
		if data.targets>1: note+=" "+Lang.t("%d из %d")%[targets.size()+1,data.targets]
	elif entry.side: note=Lang.t("Соперник: %s")%Card.Catalog.title(data)
	if field.fizzle.holds(entry): note=Lang.t("%s — цели больше нет")%note
	if width<150: return
	var body=Card.Fonts.display
	# Прибавка вида +0|+3 не разрывается переносом.
	var text=Card.Catalog.description(data).replace("\n"," ").replace("|","\u2060|\u2060")
	var size=19
	var height=body.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_RIGHT,width,size).y
	# Длинный текст мельче, иначе он закрывает числа бойцов.
	if height>body.get_height(size)*3.5:
		size=16
		height=body.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_RIGHT,width,size).y
	var left=edge-width
	var top=400-(height+19)*.5
	write(body,text,Rect2(left,top+body.get_ascent(size),width,height),size,Card.WHITE)
	write(Card.Fonts.body,note,Rect2(left,top+height+14,width,20),14,ROSE if entry.side else SKY)

func _draw():
	beams.queue_redraw()
	frames.queue_redraw()
	outlines.clear()
	if field.picker.active():
		draw_picker()
		return
	if field.swap.active():
		draw_swap()
		return
	var burst=field.flights.charging_spell()
	if burst and burst.source.speed=="Взрывное" and resolving_spell==null: draw_icon(burst.start,burst.source,false,true)
	var entries=queue()
	var count=entries.size()+int(dragging())
	var radius=icon_radius(count)
	var extent=radius+(count-1)*icon_step(count)*.5
	var left=Vector2((183+640-extent)*.5,400)
	var right=Vector2((1097+640+extent)*.5,400)
	if hovered>=0 and hovered<entries.size():
		for u in live_targets(entries[hovered]): draw_line(icon_pos(hovered),target_pos(u),GOLD,3,true)
	if pressed>=0: draw_line(icon_pos(game.stack.size()+pressed),field.pointer,SKY,3,true)
	var focus=spotlight()
	for i in entries.size():
		var entry=entries[i]
		if (field.striker!=null and is_same(entry,resolving_spell)) or field.flights.styles.moves_icon(entry) or field.fizzle.holds(entry) or field.toss.holds(entry): continue
		draw_icon(shown_pos(entry),entry,i>=game.stack.size() and !is_same(entry,casting),is_same(entry,focus) or i==hovered,radius)
	if dragging():
		draw_landing()
		if morph>0:
			var shape={"kind":field.drag.card_id,"side":0,"speed":field.drag.data.speed}
			draw_icon(field.pointer,shape,false,true,lerpf(62,40,morph),morph)
		return
	if field.prediction!=null: return
	if focus!=null:
		# У выбираемого заклинания цели ещё не записаны, погибших не обводим.
		var marked=targets.duplicate() if selected>=0 else game.affected(focus)
		var aimed=target_at(field.pointer) if selected>=0 else null
		if aimed!=null and accepts(aimed): marked.append(aimed)
		for target in marked: outline(target,ROSE if focus.side else SKY)
	draw_kicks()
	# Карты ответа на «Сделку» сами объясняют, чего ждёт игра.
	if focus!=null and (!field.choice.visible or field.choice.offer==null): draw_caption(focus,640-maxf(extent,field.toss.extent(focus))-18)
	if selected>=0:
		# Длинная очередь подходит вплотную к центральной кнопке.
		if extent<270: label_at(Lang.t("ПКМ — вернуть"),right)
	elif entries and !field.busy:
		if game.pending:
			if extent<270:
				if game.pending.any(func(e): return game.card_data(e.kind).targets>0): label_at(Lang.t("ЛКМ — цель"),left)
				label_at(Lang.t("ПКМ — вернуть"),right)
		elif game.phase==game.Phase.RESPONSE:
			label_at(Lang.t("Ваш ответ"),left)
		elif game.phase==game.Phase.BLOCK:
			label_at(Lang.t("Ваша защита"),left)
	elif entries and focus==null:
		label_at(Lang.t("Применение" if resolving_spell!=null else "Ход соперника"),left)
