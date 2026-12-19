extends Node2D
signal inspect(index)
const Card=preload("res://ui/cards/card.gd")
const GOLD=Color("dbba7b")
const SKY=Color("65ddf1")
const ROSE=Color("ff818b")
const WHITE=Color("f8eed9")
const INK=Color("0b1322")
const EDGE=Color("40546b")
const BUTTON=Vector2(1150,400)
const BENCH=Rect2(260,598,760,140)
const FIGHT=Rect2(220,429,840,160)
const FOE_BENCH=Rect2(260,62,760,140)
# Both fighter gestures use the space between benches, including the centre line.
const DROP_ZONE=Rect2(FIGHT.position.x-24,FOE_BENCH.end.y,
	FIGHT.size.x+42,BENCH.position.y-FOE_BENCH.end.y)
const MatchState=preload("res://core/match/match_state.gd")
const Strike=preload("res://animations/strike.gd")
var game=MatchState.new()
var area=Rect2(0,0,1280,800)
var paused=false
var hand=[]
var pointer=Vector2(-500,-500)
var hover=-1
var drag=null
var portrait:Texture2D=load("res://art/"+Card.DATA[0].art+".webp")
const FOE_FIGHT=Rect2(220,211,840,160)
const ZONE_RADIUS=16
const GLOW_MARGIN=18
const ZONE_PAD=10.0
const RIM=3.0
const BENCH_HEIGHT=BENCH.size.y-2*(ZONE_PAD+RIM)
const BATTLE_HEIGHT=FIGHT.size.y-2*(ZONE_PAD+RIM)
var halos=Node2D.new()
var zone_light=ColorRect.new()
var zone_shader=ShaderMaterial.new()
var zone_age=0.0
var zone_fade=0.0
var zone_mode=0
var zone_accept=0.0
var white_pixel:Texture2D
var styles={}
var dirty=true
var focus=null
var hint=""
var timeout=0.0
var flash=0.0
var busy=false
var striker=null
var victim=null
var strike_offset=Vector2.ZERO
var strike_direction=Vector2.ZERO
var contact=Vector2.ZERO
var impact_age=1.0
var trail=0.0
const IMPACT_TIME=.43
signal struck(lane, target_side, direct)

var bench_slot=-1
var fight_slot=-1
var warning=Label.new()
var fade:Tween

func reject(message):
	if fade: fade.kill()
	warning.text=message
	warning.size=Vector2(510,46)
	warning.position=Vector2(clampf(pointer.x,270,1010)-255,clampf(pointer.y-128,300,478))
	warning.modulate.a=1
	fade=create_tween().set_parallel()
	fade.tween_property(warning,"position:y",warning.position.y-37,1.6)
	fade.tween_property(warning,"modulate:a",0.0,.45).set_delay(1.15)


func setup_zone_light():
	zone_shader.shader=preload("res://shaders/drag_zone.gdshader")
	var battle=FOE_FIGHT.merge(FIGHT)
	zone_shader.set_shader_parameter("battle_size",battle.size)
	zone_shader.set_shader_parameter("bench_size",BENCH.size)
	zone_shader.set_shader_parameter("bench_y",BENCH.position.y-battle.position.y)
	zone_shader.set_shader_parameter("corner_radius",float(ZONE_RADIUS))
	zone_shader.set_shader_parameter("margin",float(GLOW_MARGIN))
	zone_light.material=zone_shader
	zone_light.position=battle.position-Vector2.ONE*GLOW_MARGIN
	zone_light.mouse_filter=Control.MOUSE_FILTER_IGNORE
	zone_light.show_behind_parent=true
	zone_light.hide()
	add_child(zone_light)

func animate_zone(delta):
	var mode=0
	if drag is Card and !drag.spell and can_play(drag): mode=1
	elif drag is Dictionary and can_enter(drag): mode=2
	if mode==0 and zone_fade==0: return
	if mode!=0 and zone_mode!=mode:
		zone_mode=mode
		zone_age=0
		zone_fade=0
		zone_accept=0
		var bounds=FOE_FIGHT.merge(FIGHT)
		if mode==1: bounds=bounds.merge(BENCH)
		zone_light.size=bounds.grow(GLOW_MARGIN).size
		zone_shader.set_shader_parameter("extent",zone_light.size)
		zone_shader.set_shader_parameter("combat",mode==2)
	zone_age+=delta
	zone_fade=move_toward(zone_fade,1.0 if mode else 0.0,delta/.2)
	zone_accept=move_toward(zone_accept,1.0 if bench_slot>=0 or fight_slot>=0 else 0.0,delta/.15)
	zone_light.visible=zone_fade>0
	if !zone_light.visible: zone_mode=0
	zone_shader.set_shader_parameter("strength",smoothstep(0.0,1.0,zone_fade))
	zone_shader.set_shader_parameter("accepted",zone_accept)
	zone_shader.set_shader_parameter("elapsed",zone_age)

func _ready():
	setup_zone_light()
	var pixel=Image.create(1,1,false,Image.FORMAT_RGBA8)
	pixel.fill(Color.WHITE)
	white_pixel=ImageTexture.create_from_image(pixel)
	halos.material=ShaderMaterial.new()
	halos.material.shader=preload("res://shaders/aura.gdshader")
	halos.show_behind_parent=true
	halos.draw.connect(draw_halos)
	add_child(halos)
	warning.mouse_filter=Control.MOUSE_FILTER_IGNORE
	warning.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	warning.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	warning.add_theme_color_override("font_color",Color("ff9b9b"))
	warning.add_theme_font_size_override("font_size",19)
	var panel=StyleBoxFlat.new()
	panel.bg_color=Color("300f1af5")
	panel.border_color=ROSE
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(10)
	warning.add_theme_stylebox_override("normal",panel)
	warning.modulate.a=0
	warning.z_index=90
	add_child(warning)
	game.spawned.connect(on_spawn)
	game.drawn.connect(on_draw)
	game.hand_full.connect(tell.bind("Рука заполнена"))
	reset(true)

func reset(example):
	dirty=true
	warning.modulate.a=0
	cancel()
	for c in hand: c.queue_free()
	hand=[]
	game.reset(example)
	tell("Для призыва поднимите бойца выше скамейки" if game.demo else "Первый раунд • Пас для перехода хода")

func tell(s):
	dirty=true
	hint=s
	timeout=3.0

func on_spawn(u):
	dirty=true
	u.wide=0.0
	u.aura=0.0
	u.pos=Vector2(1020,120) if u.side else pointer
	if game.demo and game.turn==6 and pointer.x<0: u.pos=Vector2(640,132 if u.side else 668)

func on_draw(kind):
	dirty=true
	var c=Card.new()
	c.setup(kind)
	c.position=Vector2(183,655)
	c.scale=Vector2.ONE*.22
	add_child(c)
	hand.append(c)

func lane_count():
	var count=game.group(game.attacker(),true).size()
	if fight_slot>=0 and !game.defending: count+=1
	return count

func spacing(n):
	return minf(158,828.0/maxi(1,n))

func lane_x(i):
	var n=lane_count()
	return 640+(i-(n-1)*.5)*spacing(n)

func bench_x(i,n):
	return 640+(i-(n-1)*.5)*117

func update_slots():
	bench_slot=-1
	fight_slot=-1
	if drag is Card and !drag.spell and can_play(drag):
		if DROP_ZONE.has_point(pointer):
			bench_slot=game.group(0).size()
	if drag is Dictionary:
		if drag.lane>=0 and BENCH.has_point(pointer):
			bench_slot=game.group(0).size()
		if drag.lane<0 and DROP_ZONE.has_point(pointer):
			var n=game.group(0,true).size()
			if can_enter(drag):
				fight_slot=n

func destination(u):
	if u.lane>=0:
		return Vector2(lane_x(u.lane),(FOE_FIGHT if u.side else FIGHT).get_center().y)
	var row=game.group(u.side)
	var index=row.find(u)
	var count=row.size()
	if !u.side and bench_slot>=0:
		count+=1
	return Vector2(bench_x(index,count),132 if u.side else BENCH.get_center().y)

func card_width(u):
	return lerpf(95,spacing(lane_count())-12,u.wide)

func unit_height(u):
	return lerpf(BENCH_HEIGHT,BATTLE_HEIGHT,u.wide)

func can_enter(u):
	return !paused and !busy and game.can_enter(u)

func at(p,side=-1):
	for u in game.units:
		if side!=-1 and side!=u.side: continue
		var d=(p-u.pos).abs()
		if d.x<card_width(u)*.5+2 and d.y<unit_height(u)*.5+3: return u
	return null

func hand_x(i,open):
	var spacing=minf(127 if open else 110,690.0/maxi(hand.size()-1,1))
	return 640+(i-(hand.size()-1)*.5)*spacing

func pick_hand(p):
	if hover>=0 and hover<hand.size() and p.y<area.end.y-161:
		if absf(p.x-hand_x(hover,true))<119 and p.y>area.end.y-361: return hover
	if p.y<area.end.y-(161 if hover>=0 else 76): return -1
	var nearest=-1
	var dist=130.0 if hover>=0 else 69.0
	for i in hand.size():
		var dx=absf(p.x-hand_x(i,hover>=0))
		if dx<dist:
			dist=dx
			nearest=i
	return nearest

func update_focus():
	hover=-1 if drag!=null or busy or game.ending else pick_hand(pointer)
	focus=at(pointer) if hover<0 and drag==null and !busy else null

func _process(delta):
	if paused: return
	animate_zone(delta)
	if striker!=null:
		impact_age+=delta
		dirty=true
	if flash>0 or (timeout>0 and timeout<=delta): dirty=true
	timeout-=delta
	flash=maxf(0,flash-delta*2)
	var k=1-exp(-delta*20)
	for i in hand.size():
		var c=hand[i]
		c.playable=can_play(c)
		var old_aura=c.aura
		c.aura=Card.fade_aura(c.aura,c.playable,delta)
		var opened=hover>=0
		var a=(i-(hand.size()-1)*.5)/maxf(1,hand.size()*.5)
		var shift=signi(i-hover)*53 if opened else 0
		var dest=Vector2(hand_x(i,opened)+shift,area.end.y+18+a*a*10)
		var angle=a*.068
		var zoom=.38
		c.z_index=i+1
		if opened:
			angle=a*.19
			dest.y=area.end.y-46+a*a*50
			zoom=.47
		if hover==i or is_same(drag,c):
			dest=pointer if is_same(drag,c) else Vector2(hand_x(i,true),area.end.y-189)
			zoom=.53 if is_same(drag,c) else .72
			angle=0
			c.z_index=60
		if old_aura!=c.aura or c.position.distance_squared_to(dest)>.001 or absf(c.rotation-angle)>.0001 or absf(c.scale.x-zoom)>.0001:
			halos.queue_redraw()
		c.position=c.position.lerp(dest,k)
		c.rotation=lerpf(c.rotation,angle,k)
		c.scale=c.scale.lerp(Vector2.ONE*zoom,k)
	for u in game.units:
		var old_aura=u.aura
		u.aura=Card.fade_aura(u.aura,can_enter(u) and !is_same(drag,u),delta)
		var dest=pointer if is_same(drag,u) else destination(u)
		var wide=1.0 if u.lane>=0 or (is_same(drag,u) and DROP_ZONE.has_point(pointer)) else 0.0
		if u.pos.distance_squared_to(dest)>.001 or absf(u.wide-wide)>.0001: dirty=true
		if old_aura!=u.aura: halos.queue_redraw()
		u.pos=u.pos.lerp(dest,k)
		u.wide=lerpf(u.wide,wide,k)
	if dirty:
		queue_redraw()
		halos.queue_redraw()
		dirty=false

func cancel():
	dirty=true
	bench_slot=-1
	fight_slot=-1
	drag=null
	hover=-1
	focus=null

func can_play(c):
	return !paused and !busy and game.can_play(c.data)

func play(c):
	if !c.spell and !DROP_ZONE.has_point(pointer): return
	if !game.affordable(c.data):
		tell("Недостаточно энергии")
		return
	var target=at(pointer,0) if c.spell else null
	if c.spell and target==null:
		tell("Перетащите заклинание на своего бойца")
		return
	if !c.spell:
		if game.capacity_error()!="":
			reject(game.capacity_error())
			return
		if bench_slot<0: return
	if !game.play(hand.find(c),target): return
	if c.spell:
		if c.data.speed=="Быстрое":
			tell("Подтвердите очередь кнопкой справа")
		else:
			flash=1
			tell("Взрывное • +3 к атаке")
	hand.erase(c)
	c.queue_free()

func place(u):
	if BENCH.has_point(pointer) and u.lane>=0:
		game.return_to_bench(u)
	elif DROP_ZONE.has_point(pointer) and u.lane<0:
		if fight_slot<0:
			reject("Все атакующие уже заблокированы" if game.defending else "Зона боя заполнена")
			return
		game.enter_combat(u)

func action():
	if game.ending: return "Заново"
	if game.stack: return "Применить"
	if game.defending: return "Блок" if game.group(0,true) else "Без блока"
	return "Атака" if game.group(0,true) else "Пас"

func reputation_pos(side):
	return Vector2(111,300 if side else 500)

func recoil():
	var decay=exp(-impact_age*16.0)
	return strike_direction*(12.0*sin(impact_age*39.0)*decay)+strike_direction.orthogonal()*(5.0*sin(impact_age*117.0)*decay)

func apply_hit():
	impact_age=0.0
	trail=0
	var target_side=1-striker.side
	game.hit(striker,victim)
	struck.emit(striker.lane,target_side,victim==null)
	dirty=true

func strike(u,opponent):
	striker=u
	victim=opponent
	impact_age=1.0
	var start=destination(u)
	strike_direction=Vector2.DOWN if u.side else Vector2.UP
	var reach=BATTLE_HEIGHT*.5+RIM
	if opponent==null:
		# Stay in the game.attacker's lane and strike the far rail of the opposing row.
		contact=Vector2(start.x,FIGHT.end.y if u.side else FOE_FIGHT.position.y)
	else:
		contact=start.lerp(destination(opponent),.5)
	var travel=contact-start-strike_direction*reach
	await Strike.animate(self,travel,opponent==null)
	striker=null
	victim=null
	dirty=true

func draw_impact():
	if striker==null or impact_age>=IMPACT_TIME: return
	var t=impact_age/IMPACT_TIME
	var fade=1.0-t
	var light=Color("ffd478")
	var radius=1.0-fade*fade
	if victim==null:
		var span=Vector2(32+65*radius,0)
		draw_line(contact-span,contact+span,Color(light,fade*.38),12*fade,true)
		draw_line(contact-span,contact+span,Color(WHITE,fade),3,true)
	draw_circle(contact,37*fade,Color(WHITE,fade*fade*.77),true,-1,true)
	draw_arc(contact,8+75*radius,0,TAU,48,Color(light,fade*fade),3,true)
	for i in 20:
		var axis=Vector2.from_angle(i*2.39996+strike_direction.angle())
		var pos=contact+axis*(10+radius*(40+i%5*13))+Vector2.DOWN*24*t*t
		draw_line(pos,pos+axis*fade*(9+i%4*5),Color(WHITE if i%3==0 else light,fade),2.6*fade,true)
	var number_color=Color(WHITE,minf(1,fade*3))
	var offset=-strike_direction*(30+40*t) if victim==null else Vector2(44,(-1 if victim.side else 1)*(26+37*t))
	for i in (1 if victim==null else 2):
		var point=contact+offset*(1 if i==0 else -1)
		var amount=striker.power if i==0 else victim.power
		var number="−"+str(amount)
		var origin=point+Vector2(-60,10)
		draw_string_outline(ThemeDB.fallback_font,origin,number,HORIZONTAL_ALIGNMENT_CENTER,120,30,6,Color(INK,number_color.a))
		draw_string(ThemeDB.fallback_font,origin,number,HORIZONTAL_ALIGNMENT_CENTER,120,30,number_color)

func confirm():
	if busy: return
	dirty=true
	if game.ending:
		reset(game.demo)
		return
	if game.stack:
		game.resolve_stack()
		flash=1
		tell("Очередь разыграна")
		return
	var pairs=game.prepare_combat()
	if pairs:
		busy=true
		await get_tree().create_timer(.30).timeout
		for pair in pairs:
			await strike(pair[0],pair[1])
		# Keep lane indices stable even when an earlier pair was defeated.
		if game.units.any(func(u): return u.life<=0):
			await get_tree().create_timer(.24).timeout
		game.finish_combat()
		dirty=true
		await get_tree().create_timer(.36).timeout
		busy=false
		dirty=true
		if game.ending: return
	game.next_round()
	tell("Перетащите бойцов в зону блока" if game.defending else "Ваша атака")

func hovered_control(p):
	if p.distance_to(BUTTON)<66: return 1
	if p.distance_to(Vector2(1092,127))<50: return 2
	if p.distance_to(Vector2(188,673))<50: return 3
	return 0

func handle(e):
	if busy: return
	if e is InputEventKey and e.pressed and !e.echo:
		if e.keycode==KEY_R: reset(false)
		if e.keycode==KEY_D: reset(true)
		if e.keycode==KEY_ESCAPE: cancel()
		return
	if !(e is InputEventMouse): return
	var next=to_local(e.position)
	if e is InputEventMouseButton or hovered_control(pointer)!=hovered_control(next):
		dirty=true
	pointer=next
	var old_bench=bench_slot
	var old_fight=fight_slot
	update_slots()
	if old_bench!=bench_slot or old_fight!=fight_slot: dirty=true
	update_focus()
	if !(e is InputEventMouseButton): return
	if e.button_index==MOUSE_BUTTON_RIGHT and e.pressed:
		if drag!=null: cancel()
		elif hover>=0: inspect.emit(int(hand[hover].spell))
		elif focus!=null: inspect.emit(0)
		return
	if e.button_index!=MOUSE_BUTTON_LEFT: return
	if e.pressed:
		if pointer.distance_to(BUTTON)<66:
			cancel()
			confirm()
			return
		if game.ending: return
		if hover>=0:
			var c=hand[hover]
			if !c.spell and game.capacity_error()!="":
				reject(game.capacity_error())
				return
			drag=c
		elif focus!=null and focus.side==0:
			if focus.lane<0 and !can_enter(focus):
				reject("Все атакующие уже заблокированы" if game.defending else "Зона боя заполнена")
				return
			drag=focus
	else:
		if drag is Card: play(drag)
		elif drag is Dictionary: place(drag)
		drag=null
	update_slots()
	update_focus()


func txt(s,x,y,n=16,c=WHITE):
	draw_string(ThemeDB.fallback_font,Vector2(x-300,y+n*.34),str(s),HORIZONTAL_ALIGNMENT_CENTER,600,n,c)

func box(rect,fill,edge,r=8,w=1):
	var key=[fill,edge,r,w]
	if styles.has(key):
		draw_style_box(styles[key],rect)
		return
	var style=StyleBoxFlat.new()
	styles[key]=style
	style.bg_color=fill
	style.border_color=edge
	style.set_corner_radius_all(r)
	style.set_border_width_all(w)
	draw_style_box(style,rect)

func ring(p,r,fill,edge,w=2):
	draw_circle(p,r,fill,true,-1,true)
	draw_circle(p,r,edge,false,w,true)

func back(p,zoom,angle=0.0):
	draw_set_transform(p,angle,Vector2.ONE*zoom)
	box(Rect2(-50,-71,100,142),INK,GOLD,8,2)
	box(Rect2(-44,-65,88,130),Color("193348"),Color("887858"),5)
	for size in [36,27,15]:
		draw_polyline([Vector2(0,-size*1.45),Vector2(size,0),Vector2(0,size*1.45),Vector2(-size,0),Vector2(0,-size*1.45)],GOLD,1.4,true)
	ring(Vector2.ZERO,16,INK,GOLD)
	txt("S",0,0,21,GOLD)
	draw_set_transform(Vector2.ZERO)

func deck(side):
	var p=Vector2(1092,127) if side else Vector2(188,673)
	if game.decks[side]:
		for j in range(0,game.decks[side].size(),8): back(p+Vector2(j*.15,j*.20),.78)
	box(Rect2(p.x-18,p.y+39,36,26),INK,GOLD)
	txt(game.decks[side].size(),p.x,p.y+52,16)
	if pointer.distance_to(p)<50: txt("В колоде",p.x,p.y-71,14,GOLD)

func resources(side):
	var dir=-1 if side else 1
	var y=400+dir*100
	var color=ROSE if side else SKY
	var p=reputation_pos(side)
	if striker!=null and victim==null and side!=striker.side and impact_age<IMPACT_TIME:
		ring(p,52+impact_age*60,Color(ROSE,.4*(1-impact_age/IMPACT_TIME)),Color(ROSE,1-impact_age/IMPACT_TIME))
	ring(p,49,Color("122235"),color,2)
	ring(p,43,INK,EDGE,1)
	txt(game.hp[side],p.x,p.y,36,color)
	txt("РЕПУТАЦИЯ",111,y+dir*70,13,WHITE)
	txt("СОПЕРНИК" if side else "ВЫ",111,y+dir*91,12,color)
	var spend=0
	var saved=0
	if side==0 and drag is Card:
		saved=mini(game.reserve[0],drag.data.energy) if drag.spell else 0
		spend=drag.data.energy-saved
	txt(game.mana[side],1081,y,23,ROSE if spend>game.mana[side] else SKY)
	for i in 10:
		box(Rect2(1101+i*14,y-9,11,18),(GOLD if i>=game.mana[side]-spend else SKY) if i<game.mana[side] else INK,EDGE,3)
	for i in 3: ring(Vector2(1132+i*19,y+dir*27),6,(WHITE if i>=game.reserve[side]-saved else GOLD) if i<game.reserve[side] else INK,GOLD,1)
	txt("ЭНЕРГИЯ",1150,y+dir*50,12,WHITE)

func draw_stat_rail(rect,side,wide,power,life):
	var direction=-1 if side else 1
	var edge=rect.end.y if side else rect.position.y
	var y=edge+direction*13
	var width=lerpf(rect.size.x*.5,42,wide)
	var center=rect.get_center().x
	# One continuous backing, flush with the stat boxes on either side.
	var rail=Rect2(rect.position.x-1,y-14,rect.size.x+2,28)
	draw_rect(rail,Color("987348"))
	draw_rect(rail.grow(-1),GOLD,false,2)
	var stripe=edge+direction*5
	draw_line(Vector2(rail.position.x+2,stripe),Vector2(rail.end.x-2,stripe),Color("ceab71"),3)
	for i in 2:
		var x=center+(1 if i else -1)*width*.5
		var fill=Color("9f263e") if i else Color("bc6013")
		box(Rect2(x-width*.5,y-14,width,28),fill,GOLD,3,2)
		txt(life if i else power,x,y,21)

# One textured quad per active halo. The shader animates even on idle frames.
func draw_halos():
	for c in hand:
		if c.aura<=0: continue
		halos.draw_set_transform_matrix(c.transform)
		var kind=1.0 if c.spell else (.66 if c.data.factions.size()==2 else .33)
		halos.draw_texture_rect(white_pixel,Rect2(-220,-300,440,600),false,Color(1,1,kind,c.aura))
	halos.draw_set_transform_matrix(Transform2D.IDENTITY)
	for u in game.units:
		if u.aura<=0: continue
		var size=Vector2(card_width(u),unit_height(u))+Vector2.ONE*2*RIM
		var rect=Rect2(u.pos-size*.5,size).grow(16)
		halos.draw_texture_rect(white_pixel,rect,false,Color(size.x/255,size.y/255,0,u.aura))

func draw_defeated(u):
	var size=Vector2(card_width(u),unit_height(u))+Vector2.ONE*2*RIM
	var slot=Rect2(destination(u)-size*.5,size)
	var center=slot.get_center()
	var tint=Color(ROSE if u.side else SKY,.42)
	box(slot,Color("0b12219c"),tint,7)
	draw_dashed_line(slot.position+Vector2(9,9),slot.end-Vector2(9,9),Color(tint,.18),1,6)
	draw_dashed_line(slot.position+Vector2(size.x-9,9),slot.end-Vector2(size.x-9,9),Color(tint,.18),1,6)
	ring(center,19,INK,tint,1)
	for sign_x in [-1,1]:
		var axis=Vector2(8*sign_x,8)
		draw_line(center-axis,center+axis,Color("bfcadc"),3,true)

func draw_unit(u):
	var active=is_same(u,striker)
	var hit=is_same(u,victim)
	if u.life<=0 and (!(active or hit) or impact_age>.24):
		draw_defeated(u)
		return
	var p=u.pos
	if active: p+=strike_offset-recoil()
	if hit: p+=recoil()-strike_offset
	var w=card_width(u)
	var h=unit_height(u)
	var rect=Rect2(p.x-w*.5,p.y-h*.5,w,h)
	if (active or hit) and trail>.2:
		for i in [3,2,1]:
			var ghost=rect.grow(2)
			ghost.position-=(strike_direction if active else -strike_direction)*minf(33.0,strike_offset.length()*.22)*i
			draw_rect(ghost,Color(GOLD,trail*.09*(4-i)))
	var aimed=drag is Card and drag.spell and u.side==0
	box(rect.grow(3),INK,SKY if aimed else GOLD,5,2)
	var art=rect
	var inset=26.0-2*u.wide
	if !u.side: art.position.y+=inset
	art.size.y-=inset
	var size=portrait.get_size()
	var crop=art.size*minf(size.x/art.size.x,size.y/art.size.y)
	var origin=Vector2(clampf(size.x*.39-crop.x*.5,0,size.x-crop.x),0)
	draw_texture_rect_region(portrait,art,Rect2(origin,crop))
	draw_stat_rail(rect,u.side,u.wide,u.power,u.life)
	if u.mark or u.power>Card.DATA[0].attack:
		var sy=p.y+(-h*.5-3 if u.side else h*.5-6)
		box(Rect2(p.x-22,sy-9,44,18),INK,GOLD,6)
		txt(("◆" if u.mark else "")+(" ↑" if u.power>Card.DATA[0].attack else ""),p.x,sy,14,SKY)
	if (active or hit) and impact_age<.24:
		draw_rect(rect,Color(ROSE if hit else WHITE,.55*pow(1-impact_age/.24,2)))
	if flash>0: draw_rect(rect,Color(GOLD,flash*.36))

func placeholder(p,w,h):
	var rect=Rect2(p.x-w*.5-3,p.y-h*.5-3,w+6,h+6)
	box(rect.grow(4),Color(SKY,.08),Color(SKY,.24),10)
	box(rect,Color(SKY,.13),SKY,6,2)
	txt("+",p.x,p.y,36,SKY)
	for dy in [-1,1]:
		var marker=p+Vector2(0,dy*(h*.5+3))
		draw_line(marker-Vector2(15,0),marker+Vector2(15,0),SKY,3,true)

func _draw():

	for side in 2:
		var tint=ROSE if side else SKY
		var zone=FOE_BENCH if side else BENCH
		var battle=FOE_FIGHT if side else FIGHT
		box(zone,Color(tint,.065),EDGE,ZONE_RADIUS,2)
		box(battle,Color(tint,.035),Color(EDGE,.65),ZONE_RADIUS)
		if (side or bench_slot<0) and game.group(side).is_empty(): txt("С К А М Е Й К А",640,zone.get_center().y,14,Color(tint,.68))
		if (side or fight_slot<0) and game.group(side,true).is_empty():
			txt("Б Л О К" if side!=game.attacker() else "А Т А К А",640,battle.get_center().y,15,Color(tint,.61))
		deck(side)
		resources(side)
	for i in game.enemy_hand.size():
		var offset=i-(game.enemy_hand.size()-1)*.5
		var a=offset/maxf(1,game.enemy_hand.size()*.5)
		back(Vector2(640+offset*minf(73,588.0/maxi(1,game.enemy_hand.size()-1)),area.position.y-12-a*a*9),.81,-a*.068)
	draw_line(Vector2(area.position.x,400),Vector2(area.end.x,400),Color(GOLD,.55),2)
	box(Rect2(43,382,136,36),INK,GOLD,12)
	txt("Раунд "+str(game.turn),111,400,17,GOLD)
	if game.stack:
		for i in game.stack.size():
			var p=Vector2(640+(i-(game.stack.size()-1)*.5)*57,400)
			draw_line(p,game.stack[i].pos,GOLD,2,true)
			ring(p,24,INK,GOLD)

			txt("+3",p.x,p.y,18,SKY)
	else:
		var s="Бой" if striker!=null else hint if timeout>0 else ("Атака соперника" if game.defending else "Ваша инициатива")
		box(Rect2(410,384,460,32),Color("101e30"),EDGE,14)
		txt(s,640,400,15,GOLD)
	if bench_slot>=0: placeholder(Vector2(bench_x(bench_slot,game.group(0).size()+1),BENCH.get_center().y),95,BENCH_HEIGHT)
	if fight_slot>=0: placeholder(Vector2(lane_x(fight_slot),FIGHT.get_center().y),spacing(lane_count())-12,BATTLE_HEIGHT)
	for u in game.units:
		if !is_same(u,drag) and !is_same(u,striker): draw_unit(u)
	if drag is Dictionary: draw_unit(drag)
	if striker!=null: draw_unit(striker)
	draw_impact()
	box(Rect2(18,14,162,39),INK,GOLD)
	txt("←   Галерея",99,33,17,GOLD)
	txt("R   Новая игра",1184,area.end.y-55,15,WHITE)
	txt("D   Демо",1184,area.end.y-31,15,GOLD)
	txt("S I F T   /   D I K",1179,36,17,GOLD)
	ring(BUTTON,69,INK,GOLD)
	ring(BUTTON,62,Color("206184") if pointer.distance_to(BUTTON)<66 else Color("154162"),SKY)
	txt("…" if busy else action(),BUTTON.x,BUTTON.y,18)
	if game.ending:
		box(Rect2(430,348,420,104),INK,GOLD)
		txt(game.ending,640,400,34,GOLD)
