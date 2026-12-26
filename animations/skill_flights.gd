extends Node2D

# Время на посадку бойца, полёт и вспышку в точке попадания.
const LAUNCH=.13
const HIT=.55
const END=.82
const HEAL_END=1.21
const MINT=Color("59ffb4")
const Fonts=preload("res://ui/fonts.gd")
enum Kind { ENERGY, MARK, HEAL, BOOST, DAMAGE, DELAY }
const SPLIT=HIT-.14
const BOOST_END=HIT+.60
const STAT_COLORS=[Color("ffcc58"),Color("ff8caa")]
const GOLD=Color("ffc452")
const CYAN=Color("69f6ff")
const PURPLE=Color("af54ff")
const LIME=Color("b6e35a")
const Skills=preload("res://ui/cards/skills.gd")
const SHIELD=preload("res://art/skills/barrier.webp")
const HOOK=preload("res://art/skills/vulnerable.webp")
@onready var field=get_parent()
signal damage_arrived
const RED=Color("ff213d")
const IMPACT_END=.95
const SHAKE=.36
const BLAST=.62
const TRAIL_STEPS=22
# Обычный слой рисует огонь поверх поля, числа остаются выше него.
var fire=Node2D.new()
var styles=preload("res://animations/hit_styles.gd").new()
var impacts=[]
var active=[]
# Розыгрыш показываем по шагам: посадка бойца, затем его эффекты по одному.
# Модель уже всё посчитала, поэтому задержка есть только на экране.
const LANDING=.34
const STEP=HIT+.15
const FETCH=.60
const SPELL_FETCH=.75
# Созданная карта появляется на месте погибшего бойца, задерживается и уходит в руку.
const CREATE_WAIT=.25
const CREATE=1.15
const RISE=.55
var landed_unit=null
var queue_time=0.0
var fetches=[]
var lights=Node2D.new()

func _ready():
	z_index=12
	lights.material=ShaderMaterial.new()
	lights.material.shader=preload("res://shaders/flight_glow.gdshader")
	lights.draw.connect(draw_lights)
	lights.show_behind_parent=true
	add_child(lights)
	fire.material=ShaderMaterial.new()
	fire.material.shader=preload("res://shaders/damage.gdshader")
	fire.draw.connect(draw_fire)
	fire.show_behind_parent=true
	add_child(fire)
	add_child(styles)

func landing(unit):
	landed_unit=unit

# Возвращает задержку до начала шага. Ждут только эффекты только что вышедшего бойца.
func take_turn(source,duration):
	if !is_same(source,landed_unit): return 0.0
	var wait=maxf(queue_time,LANDING)
	queue_time=wait+duration
	return wait

func fetch(source):
	fetches.append({"side":source.side,"card":null if source.side else field.hand.back(),
		"source":source,"wait":fetch_wait(source),"age":0.0})
	field.dirty=true

# Заклинание сначала усиливает бойцов, затем карты выходят из колоды по одной.
func fetch_wait(source):
	if !source.has("speed"): return take_turn(source,FETCH)
	var earlier=fetches.filter(func(f): return is_same(f.get("source"),source)).size()
	return maxf(SPELL_FETCH,field.deck_boost.hold(source))+earlier*FETCH+field.hand_burn.from_source(source)*field.hand_burn.GONE

# Лишняя карта выходит из колоды в той же очереди, но занимает больше времени.
func burn_wait(source):
	return fetch_wait(source) if source.has("speed") else take_turn(source,field.hand_burn.GONE)

func create(source):
	var card=null if source.side else field.hand.back()
	if card!=null: card.hide()
	fetches.append({"side":source.side,"card":card,"from":field.unit_center(source),"wait":CREATE_WAIT,"age":0.0})
	field.dirty=true

func creating():
	return fetches.any(func(f): return f.has("from")) or field.hand_burn.creating()

# Карта ещё в колоде или не создана: в руке для неё пока нет места.
func undrawn(card):
	return fetches.any(func(f): return f.wait>0 and is_same(f.card,card))

func undrawn_count(side):
	return fetches.filter(func(f): return f.wait>0 and f.side==side).size()

# Созданные карты не меняют число карт в колоде.
func leaving_deck(side):
	return fetches.filter(func(f): return f.wait>0 and f.side==side and !f.has("from")).size()+field.hand_burn.leaving_deck(side)

func in_flight(side):
	return fetches.filter(func(f): return f.wait<=0 and f.side==side)

func fetch_of(card):
	for f in fetches:
		if f.wait<=0 and is_same(f.card,card): return f
	return null

func fetch_time(f):
	return CREATE if f.has("from") else FETCH

# Доля пути в руку: из колоды или от погибшего бойца.
func fetch_progress(f):
	return smoothstep(RISE if f.has("from") else 0.0,fetch_time(f),f.age)

func fetch_pos(f,dest):
	var t=fetch_progress(f)
	return f.from.lerp(dest,t) if f.has("from") else field.RoundIntro.draw_path(f.side,dest,t)

# Созданная карта сначала вырастает, чтобы игрок успел её узнать.
func fetch_zoom(f,zoom):
	var start=.52*smoothstep(0,RISE*.6,f.age) if f.has("from") else .23
	return lerpf(start,zoom,fetch_progress(f))

func advance_queue(delta):
	landed_unit=null
	queue_time=maxf(0,queue_time-delta)
	for f in fetches:
		if f.wait>0: f.wait-=delta
		else:
			# Созданная карта появляется на поле, а не из колоды.
			if f.age==0 and !f.has("from"): field.sounds.draw_card(f.side)
			f.age+=delta
	if fetches:
		fetches=fetches.filter(func(f): return f.age<fetch_time(f))
		field.dirty=true

func clear_queue():
	landed_unit=null
	queue_time=0.0
	fetches.clear()

func refresh_lights():
	lights.queue_redraw()
	fire.queue_redraw()
	styles.queue_redraw()

func launch(kind,source,details):
	field.dirty=true
	var spell=source.has("speed")
	var start=field.spells.flight_origin(source) if spell else source.pos
	var from_queue=spell and source.speed!="Взрывное"
	active.append({"kind":kind,"source":source,"wait":take_turn(source,STEP),"age":LAUNCH if from_queue else 0.0,
		"duration_scale":field.PRESENTATION_DURATION_SCALE if from_queue else 1.0,
		"start":start}.merged(details))

# Игровую цель не меняем до контакта. Карта может быть бойцом или заклинанием.
func damage(source,victim,origin):
	z_index=field.spells.z_index+1
	var style=field.game.card_data(source.kind).get("hit_style","")
	launch(Kind.DAMAGE,source,{"victim":victim,"style":style})
	var flight=active.back()
	flight.start=origin
	if style!="":
		flight.age=LAUNCH
		flight.duration_scale=styles.PACE[style]

func impact(target,amount):
	var p=field.reputation_pos(target) if target is int else field.unit_center(target)
	impacts.append({"target":target,"amount":amount,"pos":p,"age":0.0,"seed":randf(),
		"style":styles.fresh_style(target)})
	field.dirty=true
	queue_redraw()
	refresh_lights()

func shake(target):
	var push=styles.push(target)
	if push!=Vector2.ZERO: return push
	for h in impacts:
		if is_same(h.target,target) and h.age<SHAKE:
			var t=h.age/SHAKE
			return Vector2(sin(34*t),sin(21*t)*.5)*(6+mini(h.amount,5)*1.4)*pow(1-t,2)
	return Vector2.ZERO

func boost(source,target,bonus,barrier,had_barrier):
	# Щит и прибавки одного заклинания летят к цели вместе.
	launch(Kind.BOOST,source,{"target":target,"bonus":bonus,"turn":field.game.turn,
		"barrier":barrier,"hide_barrier":barrier and !had_barrier})
	if is_same(source,target): active.back().age=SPLIT

func begin_round():
	z_index=12
	# Боец погиб при смене раунда: созданная им карта появится после раздачи.
	var made=fetches.filter(func(f): return f.has("from") and f.wait>0)
	clear_queue()
	fetches=made
	if made: queue_time=CREATE_WAIT+CREATE
	impacts.clear()
	styles.clear()
	# Джози уже сработала в модели. Покажем её усиление после раздачи.
	active=active.filter(func(f): return f.kind==Kind.BOOST and f.turn==field.game.turn)
	for f in active: f.wait=0.0
	queue_redraw()
	refresh_lights()

func visible_barrier(unit):
	if !unit.barrier: return false
	for f in active:
		if f.kind==Kind.BOOST and f.hide_barrier and f.age<HIT and is_same(f.target,unit):
			return false
	return true

func visible_stats(unit,stats):
	for f in active:
		if f.kind==Kind.BOOST and f.age<HIT and is_same(unit,f.target):
			stats-=f.bonus
	return stats

func attune(source,previous):
	launch(Kind.ENERGY,source,{"slot":mini(previous,2),"full":previous==3})

func mark(source,target,already_present):
	launch(Kind.MARK,source,{"target":target,"hide_mark":!already_present})

# Отсчёт летит на цель и появляется в момент попадания.
func delayed(source,target,effect):
	launch(Kind.DELAY,source,{"target":target,"effect":effect})

func pending_delay(effect):
	return active.any(func(f): return f.kind==Kind.DELAY and f.age<HIT and is_same(f.effect,effect))

func heal(source,amount,previous_display):
	launch(Kind.HEAL,source,{"amount":amount,"previous":previous_display})

func visible_reputation(side,current):
	for f in active:
		if f.kind==Kind.HEAL and f.source.side==side and f.age<HIT:
			return f.previous
	return current

func charging_spell():
	for f in active:
		if f.kind!=Kind.DAMAGE and f.age<LAUNCH and f.source.has("speed"): return f
	return null

func has_effects_from(source):
	return (active+fetches).any(func(f): return is_same(f.get("source"),source)) or field.deck_boost.running(source) or field.hand_burn.running(source)

func clear():
	z_index=12
	clear_queue()
	impacts.clear()
	styles.clear()
	active.clear()
	queue_redraw()
	refresh_lights()

func visible_reserve(side,amount):
	for f in active:
		if f.kind==Kind.ENERGY and f.source.side==side and f.age<HIT and !f.full:
			amount=mini(amount,f.slot)
	return amount

func pending_mark(unit):
	for f in active:
		if f.kind==Kind.MARK and is_same(f.target,unit) and f.hide_mark and f.age<HIT: return true
	return false

func advance(delta):
	# Во время смены раунда живут только числа отложенного урона.
	if !field.intro:
		if styles.hold(delta): return
		styles.advance(delta)
		advance_queue(delta)
	if impacts:
		for h in impacts: h.age+=delta
		impacts=impacts.filter(func(h): return h.age<IMPACT_END)
		queue_redraw()
		refresh_lights()
		field.dirty=true
	if field.intro or !active: return
	if field.game.ending:
		active=active.filter(func(f): return is_same(f.source,field.spells.resolving_spell))
		queue_redraw()
		refresh_lights()
		field.dirty=true
		if !active: return
	var landed=false
	for i in range(active.size()-1,-1,-1):
		var f=active[i]
		if f.has("target") and (f.target.life<=0 or !field.game.units.any(func(u): return is_same(u,f.target))):
			active.remove_at(i)
			field.dirty=true
			continue
		if f.wait>0:
			f.wait-=delta
			continue
		var age_step=delta/f.duration_scale
		if f.age<LAUNCH:
			if f.kind==Kind.DAMAGE and f.source.has("speed"):
				f.start=field.spells.damage_origin(f.source)
			elif !f.source.has("speed"):
				f.start=field.unit_center(f.source)
			elif f.age+age_step>=LAUNCH: field.dirty=true
		if f.age<HIT and f.age+age_step>=HIT: field.dirty=true
		f.age+=age_step
		# В записи волны есть и сбор энергии, и удар, поэтому она стартует до попадания.
		if f.get("style")==styles.SHOCKWAVE and !f.has("sounded") and (f.age-LAUNCH)*f.duration_scale>=styles.SHOCK_SOUND_DELAY:
			f.sounded=true
			field.sounds.play("shockwave")
		var lifetime=HIT if f.kind==Kind.DAMAGE else END
		if f.kind==Kind.HEAL: lifetime=HEAL_END
		if f.kind==Kind.BOOST: lifetime=BOOST_END
		if f.age>=lifetime:
			if f.kind==Kind.DAMAGE:
				landed=true
				if f.style!="": styles.land(f)
			active.remove_at(i)
	if landed:
		if !active.any(func(f): return f.kind==Kind.DAMAGE): z_index=12
		damage_arrived.emit()
	queue_redraw()
	refresh_lights()

func endpoint(f):
	if f.kind==Kind.DAMAGE:
		if f.victim==null: return f.start
		if f.victim is int: return field.reputation_pos(f.victim)
		return field.unit_center(f.victim)
	if f.kind==Kind.HEAL: return field.reputation_pos(f.source.side)
	if f.kind==Kind.MARK: return field.mark_point(f.target)
	if f.kind==Kind.DELAY: return field.countdown_point(f.target)
	if f.has("target"): return field.unit_center(f.target)
	return field.reserve_center(f.source.side,f.slot)

func path_point(f,t):
	if f.get("style","")!="": return styles.point(f,t)
	var a=f.start
	var b=endpoint(f)
	var diff=b-a
	if f.kind==Kind.ENERGY:
		var sign_y=1 if f.source.side==0 else -1
		return a.bezier_interpolate(a+Vector2(diff.x*.45,30*sign_y),b+Vector2(-128,66*sign_y),b,t)
	if f.kind==Kind.HEAL:
		var direction=1 if f.source.side==0 else -1
		var lift=95 if f.source.has("speed") else -125
		var control=a+Vector2(diff.x*.35,direction*lift)
		return a.bezier_interpolate(control,b+Vector2(138,direction*36),b,t)
	if f.kind==Kind.BOOST:
		var rise=Vector2(0,1 if f.target.side else -1)*minf(diff.length()*.45,96)
		return a.bezier_interpolate(a+diff*.28+rise,b-diff*.28+rise,b,t)
	var bend=diff.orthogonal().normalized()*minf(diff.length()*.23,112)
	if f.kind==Kind.DAMAGE:
		bend=diff.orthogonal().normalized()*clampf(diff.length()*.23,59,112)
	return a.bezier_interpolate(a+diff*.33+bend,b-diff*.27+bend*.35,b,t)

func progress(f):
	var arrival=SPLIT if f.kind==Kind.BOOST else HIT
	var t=clampf((f.age-LAUNCH)/(arrival-LAUNCH),0,1)
	if f.get("style","")!="": return styles.progress(f,t)
	return t*t*(2.0-t)

func glow(p,r,tint,opacity):
	lights.draw_texture_rect(field.white_pixel,Rect2(p-Vector2.ONE*r,Vector2.ONE*r*2),false,Color(tint,opacity))

# Лента повторяет изгиб полёта, поэтому пламя не рвётся на поворотах.
func draw_trail(f,t):
	var span=minf(t,.40)
	if span<=.004: return
	var charge=smoothstep(0,.12,t)
	var last=[]
	for i in TRAIL_STEPS+1:
		var u=float(i)/TRAIL_STEPS
		var p=path_point(f,t-span*u)
		var ahead=path_point(f,minf(1,t-span*u+.012))
		var behind=path_point(f,maxf(0,t-span*u-.012))
		var n=(ahead-behind).normalized().orthogonal()*lerpf(30,16,u)*charge
		if last:
			var color=Color(0,0,0,charge)
			fire.draw_primitive(PackedVector2Array([last[0],p+n,p-n,last[1]]),PackedColorArray([color,color,color,color]),
				PackedVector2Array([Vector2(last[2],0),Vector2(u,0),Vector2(u,1),Vector2(last[2],1)]),field.white_pixel)
		last=[p+n,p-n,u]

func draw_fire():
	for f in ([] if field.intro else active):
		if f.kind!=Kind.DAMAGE or f.style!="" or f.age>=HIT: continue
		var t=progress(f)
		if f.age>=LAUNCH: draw_trail(f,t)
		var p=path_point(f,t)
		var r=34*smoothstep(0,LAUNCH,f.age)
		fire.draw_texture_rect(field.white_pixel,Rect2(p-Vector2.ONE*r,Vector2.ONE*r*2),false,Color(.5,0,0,1))
	for h in impacts:
		if h.age>=BLAST or h.style!="": continue
		var r=104+mini(h.amount,5)*9
		fire.draw_texture_rect(field.white_pixel,Rect2(h.pos-Vector2.ONE*r,Vector2.ONE*r*2),false,Color(1,h.age/BLAST,h.seed,1))

func draw_lights():
	for h in impacts:
		if h.age<.42: glow(h.pos,150+mini(h.amount,5)*8,RED if h.style=="" else Color("a9d4ff") if h.style==styles.SNOWBALL else Color("ffe6bd"),(.85 if h.style=="" else .5 if h.style==styles.SNOWBALL else .22)*pow(1-h.age/.42,2))
	for f in ([] if field.intro else active):
		if f.wait>0: continue
		var t=progress(f)
		if f.kind==Kind.BOOST and f.age>=SPLIT:
			if f.barrier and f.target.barrier:
				glow(endpoint(f),77,GOLD,.6*(1.0-smoothstep(SPLIT,HIT+.2,f.age)))
			for i in 2:
				if f.bonus[i]<=0: continue
				var cell=field.unit_stat_cell(f.target,i)
				var p=endpoint(f).lerp(cell.get_center(),smoothstep(SPLIT,HIT,f.age))
				glow(p,32,STAT_COLORS[i],.62*(1.0-smoothstep(HIT,BOOST_END,f.age)))
			continue
		var tint=RED if f.kind==Kind.DAMAGE else GOLD
		if f.kind==Kind.ENERGY: tint=CYAN.lerp(GOLD,t)
		if f.kind==Kind.MARK: tint=PURPLE
		if f.kind==Kind.HEAL: tint=MINT
		if f.kind==Kind.DELAY: tint=LIME
		if f.kind==Kind.DAMAGE:
			if f.age<HIT and f.style=="": glow(path_point(f,t),74,tint,.6*smoothstep(0,LAUNCH,f.age))
			continue
		if f.age<HIT:
			glow(path_point(f,t),42,tint,smoothstep(0,LAUNCH,f.age))
			for i in range(1,9):
				if t<i*.021: break
				glow(path_point(f,t-i*.021),24,tint,.35*(1-i/9.0))
		elif f.kind==Kind.HEAL:
			var fade=1.0-(f.age-HIT)/(HEAL_END-HIT)
			glow(endpoint(f),105,MINT,fade*.52)
		else:
			var fade=1.0-(f.age-HIT)/(END-HIT)
			glow(endpoint(f),46 if f.kind==Kind.MARK else 32,tint,fade)

func _draw():
	if field.intro:
		for h in impacts: draw_damage(h)
		return
	var labels=[0,0]
	for i_flight in range(active.size()-1,-1,-1):
		var f=active[i_flight]
		if f.wait>0: continue
		var t=progress(f)
		var p=path_point(f,t)
		var energy=f.kind==Kind.ENERGY
		var tint=RED if f.kind==Kind.DAMAGE else GOLD
		if f.kind==Kind.HEAL: tint=MINT
		if f.kind==Kind.MARK: tint=PURPLE
		if f.kind==Kind.DELAY: tint=LIME
		if f.kind==Kind.BOOST and f.age>=SPLIT:
			if f.barrier and f.target.barrier: draw_barrier(f,p)
			draw_boost(f,p,i_flight)
			continue
		if f.age<LAUNCH:
			var charge=f.age/LAUNCH
			draw_arc(p,24-17*charge,0,TAU,40,Color(CYAN if energy else tint,charge),2,true)
			if f.kind==Kind.MARK: draw_emblem(p,EMBLEM*charge)
			continue
		# После попадания хвост втягивается в цель.
		if f.kind==Kind.DAMAGE: continue
		var impact=maxf(0,(f.age-HIT)/(END-HIT))
		var length=minf(t,.24)*maxf(0,1-impact*3)
		var prev=p
		for i in range(1,21):
			if length<=0: break
			var w=1-i/21.0
			var q=path_point(f,t-length*i/20.0)
			draw_line(prev,q,Color(tint,w*.86),6*w,true)
			draw_line(prev,q,Color(Color.WHITE,w*.86),2*w,true)
			if i%3==0:
				draw_circle(q+Vector2.from_angle(i*2.4+t*4)*12*(1-w),1.7*w,Color(tint,w))
			prev=q
		if f.age<HIT:
			if f.kind==Kind.BOOST and f.barrier:
				draw_circle(p,16,Color("38250e"),true,-1,true)
				draw_arc(p,16,0,TAU,40,GOLD,1.6,true)
				draw_texture_rect(SHIELD,Rect2(p-Vector2.ONE*13,Vector2.ONE*26),false)
			elif f.kind==Kind.BOOST:
				draw_circle(p,13,Color("522e0d"),true,-1,true)
				draw_arc(p,13,0,TAU,40,GOLD,1.5,true)
				for offset in [-3,3]:
					var tip=p+Vector2(0,offset-3)
					draw_polyline([tip+Vector2(-7,5),tip,tip+Vector2(7,5)],Color("fff4ac"),3,true)
			elif f.kind==Kind.HEAL:
				draw_circle(p,11,Color("0a4c44"),true,-1,true)
				draw_arc(p,11,0,TAU,40,GOLD,1.6,true)
				for axis in [Vector2.RIGHT,Vector2.DOWN]:
					draw_line(p-axis*7,p+axis*7,Color("c2ffe0"),4,true)
			elif f.kind==Kind.DELAY:
				Skills.draw_countdown(self,p,11.0,f.effect.turns,false)
			elif energy:
				draw_circle(p,7,CYAN.lerp(GOLD,t),true,-1,true)
				draw_circle(p,4,Color.WHITE,true,-1,true)
				for i in 4:
					draw_line(p,p+Vector2.from_angle(i*PI*.5+t*PI)*12,Color.WHITE,1.6,true)
			else:
				draw_emblem(p,lerpf(EMBLEM,19,smoothstep(.72,1,t)))
			continue
		if f.kind==Kind.HEAL:
			heal_impact(p,f.amount,(f.age-HIT)/(HEAL_END-HIT),labels[f.source.side])
			labels[f.source.side]+=1
			continue
		var fade=1-impact
		if f.kind==Kind.MARK:
			# Эмблема уже в плашке, вокруг неё расходится короткий отклик.
			draw_emblem(p,19+26*(1-fade*fade),fade*.6)
			draw_arc(p,12+impact*20,0,TAU,48,Color(tint,fade),2*fade,true)
			continue
		var radius=6 if energy else 13
		draw_arc(p,radius+impact*(13 if energy else 44),0,TAU,64,Color(tint,fade),2*fade,true)
		if energy and f.full: continue
		for i in (8 if energy else 4):
			var ray=Vector2.from_angle(i*TAU/8+.2) if energy else Vector2.from_angle(i*PI*.5+PI*.25)
			var tip=p+ray*(radius+(1-fade*fade)*(16 if energy else 63))
			draw_line(tip-ray*fade*12,tip,Color(tint,fade),3*fade,true)
			draw_circle(tip,2*fade,Color(Color.WHITE,fade))

	for h in impacts: draw_damage(h)

const EMBLEM=44.0

func draw_emblem(p,size,opacity=1.0):
	# Тёмная подложка отделяет эмблему от яркого портрета.
	draw_circle(p,size*.5,Color("1a0b2b",.9*opacity),true,-1,true)
	draw_arc(p,size*.5,0,TAU,40,Color(PURPLE,opacity),1.4,true)
	draw_texture_rect(HOOK,Rect2(p-Vector2.ONE*size*.41,Vector2.ONE*size*.82),false,Color(1,1,1,opacity))

func draw_damage(h):
	var t=h.age/IMPACT_END
	var p=h.pos
	# Удалённый из модели боец на мгновение остаётся в точке попадания.
	if h.get("ghost",true) and field.crumble.find(h.target)==null and h.target is Dictionary and h.target.life<=0 and h.age<.32 and !field.game.units.any(func(u): return is_same(u,h.target)):
		var u=h.target
		var size=Vector2(field.card_width(u),field.unit_height(u))
		var fade_out=smoothstep(0,.32,h.age)
		var rect=Rect2(p-size*.5+Vector2.DOWN*fade_out*16,size).grow(-fade_out*11)
		draw_texture_rect_region(field.portraits[u.card_id],rect,field.portrait_crop(u,size),Color(1,.46,.48,1-fade_out))
		draw_rect(rect,Color(RED,1-fade_out),false,2,true)
	if h.style in ["",styles.SHOCKWAVE]:
		draw_wound(h,p)
		draw_shards(h,p)
	if field.prediction!=null: return
	# Число резко вырастает, держится и поднимается вместе с затуханием.
	var alpha=1.0-smoothstep(.72,1.0,t)
	var pop=1.0+.75*pow(1.0-smoothstep(0,.16,h.age),2)
	var center=p+(Vector2(76,-4) if h.target is int else Vector2(field.card_width(h.target)*.5-3,-10))-Vector2(0,24*smoothstep(.35,1.0,t)+34*h.get("row",0))
	var number="−"+str(h.amount)
	var size=38+mini(h.amount,6)*2
	var width=160.0
	draw_set_transform(center,0,Vector2.ONE*pop)
	var origin=Vector2(-width*.5,size*.35)
	draw_string_outline(Fonts.display,origin,number,HORIZONTAL_ALIGNMENT_CENTER,width,size,13,Color(Color("2a0209"),alpha))
	draw_string_outline(Fonts.display,origin,number,HORIZONTAL_ALIGNMENT_CENTER,width,size,5,Color(Color("ff3a48"),alpha))
	draw_string(Fonts.display,origin,number,HORIZONTAL_ALIGNMENT_CENTER,width,size,Color(Color("fff0df"),alpha))
	draw_set_transform(Vector2.ZERO)

# Трещины расходятся от места попадания и не выходят за портрет.
func draw_wound(h,p):
	if h.target is Dictionary and h.target.life<=0 and h.age>=.32: return
	var center=field.reputation_pos(h.target)+shake(h.target) if h.target is int else field.unit_center(h.target)
	var half=Vector2(33,33) if h.target is int else Vector2(field.card_width(h.target),field.unit_height(h.target))*.5-Vector2.ONE*5
	var grow=1.0-pow(1.0-clampf(h.age/.11,0,1),2)
	var fade=1.0-smoothstep(.34,.80,h.age)
	if fade<=0: return
	var flash=1.0-smoothstep(0,.20,h.age)
	if flash>0 and h.target is Dictionary: draw_rect(Rect2(center-half,half*2),Color(1,.25,.2,.42*flash))
	for i in 7:
		var angle=TAU*(i+h.seed)/7.0+.5*sin(i*5.1+h.seed*9)
		var points=PackedVector2Array([center])
		var last=center
		for j in range(1,5):
			var bend=.42*sin(i*12.7+j*4.3+h.seed*31)
			last+=Vector2.from_angle(angle+bend)*(8+3*sin(i*3.3+j))*grow*(1.0+.1*mini(h.amount,5))
			points.append(center+(last-center).clamp(-half,half))
		var ember=Color(Color("ffd9a8").lerp(RED,smoothstep(.05,.45,h.age)),fade)
		for j in points.size()-1:
			var taper=1.0-j/4.0
			draw_line(points[j],points[j+1],Color(Color("22030a"),.8*fade),1.2+3.0*taper,true)
			draw_line(points[j],points[j+1],ember,.5+1.5*taper,true)

# Осколки летят по дуге вниз, крупные крутятся медленнее.
func draw_shards(h,p):
	var t=h.age/.72
	if t>=1: return
	var out=1-pow(1-t,3)
	for i in 16+mini(h.amount,5)*2:
		var kick=fposmod(sin(i*78.233+h.seed*17)*437.58,1.0)
		var direction=Vector2.from_angle(i*2.39996+h.seed*TAU)
		var pos=p+direction*(10+out*(42+78*kick))+Vector2(0,68*t*t)
		var size=(2.5+5*kick)*(1-t)
		if size<.4: continue
		var spin=Vector2.from_angle(direction.angle()+t*(9-6*kick))*size
		var side=spin.orthogonal()*.45
		var tint=Color("ffe2bd").lerp(RED,minf(1,t*1.8+.25*kick))
		draw_primitive(PackedVector2Array([pos+spin*1.5,pos+side,pos-spin,pos-side]),
			PackedColorArray([tint,tint,Color(tint.darkened(.4)),tint]),PackedVector2Array())

func heal_impact(p,amount,t,row):
	var fade=1.0-smoothstep(.42,1.0,t)
	var wave=1.0-(1.0-t)*(1.0-t)
	draw_arc(p,49,0,TAU,96,Color(MINT,fade),3,true)
	draw_arc(p,49+wave*17,0,TAU,96,Color(MINT,fade*.7),1.8,true)
	for i in 12:
		var dir=Vector2.from_angle((i+.5)*TAU/12)
		var tip=p+dir*(49+wave*(13+7*(i%2)))
		draw_line(tip-dir*6*fade,tip,Color(GOLD,fade),2,true)
	if field.prediction!=null: return
	var pos=p+Vector2(64,5-wave*26-row*28)
	var label="+"+str(amount)
	draw_string_outline(Fonts.display,pos,label,HORIZONTAL_ALIGNMENT_LEFT,-1,26,6,Color(Color("071529"),fade))
	draw_string(Fonts.display,pos,label,HORIZONTAL_ALIGNMENT_LEFT,-1,26,Color(MINT,fade))

func draw_barrier(f,center):
	if f.age>=HIT+.25: return
	var open=smoothstep(SPLIT,HIT,f.age)
	var fade=1.0-smoothstep(HIT,HIT+.25,f.age)
	var size=Vector2(field.card_width(f.target),field.unit_height(f.target))
	var half=size*.5+Vector2.ONE*field.RIM
	var scale_xy=Vector2.ONE*15+(half-Vector2.ONE*15)*open
	# Силуэт герба расправляется по углам рамки, оставляя портрет видимым.
	var width=scale_xy.x
	var height=scale_xy.y
	var bevel=lerpf(width*.33,6,open)
	var points=PackedVector2Array()
	for side in [-1,1]:
		points.clear()
		for offset in [Vector2(0,-height),Vector2(width-bevel,-height+4*(1-open)),
				Vector2(width,-height+bevel),Vector2(width,height-bevel),
				Vector2(width-bevel,height-5*(1-open)),Vector2(0,height)]:
			points.append(center+Vector2(side*offset.x,offset.y))
		draw_polyline(points,Color(GOLD,.42*fade),6,true)
		draw_polyline(points,Color(Color("fff3ba"),fade),2,true)
		for edge in [-1,1]:
			var tip=center+Vector2(side*(width-bevel*.5),edge*(height-bevel*.5))
			for axis in [Vector2.RIGHT,Vector2.UP]:
				draw_line(tip-axis*7*fade,tip+axis*7*fade,Color(Color.WHITE,fade),1.7,true)

func draw_boost(f,center,index):
	var split=smoothstep(SPLIT,HIT,f.age)
	var t=clampf((f.age-HIT)/(BOOST_END-HIT),0,1)
	var fade=1.0-smoothstep(.45,1,t)
	for i in 2:
		if f.bonus[i]<=0: continue
		var cell=field.unit_stat_cell(f.target,i)
		var dest=cell.get_center()
		var tint=STAT_COLORS[i]
		if f.age<HIT:
			var head=center.lerp(dest,split)
			var tail=center.lerp(dest,split*split*.7)
			draw_line(tail,head,tint,5,true)
			draw_line(tail,head,Color.WHITE,2,true)
			draw_circle(head,4,Color.WHITE,true,-1,true)
			continue
		draw_rect(cell.grow(-1),Color(tint,.25*fade))
		draw_rect(cell.grow(-1),Color(tint,fade),false,2,true)
		if field.prediction!=null: continue
		# Одновременные прибавки к одному числу показываем отдельными строками.
		var row=0
		for j in range(index+1,active.size()):
			var other=active[j]
			if other.kind==Kind.BOOST and other.age>=HIT and is_same(other.target,f.target) and other.bonus[i]>0:
				row+=1
		var y=(1 if f.target.side else -1)*(25+14*t+row*23)
		var pos=dest+Vector2(-cell.size.x*.5,y+7)
		var label="+"+str(f.bonus[i])
		draw_string_outline(Fonts.display,pos,label,HORIZONTAL_ALIGNMENT_CENTER,cell.size.x,21,5,Color(Color("100b19"),fade))
		draw_string(Fonts.display,pos,label,HORIZONTAL_ALIGNMENT_CENTER,cell.size.x,21,Color(tint,fade))
