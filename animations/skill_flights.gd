extends Node2D

# Время на посадку бойца, полёт и вспышку в точке попадания.
const Crystal=preload("res://animations/attune_crystal.gd")
const Coin=preload("res://animations/reputation_coin.gd")
const LAUNCH=.13
const HIT=.55
const END=.82
const Fonts=preload("res://ui/fonts.gd")
enum Kind { ENERGY, MARK, HEAL, BOOST, DAMAGE, DELAY }
# Снаряды урона рисует hit_styles.gd, Эзотерику — attune_crystal.gd, Репутацию — reputation_coin.gd.
const DRAWN_APART=[Kind.DAMAGE,Kind.ENERGY,Kind.HEAL]
# Самый яркий звон записи приходится на 0,375 с и совпадает с заполнением ячейки.
const ATTUNE_SOUND=Crystal.HIT-.375
const SPLIT=HIT-.14
# Секунды самих записей. Прибавка: лучи стартуют со звуком, число меняется на ударе, на звоне — второй отклик.
# Снятие: заряд уходит из ячейки толчками, число меняется на самом громком.
const RISE_HIT=.24
const RISE_ECHO=.68
const FALL_HIT=.48
const RISE_TAIL=.85
const FALL_TAIL=.55
# Пауза перед снятием усиления в конце раунда, чтобы прежние числа успели заметить.
const FADE_WAIT=.35
const STAT_COLORS=[Color("ffcc58"),Color("ff8caa")]
const GOLD=Color("ffc452")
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
# Слой взрывов ударов лежит поверх поля, числа остаются выше него.
var fire=Node2D.new()
var styles=preload("res://animations/hit_styles.gd").new()
var crystal=Crystal.new()
var coin=Coin.new()
var impacts=[]
var active=[]
# Розыгрыш показываем по шагам: посадка бойца, затем его эффекты по одному.
# Модель уже всё посчитала, поэтому задержка есть только на экране.
const LANDING=.34
const STEP=HIT+.15
const PACE={Kind.ENERGY:Crystal.HIT+.15,Kind.HEAL:Coin.HIT+.15}
const FETCH=.60
const SPELL_FETCH=.75
# Созданная карта появляется на месте погибшего бойца, задерживается и уходит в руку.
const CREATE_WAIT=.25
const CREATE=1.15
const RISE=.55
var landed_unit=null
# Союзники, которые откликнулись на выход бойца. Все эффекты одного союзника идут одним шагом.
var responders=[]
# Боец, который откликнулся на лечение Репутации, и полёт жетона, которого ждёт его прибавка.
var answer=null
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

func respond(unit):
	if responder(unit)==null: responders.append({"unit":unit,"wait":null})

func responder(unit):
	for item in responders:
		if is_same(item.unit,unit): return item
	return null

# Возвращает задержку до начала шага. Ждут только эффекты вышедшего бойца и тех, кто на него откликнулся.
func take_turn(source,duration):
	var item=responder(source)
	if item!=null:
		if item.wait==null: item.wait=reserve(duration)
		return item.wait
	return reserve(duration) if is_same(source,landed_unit) else 0.0

func reserve(duration):
	var wait=maxf(queue_time,LANDING)
	queue_time=wait+duration
	return wait

func fetch(source):
	var card=null if source.side else field.hand.back()
	# Подешевевшая карта летит через центр поля и задерживается там, как в начале раунда.
	var cheaper=card!=null and field.prices.prepare(card)
	var time=field.RoundIntro.DRAW_TIME[0]+field.prices.HOLD if cheaper else FETCH
	fetches.append({"side":source.side,"card":card,"source":source,"wait":fetch_wait(source,time),"age":0.0,"time":time,"cheaper":cheaper})
	field.dirty=true

# Заклинание сначала усиливает бойцов, затем карты выходят из колоды по одной.
func fetch_wait(source,time=FETCH):
	if !source.has("speed"): return take_turn(source,time)
	var earlier=0.0
	for f in fetches:
		if is_same(f.get("source"),source): earlier+=f.time
	return maxf(SPELL_FETCH,field.deck_boost.hold(source))+earlier+field.hand_burn.from_source(source)*field.hand_burn.GONE

# Лишняя карта выходит из колоды в той же очереди, но занимает больше времени.
func burn_wait(source):
	return fetch_wait(source) if source.has("speed") else take_turn(source,field.hand_burn.GONE)

func create(source):
	var card=null if source.side else field.hand.back()
	if field.departure(source)!=null:
		field.recalls.start(source,card,field.departure_wait(source))
		return
	if card!=null: card.hide()
	fetches.append({"side":source.side,"card":card,"from":field.unit_center(source),"wait":CREATE_WAIT,"age":0.0,"time":CREATE,"cheaper":false})
	field.dirty=true

func creating():
	return field.recalls.blocking() or fetches.any(func(f): return f.has("from")) or field.hand_burn.creating()

# Карта ещё в колоде или не создана: в руке для неё пока нет места.
func undrawn(card):
	return field.recalls.hiding(card) or fetches.any(func(f): return f.wait>0 and is_same(f.card,card))

func undrawn_count(side):
	return fetches.filter(func(f): return f.wait>0 and f.side==side).size()+field.recalls.waiting(side)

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
	return f.time

# Доля пути в руку: из колоды или от погибшего бойца.
func fetch_progress(f):
	return smoothstep(RISE if f.has("from") else 0.0,fetch_time(f),f.age)

# Доля пути подешевевшей карты через центр, с остановкой для смены цены.
func cheap_progress(f):
	var time=field.RoundIntro.DRAW_TIME[0]
	var stop=time*field.card_draw.PAUSE
	return clampf((minf(f.age,stop)+maxf(0,f.age-stop-field.prices.HOLD))/time,0,1)

func fetch_pos(f,dest):
	var t=fetch_progress(f)
	return f.from.lerp(dest,t) if f.has("from") else field.RoundIntro.draw_path(f.side,dest,t)

# Созданная карта сначала вырастает, чтобы игрок успел её узнать.
func fetch_zoom(f,zoom):
	var start=.52*smoothstep(0,RISE*.6,f.age) if f.has("from") else .23
	return lerpf(start,zoom,fetch_progress(f))

func advance_queue(delta):
	landed_unit=null
	responders.clear()
	queue_time=maxf(0,queue_time-delta)
	for f in fetches:
		if f.wait>0: f.wait-=delta
		else:
			# Созданная карта появляется на поле, а не из колоды.
			if f.age==0 and !f.has("from"): field.sounds.draw_card(f.side)
			f.age+=delta
	if fetches:
		fetches=fetches.filter(func(f): return f.age<fetch_time(f))
		# Вместе с картой уходит её тень.
		field.card_draw.queue_redraw()
		field.dirty=true

func clear_queue():
	landed_unit=null
	responders.clear()
	queue_time=0.0
	fetches.clear()
	field.card_draw.queue_redraw()

func refresh_lights():
	lights.queue_redraw()
	fire.queue_redraw()
	styles.queue_redraw()

func launch(kind,source,details):
	field.dirty=true
	var spell=source.has("speed")
	var start=field.spells.flight_origin(source) if spell else source.pos
	var from_queue=spell and source.speed!="Взрывное"
	active.append({"kind":kind,"source":source,"wait":take_turn(source,PACE.get(kind,STEP)),"age":LAUNCH if from_queue else 0.0,
		"duration_scale":field.PRESENTATION_DURATION_SCALE if from_queue else 1.0,
		"start":start}.merged(details))

# Игровую цель не меняем до контакта. Карта может быть бойцом или заклинанием.
func damage(source,victim,origin):
	z_index=field.spells.z_index+1
	var style=field.game.card_data(source.kind).hit_style
	launch(Kind.DAMAGE,source,{"victim":victim,"style":style})
	var flight=active.back()
	flight.start=origin
	flight.age=LAUNCH
	flight.duration_scale=styles.PACE[style]

# above — число встаёт над теми, что ещё видны у той же цели.
func impact(target,amount,above=false):
	if target is int and (styles.water.hold_reputation(target,amount) or (!above and field.ram.hold(target,amount))): return
	var p=field.reputation_pos(target) if target is int else field.unit_center(target)
	# Числа одного момента встают друг над другом. Таран приходит позже удара, но его число ещё на месте.
	var row=impacts.filter(func(h): return target is int and is_same(h.target,target) and (above or h.age==0)).size()
	impacts.append({"target":target,"amount":amount,"row":row,"pos":p,"age":0.0,"seed":randf(),
		"style":styles.fresh_style(target)})
	# Погибшего от воды бойца смывает water_shot.gd.
	if impacts.back().style==styles.WATER: impacts.back().ghost=false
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
	if is_same(source,target):
		active.back().age=SPLIT
		# Собственная прибавка попадает вместе с той, что летит к вышедшему бойцу.
		if responder(source)!=null: active.back().wait+=SPLIT
	if answer!=null and is_same(answer.unit,source):
		active.back().after=answer.heal
		active.back().wait=coin_wait(answer.heal)
		answer=null

# Прибавка за лечение появляется, когда жетон впечатался в круг Репутации.
func answer_heal(unit):
	var heals=active.filter(func(f): return f.kind==Kind.HEAL)
	answer={"unit":unit,"heal":heals.back()} if heals else null

func coin_wait(heal):
	return heal.wait+maxf(0,Coin.HIT-heal.age)*heal.duration_scale

func begin_round():
	z_index=12
	# Боец погиб при смене раунда: созданная им карта появится после раздачи.
	var made=fetches.filter(func(f): return f.has("from") and f.wait>0)
	clear_queue()
	fetches=made
	# Созданные карты выходят по одной.
	for i in made.size(): made[i].wait=CREATE_WAIT+i*CREATE
	if made: queue_time=CREATE_WAIT+made.size()*CREATE
	impacts.clear()
	styles.clear()
	# Джози и Джейми уже сработали в модели. Покажем усиление и лечение после раздачи.
	active=active.filter(func(f): return f.kind in [Kind.BOOST,Kind.HEAL] and f.turn==field.game.turn)
	# Жетоны нескольких бойцов бьют в один круг по очереди.
	var coins=[0,0]
	for f in active:
		f.wait=FADE_WAIT if f.has("fade") else 0.0
		if f.kind==Kind.HEAL:
			f.wait=coins[f.source.side]*Coin.NEXT
			coins[f.source.side]+=1
		# Жетон записан раньше вызванной им прибавки, поэтому его ожидание уже известно.
		elif f.has("after"): f.wait=coin_wait(f.after)
	queue_redraw()
	refresh_lights()

# Снятие усиления — та же прибавка наоборот: луч уходит из ячейки в карту, подпись с минусом.
func weaken(unit,loss):
	field.dirty=true
	active.append({"kind":Kind.BOOST,"fade":true,"source":unit,"target":unit,"bonus":-loss,"turn":field.game.turn,
		"barrier":false,"hide_barrier":false,"wait":0.0,"age":SPLIT,"duration_scale":1.0,"start":unit.pos})

# Момент смены числа. У щита без прибавки и у «Being A DIK» своей записи тут нет, они живут по общему HIT.
func voiced(f):
	return f.kind==Kind.BOOST and f.bonus!=Vector2i.ZERO and f.source.get("kind")!=field.Card.Catalog.BEING_A_DIK

func landing_age(f):
	if !voiced(f): return HIT
	return SPLIT+(FALL_HIT if f.has("fade") else RISE_HIT)/f.duration_scale

# Секунды записи после удара в возрасте полёта.
func since_landing(f):
	return (f.age-landing_age(f))*f.duration_scale

func tail(f):
	return FALL_TAIL if f.has("fade") else RISE_TAIL

func boost_end(f):
	return landing_age(f)+tail(f)/f.duration_scale

func visible_barrier(unit):
	if !unit.barrier: return false
	for f in active:
		if f.kind==Kind.BOOST and f.hide_barrier and f.age<landing_age(f) and is_same(f.target,unit):
			return false
	return true

func visible_stats(unit,stats):
	for f in active:
		if f.kind==Kind.BOOST and f.age<landing_age(f) and is_same(unit,f.target):
			stats-=f.bonus
	stats.y-=field.heals.pending(unit)
	return stats

func attune(source,previous):
	launch(Kind.ENERGY,source,{"slot":mini(previous,2),"full":previous==3})
	crystal.start(active.back())

func mark(source,target,already_present):
	launch(Kind.MARK,source,{"target":target,"hide_mark":!already_present})

# Отсчёт летит на цель и появляется в момент попадания.
func delayed(source,target,effect):
	launch(Kind.DELAY,source,{"target":target,"effect":effect})

func pending_delay(effect):
	return active.any(func(f): return f.kind==Kind.DELAY and f.age<HIT and is_same(f.effect,effect))

func heal(source,amount,previous_display):
	launch(Kind.HEAL,source,{"amount":amount,"previous":previous_display,"turn":field.game.turn})
	coin.start(active.back())

func visible_reputation(side,current):
	for f in active:
		if f.kind==Kind.HEAL and f.source.side==side and f.age<Coin.HIT:
			return f.previous
	return current+styles.water.pending(side)+field.ram.pending(side)

func charging_spell():
	for f in active:
		if f.kind!=Kind.DAMAGE and f.age<LAUNCH and f.source.has("speed"): return f
	return null

func has_effects_from(source):
	return (active+fetches).any(func(f): return is_same(f.get("source"),source)) or field.heals.running(source) or field.deck_boost.running(source) or field.hand_burn.running(source)

func clear():
	z_index=12
	clear_queue()
	impacts.clear()
	styles.clear()
	active.clear()
	crystal.clear()
	coin.clear()
	queue_redraw()
	refresh_lights()

func visible_reserve(side,amount):
	for f in active:
		if f.kind==Kind.ENERGY and f.source.side==side and f.age<Crystal.HIT and !f.full:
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
	# Во время смены раунда идёт только снятие усилений, остальное ждёт конца раздачи.
	if !active or (field.intro and !active.any(func(f): return f.has("fade"))): return
	if field.game.ending:
		active=active.filter(func(f): return is_same(f.source,field.spells.resolving_spell))
		queue_redraw()
		refresh_lights()
		field.dirty=true
		if !active: return
	var landed=false
	# Бойцы, изменившиеся одновременно, звучат один раз.
	var stat_sounds={}
	for i in range(active.size()-1,-1,-1):
		var f=active[i]
		if field.intro and !f.has("fade"): continue
		if f.has("target") and (f.target.life<=0 or !field.game.units.any(func(u): return is_same(u,f.target))):
			active.remove_at(i)
			field.dirty=true
			continue
		if f.wait>0:
			f.wait-=delta
			continue
		var age_step=delta/f.duration_scale
		if f.age<LAUNCH:
			if !f.source.has("speed"):
				f.start=field.unit_center(f.source)
			elif f.age+age_step>=LAUNCH: field.dirty=true
		var landing_at=landing_age(f)
		if f.age<landing_at and f.age+age_step>=landing_at: field.dirty=true
		f.age+=age_step
		if f.kind==Kind.BOOST and f.barrier: field.badges.queue_redraw()
		# Звук начинается с расхождением лучей, дальше фазы идут по записи.
		if f.kind==Kind.BOOST and f.bonus!=Vector2i.ZERO and f.age>=SPLIT and !f.has("sounded"):
			f.sounded=true
			# У «Being A DIK» своя запись на эти же искры.
			if voiced(f): stat_sounds["debuff" if f.has("fade") else "buff"]=true
		# В записи волны есть и сбор энергии, и удар, поэтому она стартует до попадания.
		if f.get("style")==styles.SHOCKWAVE and !f.has("sounded") and (f.age-LAUNCH)*f.duration_scale>=styles.SHOCK_SOUND_DELAY:
			f.sounded=true
			field.sounds.play("shockwave")
		# Удар в записи на 0,66 с, как и у жетона, поэтому звук начинается вместе с ним.
		if f.kind==Kind.HEAL and !f.has("sounded"):
			f.sounded=true
			field.sounds.play("reputation")
		if f.kind==Kind.ENERGY and !f.has("sounded") and f.age>=ATTUNE_SOUND:
			f.sounded=true
			field.sounds.play("attune")
		var lifetime=HIT if f.kind==Kind.DAMAGE else END
		if f.kind==Kind.ENERGY: lifetime=Crystal.TAIL
		if f.kind==Kind.HEAL: lifetime=Coin.TAIL
		if f.kind==Kind.BOOST: lifetime=boost_end(f)
		if f.age>=lifetime:
			if f.kind==Kind.DAMAGE:
				landed=true
				if f.style!="": styles.land(f)
			active.remove_at(i)
	for kind in stat_sounds: field.sounds.play(kind)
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
	return field.unit_center(f.target)

func path_point(f,t):
	if f.get("style","")!="": return styles.point(f,t)
	var a=f.start
	var b=endpoint(f)
	var diff=b-a
	if f.kind==Kind.BOOST:
		var rise=Vector2(0,1 if f.target.side else -1)*minf(diff.length()*.45,96)
		return a.bezier_interpolate(a+diff*.28+rise,b-diff*.28+rise,b,t)
	var bend=diff.orthogonal().normalized()*minf(diff.length()*.23,112)
	return a.bezier_interpolate(a+diff*.33+bend,b-diff*.27+bend*.35,b,t)

func progress(f):
	var arrival=SPLIT if f.kind==Kind.BOOST else HIT
	var t=clampf((f.age-LAUNCH)/(arrival-LAUNCH),0,1)
	if f.get("style","")!="": return styles.progress(f,t)
	return t*t*(2.0-t)

func glow(p,r,tint,opacity):
	lights.draw_texture_rect(field.white_pixel,Rect2(p-Vector2.ONE*r,Vector2.ONE*r*2),false,Color(tint,opacity))

func draw_fire():
	for h in impacts:
		if h.age>=BLAST or h.style!="": continue
		var r=104+mini(h.amount,5)*9
		fire.draw_texture_rect(field.white_pixel,Rect2(h.pos-Vector2.ONE*r,Vector2.ONE*r*2),false,Color(1,h.age/BLAST,h.seed,1))

func draw_lights():
	for h in impacts:
		if h.age<.42: glow(h.pos,150+mini(h.amount,5)*8,RED if h.style=="" else Color("a9d4ff") if h.style in [styles.SNOWBALL,styles.WATER] else Color("ffe6bd"),(.85 if h.style=="" else .5 if h.style in [styles.SNOWBALL,styles.WATER] else .22)*pow(1-h.age/.42,2))
	for f in shown():
		if f.wait>0 or f.kind in DRAWN_APART: continue
		var t=progress(f)
		if f.kind==Kind.BOOST and f.age>=SPLIT:
			if f.barrier and f.target.barrier:
				glow(endpoint(f),77,GOLD,.3*(1.0-smoothstep(SPLIT,landing_age(f)+.2,f.age)))
			draw_stat_glow(f)
			continue
		var tint=GOLD
		if f.kind==Kind.MARK: tint=PURPLE
		if f.kind==Kind.DELAY: tint=LIME
		if f.age<HIT:
			glow(path_point(f,t),42,tint,smoothstep(0,LAUNCH,f.age))
			for i in range(1,9):
				if t<i*.021: break
				glow(path_point(f,t-i*.021),24,tint,.35*(1-i/9.0))
		else:
			var fade=1.0-(f.age-HIT)/(END-HIT)
			glow(endpoint(f),46 if f.kind==Kind.MARK else 32,tint,fade)

func _draw():
	var listed=shown()
	for i_flight in range(active.size()-1,-1,-1):
		var f=active[i_flight]
		if !listed.has(f): continue
		if f.wait>0 or f.kind in DRAWN_APART: continue
		var t=progress(f)
		var p=path_point(f,t)
		var tint=GOLD
		if f.kind==Kind.MARK: tint=PURPLE
		if f.kind==Kind.DELAY: tint=LIME
		if f.kind==Kind.BOOST and f.age>=SPLIT:
			draw_boost(f,p,i_flight)
			continue
		if f.age<LAUNCH:
			var charge=f.age/LAUNCH
			draw_arc(p,24-17*charge,0,TAU,40,Color(tint,charge),2,true)
			if f.kind==Kind.MARK: draw_emblem(p,EMBLEM*charge)
			continue
		# После попадания хвост втягивается в цель.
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
				draw_shield(self,p,16,26)
			elif f.kind==Kind.BOOST:
				draw_circle(p,13,Color("522e0d"),true,-1,true)
				draw_arc(p,13,0,TAU,40,GOLD,1.5,true)
				for offset in [-3,3]:
					var tip=p+Vector2(0,offset-3)
					draw_polyline([tip+Vector2(-7,5),tip,tip+Vector2(7,5)],Color("fff4ac"),3,true)
			elif f.kind==Kind.DELAY:
				Skills.draw_countdown(self,p,11.0,f.effect.turns,false)
			else:
				draw_emblem(p,lerpf(EMBLEM,19,smoothstep(.72,1,t)))
			continue
		var fade=1-impact
		if f.kind==Kind.MARK:
			# Эмблема уже в плашке, вокруг неё расходится короткий отклик.
			draw_emblem(p,19+26*(1-fade*fade),fade*.6)
			draw_arc(p,12+impact*20,0,TAU,48,Color(tint,fade),2*fade,true)
			continue
		draw_arc(p,13+impact*44,0,TAU,64,Color(tint,fade),2*fade,true)
		for i in 4:
			var ray=Vector2.from_angle(i*PI*.5+PI*.25)
			var tip=p+ray*(13+(1-fade*fade)*63)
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
	if h.get("ghost",true) and !field.in_duel(h.target) and field.crumble.find(h.target)==null and h.target is Dictionary and h.target.life<=0 and h.age<.32 and !field.game.units.any(func(u): return is_same(u,h.target)):
		var u=h.target
		var size=Vector2(field.card_width(u),field.unit_height(u))
		var fade_out=smoothstep(0,.32,h.age)
		var rect=Rect2(p-size*.5+Vector2.DOWN*fade_out*16,size).grow(-fade_out*11)
		draw_texture_rect_region(field.portraits[u.card_id],rect,field.portrait_crop(u,size),Color(1,.46,.48,1-fade_out))
		draw_rect(rect,Color(RED,1-fade_out),false,2,true)
	if h.style in ["",styles.SHOCKWAVE]:
		draw_wound(h)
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
func draw_wound(h):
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

func draw_shield(layer,p,radius,size):
	layer.draw_circle(p,radius,Color("38250e"),true,-1,true)
	layer.draw_arc(p,radius,0,TAU,40,GOLD,1.6,true)
	layer.draw_texture_rect(SHIELD,Rect2(p-Vector2.ONE*size*.5,Vector2.ONE*size),false)

# С портрета эмблема Щита уходит на своё место в плашке и там становится значком.
func docking(f):
	return f.kind==Kind.BOOST and f.barrier and f.wait<=0 and f.age>=SPLIT and f.age<landing_age(f) and f.target.barrier

func dock_point(f):
	return endpoint(f).lerp(field.shield_point(f.target),smoothstep(SPLIT,landing_age(f),f.age))

# Рисуется слоем плашек, иначе уже открытая плашка закрыла бы эмблему.
func draw_docking(layer):
	if field.intro: return
	for f in active:
		if !docking(f): continue
		var t=smoothstep(SPLIT,landing_age(f),f.age)
		draw_shield(layer,dock_point(f),lerpf(16,field.BADGE_HEIGHT*.5,t),lerpf(26,field.FIELD_ICON_SIZE["Щит"],t))

func shown():
	return active.filter(func(f): return f.has("fade")) if field.intro else active

# Прибавка идёт из середины карты в ячейку, снятая — обратно.
func ray_end(f,cell,t):
	return cell.lerp(endpoint(f),t) if f.has("fade") else endpoint(f).lerp(cell,t)

# Доля пути луча. Прибавка разгоняется к удару, снятая тянется толчками вместе с записью.
func ray_progress(f,lag=0.0):
	var t=clampf((f.age-SPLIT)/(landing_age(f)-SPLIT)-lag,0,1)
	if !f.has("fade"): return t*t*(2.0-t)
	return t*t*(3.0-2.0*t)

func draw_stat_glow(f):
	var since=since_landing(f)
	for i in 2:
		if f.bonus[i]==0: continue
		var cell=field.unit_stat_cell(f.target,i)
		var p=ray_end(f,cell.get_center(),ray_progress(f))
		if since<0:
			glow(p,32,STAT_COLORS[i],.62-.34*ray_progress(f))
			# Ячейка набирает свет перед ударом или отдаёт его, пока заряд уходит.
			var charge=ray_progress(f)
			glow(cell.get_center(),46,STAT_COLORS[i],.28*(1.0-charge if f.has("fade") else charge))
			continue
		var fade=1.0-clampf(since/tail(f),0,1)
		glow(p,32,STAT_COLORS[i],.28*fade*fade)
		if !f.has("fade"):
			glow(cell.get_center(),74,STAT_COLORS[i],.38*pow(1.0-clampf(since/.28,0,1),2))
			var echo=since-(RISE_ECHO-RISE_HIT)
			if echo>=0: glow(cell.get_center(),58,STAT_COLORS[i],.28*pow(1.0-clampf(echo/.3,0,1),2))

func draw_boost(f,center,index):
	var since=since_landing(f)
	var t=clampf(since/tail(f),0,1)
	var fade=1.0-smoothstep(.55,1,t)
	for i in 2:
		if f.bonus[i]==0: continue
		var cell=field.unit_stat_cell(f.target,i)
		var dest=cell.get_center()
		var tint=STAT_COLORS[i]
		if since<0:
			draw_stat_ray(f,cell,tint)
			continue
		var flash=pow(1.0-clampf(since/.22,0,1),2)
		draw_rect(cell.grow(-1),Color(tint,.18*fade+.14*flash))
		draw_rect(cell.grow(-1),Color(tint,fade),false,2,true)
		var echo=since-(RISE_ECHO-RISE_HIT)
		if f.has("fade"): draw_drain(cell,tint,since)
		else:
			draw_burst(cell,tint,since,i)
			if echo>=0 and echo<.3:
				draw_rect(cell.grow(2+9*echo/.3),Color(tint,.85*(1.0-echo/.3)),false,2,true)
		if field.prediction!=null: continue
		# Одновременные прибавки к одному числу показываем отдельными строками.
		var row=0
		for j in range(index+1,active.size()):
			var other=active[j]
			if other.kind==Kind.BOOST and other.age>=landing_age(other) and is_same(other.target,f.target) and other.bonus[i]!=0:
				row+=1
		var y=(1 if f.target.side else -1)*(25+14*t+row*23)
		var pos=dest+Vector2(-cell.size.x*.5,y+7)
		var label=("+" if f.bonus[i]>0 else "−")+str(absi(f.bonus[i]))
		# Подпись вырастает на ударе и ещё раз откликается на звоне.
		var pop=1.0+.45*pow(1.0-clampf(since/.16,0,1),2)
		if !f.has("fade") and echo>=0: pop+=.2*sin(PI*clampf(echo/.22,0,1))
		var anchor=dest+Vector2(0,y)
		draw_set_transform(anchor*(1.0-pop),0,Vector2.ONE*pop)
		draw_string_outline(Fonts.display,pos,label,HORIZONTAL_ALIGNMENT_CENTER,cell.size.x,21,5,Color(Color("100b19"),fade))
		draw_string(Fonts.display,pos,label,HORIZONTAL_ALIGNMENT_CENTER,cell.size.x,21,Color(tint,fade))
		draw_set_transform(Vector2.ZERO)

# Луч из трёх капель: у прибавки они догоняют друг друга к удару, снятые по одной покидают ячейку.
func draw_stat_ray(f,cell,tint):
	var dest=cell.get_center()
	var head=ray_end(f,dest,ray_progress(f))
	var tail_point=ray_end(f,dest,ray_progress(f,.3))
	draw_line(tail_point,head,tint,5,true)
	draw_line(tail_point,head,Color.WHITE,2,true)
	draw_circle(head,4,Color.WHITE,true,-1,true)
	for i in range(1,3):
		var drop=ray_progress(f,i*.22)
		if drop<=0: continue
		var p=ray_end(f,dest,drop)
		draw_circle(p,4.0-i,tint,true,-1,true)
	var charge=ray_progress(f)
	if f.has("fade"):
		draw_rect(cell.grow(-1),Color(0,0,0,.3*charge))
		draw_rect(cell.grow(-1),Color(tint,1.0-charge*.5),false,2,true)
	else:
		# Рамка сжимается к ячейке и смыкается на ударе.
		draw_rect(cell.grow(12*(1.0-charge)),Color(tint,charge),false,2,true)

# Искры разлетаются из ячейки на всплеске записи и гаснут, число остаётся открытым.
func draw_burst(cell,tint,since,index):
	var t=since/.45
	if t>=1: return
	var out=1.0-pow(1.0-t,3)
	for i in 10:
		var direction=Vector2.from_angle(TAU*(i+.37*index)/10.0)
		var reach=(16.0+9*absf(sin(i*7.3)))*(.35+out)
		var p=cell.get_center()+direction*reach+Vector2(0,14*t*t)
		draw_line(p-direction*9*(1.0-t),p,Color(tint,1.0-t),2.5*(1.0-t)+.5,true)
		draw_circle(p,1.8*(1.0-t),Color(Color.WHITE,1.0-t))

# Отнятое оседает: крошки сыплются из ячейки, а рамка стягивается внутрь.
func draw_drain(cell,tint,since):
	var t=since/FALL_TAIL
	if t>=1: return
	draw_rect(cell.grow(-1-7*minf(1,t*2)),Color(tint,.8*maxf(0,1-t*2)),false,2,true)
	for i in 8:
		var x=cell.position.x+cell.size.x*(i+.5)/8.0
		var y=cell.end.y-4+(16+14*absf(sin(i*5.1)))*t*t+3*sin(i*2.7)
		draw_circle(Vector2(x,y),2.6*(1.0-t),Color(tint.darkened(.25),1.0-t))
