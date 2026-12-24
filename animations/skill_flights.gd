extends Node2D

# Время на посадку бойца, полёт и вспышку в точке попадания.
const LAUNCH=.13
const HIT=.55
const END=.82
const HEAL_END=1.21
const MINT=Color("59ffb4")
const Fonts=preload("res://ui/fonts.gd")
enum Kind { ENERGY, MARK, HEAL, BOOST, DAMAGE }
const SPLIT=HIT-.14
const BOOST_END=HIT+.60
const STAT_COLORS=[Color("ffcc58"),Color("ff8caa")]
const GOLD=Color("ffc452")
const CYAN=Color("69f6ff")
const PURPLE=Color("af54ff")
const SHIELD=preload("res://art/skills/barrier.webp")
const HOOK=preload("res://art/skills/vulnerable.webp")
@onready var field=get_parent()
signal damage_arrived
const RED=Color("ff213d")
const IMPACT_END=.54
var impacts=[]
var active=[]
var lights=Node2D.new()

func _ready():
	z_index=12
	lights.material=ShaderMaterial.new()
	lights.material.shader=preload("res://shaders/flight_glow.gdshader")
	lights.draw.connect(draw_lights)
	lights.show_behind_parent=true
	add_child(lights)

func launch(kind,source,details):
	field.dirty=true
	var spell=source.has("speed")
	var start=field.spells.flight_origin(source) if spell else source.pos
	var from_queue=spell and source.speed!="Взрывное"
	active.append({"kind":kind,"source":source,"age":LAUNCH if from_queue else 0.0,
		"duration_scale":field.PRESENTATION_DURATION_SCALE if from_queue else 1.0,
		"start":start}.merged(details))

# Игровую цель не меняем до контакта. Карта может быть бойцом или заклинанием.
func damage(source,victim,origin):
	z_index=field.spells.z_index+1
	launch(Kind.DAMAGE,source,{"victim":victim})
	active.back().start=origin

func impact(target,amount):
	var p=field.reputation_pos(target) if target is int else field.unit_center(target)
	impacts.append({"target":target,"amount":amount,"pos":p,"age":0.0})
	field.dirty=true
	queue_redraw()
	lights.queue_redraw()

func shake(target):
	for h in impacts:
		if is_same(h.target,target) and h.age<.24:
			var t=h.age/.24
			return Vector2(sin(28*t),sin(17*t)*.45)*(5+mini(h.amount,5))*pow(1-t,2)
	return Vector2.ZERO

func boost(source,target,bonus,barrier,had_barrier):
	# Щит и прибавки одного заклинания летят к цели вместе.
	launch(Kind.BOOST,source,{"target":target,"bonus":bonus,"turn":field.game.turn,
		"barrier":barrier,"hide_barrier":barrier and !had_barrier})
	if is_same(source,target): active.back().age=SPLIT

func begin_round():
	z_index=12
	impacts.clear()
	# Джози уже сработала в модели. Покажем её усиление после раздачи.
	active=active.filter(func(f): return f.kind==Kind.BOOST and f.turn==field.game.turn)
	queue_redraw()
	lights.queue_redraw()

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
	return active.any(func(f): return is_same(f.source,source))

func clear():
	z_index=12
	impacts.clear()
	active.clear()
	queue_redraw()
	lights.queue_redraw()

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
	if field.intro: return
	if impacts:
		for h in impacts: h.age+=delta
		impacts=impacts.filter(func(h): return h.age<IMPACT_END)
		queue_redraw()
		lights.queue_redraw()
		field.dirty=true
	if !active: return
	if field.game.ending:
		active=active.filter(func(f): return is_same(f.source,field.spells.resolving_spell))
		queue_redraw()
		lights.queue_redraw()
		field.dirty=true
		if !active: return
	var landed=false
	for i in range(active.size()-1,-1,-1):
		var f=active[i]
		if f.has("target") and (f.target.life<=0 or !field.game.units.any(func(u): return is_same(u,f.target))):
			active.remove_at(i)
			field.dirty=true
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
		var lifetime=HIT if f.kind==Kind.DAMAGE else END
		if f.kind==Kind.HEAL: lifetime=HEAL_END
		if f.kind==Kind.BOOST: lifetime=BOOST_END
		if f.age>=lifetime:
			if f.kind==Kind.DAMAGE: landed=true
			active.remove_at(i)
	if landed:
		if !active.any(func(f): return f.kind==Kind.DAMAGE): z_index=12
		damage_arrived.emit()
	queue_redraw()
	lights.queue_redraw()

func endpoint(f):
	if f.kind==Kind.DAMAGE:
		if f.victim is int: return field.reputation_pos(f.victim)
		return field.unit_center(f.victim)
	if f.kind==Kind.HEAL: return field.reputation_pos(f.source.side)
	if f.has("target"): return field.unit_center(f.target)
	return field.reserve_center(f.source.side,f.slot)

func path_point(f,t):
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
	return t*t*(2.0-t)

func glow(p,r,tint,opacity):
	lights.draw_texture_rect(field.white_pixel,Rect2(p-Vector2.ONE*r,Vector2.ONE*r*2),false,Color(tint,opacity))

func draw_lights():
	if field.intro: return
	for h in impacts:
		if h.age<.31: glow(h.pos,95+mini(h.amount,5)*5,RED,pow(1-h.age/.31,2))
	for f in active:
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
			glow(endpoint(f),60 if f.kind==Kind.MARK else 32,tint,fade)

func _draw():
	if field.intro: return
	var labels=[0,0]
	for i_flight in range(active.size()-1,-1,-1):
		var f=active[i_flight]
		var t=progress(f)
		var p=path_point(f,t)
		var energy=f.kind==Kind.ENERGY
		var tint=RED if f.kind==Kind.DAMAGE else GOLD
		if f.kind==Kind.HEAL: tint=MINT
		if f.kind==Kind.MARK: tint=PURPLE
		if f.kind==Kind.BOOST and f.age>=SPLIT:
			if f.barrier and f.target.barrier: draw_barrier(f,p)
			draw_boost(f,p,i_flight)
			continue
		if f.age<LAUNCH:
			var charge=f.age/LAUNCH
			draw_arc(p,24-17*charge,0,TAU,40,Color(CYAN if energy else tint,charge),2,true)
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
			elif energy or f.kind==Kind.DAMAGE:
				draw_circle(p,7,CYAN.lerp(GOLD,t) if energy else RED,true,-1,true)
				draw_circle(p,4,Color.WHITE,true,-1,true)
				for i in 4:
					draw_line(p,p+Vector2.from_angle(i*PI*.5+t*PI)*12,Color.WHITE,1.6,true)
			else:
				draw_circle(p,15,Color("331350"),true,-1,true)
				draw_texture_rect(HOOK,Rect2(p-Vector2.ONE*13,Vector2.ONE*26),false)
			continue
		if f.kind==Kind.HEAL:
			heal_impact(p,f.amount,(f.age-HIT)/(HEAL_END-HIT),labels[f.source.side])
			labels[f.source.side]+=1
			continue
		var fade=1-impact
		var radius=6 if energy else 13
		draw_arc(p,radius+impact*(13 if energy else 44),0,TAU,64,Color(tint,fade),2*fade,true)
		if energy and f.full: continue
		for i in (8 if energy else 4):
			var ray=Vector2.from_angle(i*TAU/8+.2) if energy else Vector2.from_angle(i*PI*.5+PI*.25)
			var tip=p+ray*(radius+(1-fade*fade)*(16 if energy else 63))
			draw_line(tip-ray*fade*12,tip,Color(tint,fade),3*fade,true)
			draw_circle(tip,2*fade,Color(Color.WHITE,fade))

	for h in impacts: draw_damage(h)

func draw_damage(h):
	var t=h.age/IMPACT_END
	var p=h.pos
	# Удалённый из модели боец на мгновение остаётся в точке попадания.
	if h.target is Dictionary and h.target.life<=0 and h.age<.32 and !field.game.units.any(func(u): return is_same(u,h.target)):
		var u=h.target
		var size=Vector2(field.card_width(u),field.unit_height(u))
		var fade_out=smoothstep(0,.32,h.age)
		var rect=Rect2(p-size*.5+Vector2.DOWN*fade_out*16,size).grow(-fade_out*11)
		draw_texture_rect_region(field.portraits[u.card_id],rect,field.portrait_crop(u,size),Color(1,.46,.48,1-fade_out))
		draw_rect(rect,Color(RED,1-fade_out),false,2,true)
	var burst=clampf(h.age/.30,0,1)
	var fade=1-burst
	var reach=36+mini(h.amount,5)*5
	if fade>0:
		draw_circle(p,29*fade,Color("fff1d8",fade*fade),true,-1,true)
		draw_arc(p,9+reach*(1-fade*fade),0,TAU,48,Color(RED,fade*.9),3*fade,true)
		for i in 14:
			var direction=Vector2.from_angle(i*2.39996)
			var tip=p+direction*(12+(reach+i%4*8)*(1-fade*fade))
			draw_line(tip-direction*fade*(7+3*(i%4)),tip,Color(Color("ffdbb5") if i%3==0 else RED,fade),2.8*fade,true)
	var alpha=1.0-smoothstep(.59,1.0,t)
	var offset=Vector2(68,0) if h.target is int else Vector2(29,-14)
	var origin=p+offset+Vector2(-44,8-38*(1-pow(1-t,3)))
	var number="−"+str(h.amount)
	var size=roundi(30+6*sin(PI*minf(t*3,1)))
	draw_string_outline(Fonts.display,origin,number,HORIZONTAL_ALIGNMENT_CENTER,88,size,6,Color("200713",alpha))
	draw_string(Fonts.display,origin,number,HORIZONTAL_ALIGNMENT_CENTER,88,size,Color("ff5261",alpha))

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
