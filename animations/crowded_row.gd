extends Node2D

# Боевой ряд полон, и призванному не хватило места: он спускается, ударяется о ряд и исчезает.
# Эфемерный раскалывается, остальных рассекает огненная трещина.
# В модели такого бойца нет, его показывает только этот файл.
const FIRST=.12
const STAGGER=.24
const APPEAR=.10
const LAND=.46
const DROP=84.0
# Дольше этого показ не идёт: при большом числе лишних он ускоряется целиком.
const LONGEST=4.0
# Между гостем и рядом помещается только плашка навыков: характеристики ряда видны.
const GAP=12.0
const LIGHT=Color("ff8a5c")
const GOLD=Color("ffd478")
var field
var entries=[]
var rate=1.0

func add(source,unit):
	unit.wide=0.0
	unit.aura=0.0
	var order=entries.size()
	var landing=field.entrance.entries.filter(func(e): return e.age==0.0).size()
	var delay=FIRST+(landing+order)*STAGGER
	entries.append({"unit":unit,"source":source,"order":order,"age":0.0,"delay":delay,"hit":false})
	rate=maxf(1.0,(delay+LAND+field.crumble.CLEARED)/LONGEST)
	place()
	queue_redraw()

func clear():
	entries.clear()
	queue_redraw()

func find(unit):
	for e in entries:
		if is_same(e.unit,unit): return e
	return null

func vanishing():
	return field.crumble.blocking() or field.unit_cut.blocking()

func blocking():
	return entries.any(func(e): return !e.hit) or (!entries.is_empty() and vanishing())

func advance(delta):
	if !entries: return
	for e in entries:
		e.age+=delta*rate
		if !e.hit and e.age-e.delay>=LAND:
			e.hit=true
			place()
			field.dismiss(e.unit,rate)
	if entries.all(func(e): return e.hit) and !vanishing(): entries.clear()
	place()
	field.dirty=true
	queue_redraw()

func progress(e):
	return clampf((e.age-e.delay-APPEAR)/(LAND-APPEAR),0,1)

# До шести лишних прижаты к правому краю ряда. Если их больше, следующая волна
# занимает места слева направо: к её приходу прежние карты уже исчезли.
func slot(e):
	var full=field.game.MAX_UNITS
	return full-entries.size()+e.order if entries.size()<=full else e.order%full

func place():
	for e in entries:
		if e.hit and vanishing() and e.age-e.delay>LAND+.1: continue
		var u=e.unit
		var toward=1.0 if u.side else -1.0
		var row=(field.FOE_FIGHT if u.side else field.FIGHT).get_center()
		var fall=DROP*(1-pow(progress(e),2))
		var away=field.BATTLE_HEIGHT*.5+field.BENCH_HEIGHT*.5+2*field.RIM+GAP
		u.pos=Vector2(field.lane_x(slot(e)),row.y+toward*(away+fall))

func scale_of(unit):
	if !entries: return Vector2.ONE
	var e=find(unit)
	if e==null: return Vector2.ONE
	if !e.hit: return Vector2.ONE*lerpf(.75,1.0,progress(e))
	var k=clampf((e.age-e.delay-LAND)/.30,0,1)
	var wave=cos(k*9.0)*pow(1-k,2)
	return Vector2(1+.08*wave,1-.12*wave)

# Ряд отзывается на удар: карты под гостем проседают.
func push(unit):
	var result=Vector2.ZERO
	if !entries or unit.lane<0: return result
	for e in entries:
		var t=e.age-e.delay-LAND
		if !e.hit or t>.45 or unit.side!=e.unit.side: continue
		var kick=exp(-t*9)*cos(t*26)
		var near=maxf(0,1-absf(unit.pos.x-e.unit.pos.x)/190.0)
		result.y+=(-9.0 if unit.side else 9.0)*kick*near
	return result

# До удара карту рисует этот файл, затем её держат трещины.
func draw_units():
	for e in entries:
		if !e.hit and e.age-e.delay>=APPEAR: field.draw_unit(e.unit)

func badge_units():
	return entries.filter(func(e): return !e.hit and e.age-e.delay>=APPEAR).map(func(e): return e.unit)

func _draw():
	var called=[]
	for e in entries:
		var u=e.unit
		if e.age<.5 and !called.any(func(s): return is_same(s,e.source)) and !field.entrance.entries.any(func(o): return is_same(o.source,e.source)):
			called.append(e.source)
			var k=e.age/.5
			draw_arc(e.source.pos,40+90*k,0,TAU,64,Color(GOLD,pow(1-k,2)),4*(1-k)+1,true)
		var t=e.age-e.delay
		if t<0: continue
		var half=Vector2(field.card_width(u),field.unit_height(u))*.5/scale_of(u)
		var toward=1.0 if u.side else -1.0
		var ground=Vector2(u.pos.x,u.pos.y-toward*(half.y+DROP*(1-pow(progress(e),2))))
		if t<LAND+.16:
			# Луч красноватый: место занято.
			var alpha=smoothstep(0,.14,t)*(1-smoothstep(LAND-.04,LAND+.16,t))
			var top=ground+Vector2(0,toward*(half.y*2+DROP+30))
			draw_polygon(PackedVector2Array([top-Vector2(16,0),top+Vector2(16,0),ground+Vector2(half.x,0),ground-Vector2(half.x,0)]),
				PackedColorArray([Color(LIGHT,0),Color(LIGHT,0),Color(LIGHT,.5*alpha),Color(LIGHT,.5*alpha)]))
		if !e.hit: continue
		# Искры от удара о край ряда.
		var after=t-LAND
		if after>.38: continue
		var fade=1-after/.38
		for i in 14:
			var side=1 if i%2 else -1
			var speed=Vector2(side*(70+fposmod(i*73.0,150.0)),toward*(20+fposmod(i*47.0,90.0)))
			var p=ground+Vector2(side*half.x*.6,0)+speed*after+Vector2(0,190*after*after)
			draw_line(p,p-speed.normalized()*9*fade,Color(LIGHT.lerp(GOLD,fposmod(i*.37,1.0)),fade),2.2*fade,true)
