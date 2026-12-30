extends Node2D

# Выход бойцов, призванных в атаку: луч на месте, карта спускается в ряд,
# от приземления расходятся кольцо и конфетти. Модель уже знает о бойцах.
const FIRST=.12
const STAGGER=.24
const APPEAR=.14
const LAND=.56
const DONE=.62
const DURATION=1.45
const DROP=78.0
const GOLD=Color("ffd478")
const COLORS=[Color("ff6fb5"),Color("ffd478"),Color("5ee6ff"),Color("b58cff"),Color("8fd63f")]
var field
var entries=[]
# Растёт при отмене, чтобы ожидавший выход бой не продолжился.
var run=0

func add(source,unit):
	var waiting=entries.filter(func(e): return e.age==0.0).size()
	entries.append({"unit":unit,"source":source,"age":0.0,"delay":FIRST+waiting*STAGGER})
	queue_redraw()

func clear():
	run+=1
	entries.clear()
	queue_redraw()

func advance(delta):
	if !entries: return
	for i in range(entries.size()-1,-1,-1):
		var e=entries[i]
		var flying=e.age-e.delay<LAND
		e.age+=delta
		if flying and e.age-e.delay>=LAND: field.sounds.play("unit_land")
		if e.age-e.delay>=DURATION or !field.game.units.any(func(u): return is_same(u,e.unit)):
			entries.remove_at(i)
		# Пока карта не видна, она уже стоит на своей позиции в ряду.
		elif e.age-e.delay<APPEAR: e.unit.pos=field.destination(e.unit)
	field.dirty=true
	queue_redraw()

func find(unit):
	for e in entries:
		if is_same(e.unit,unit): return e
	return null

func blocking():
	return entries.any(func(e): return e.age-e.delay<DONE)

func hidden(unit):
	var e=find(unit)
	return e!=null and e.age-e.delay<APPEAR

func offset(unit):
	var e=find(unit)
	if e==null: return Vector2.ZERO
	var k=clampf((e.age-e.delay-APPEAR)/(LAND-APPEAR),0,1)
	return Vector2(0,-DROP*(1-k*k))

func scale_of(unit):
	var e=find(unit)
	if e==null: return Vector2.ONE
	var t=e.age-e.delay
	if t<LAND:
		return Vector2.ONE*lerpf(.7,1.08,clampf((t-APPEAR)/(LAND-APPEAR),0,1))
	# Мягкое сжатие после приземления.
	var k=clampf((t-LAND)/.34,0,1)
	var wave=cos(k*10.0)*pow(1-k,2)
	return Vector2(1+.10*wave,1-.12*wave)

func ellipse(center,radius,color,width):
	draw_set_transform(center,0,Vector2(1,.36))
	draw_arc(Vector2.ZERO,radius,0,TAU,48,color,width,true)
	draw_set_transform(Vector2.ZERO)

func _draw():
	var called=[]
	for e in entries:
		var u=e.unit
		# Призвавший зовёт гостей: от него расходится одна волна.
		if e.age<.5 and !called.any(func(s): return is_same(s,e.source)):
			called.append(e.source)
			var k=e.age/.5
			draw_arc(e.source.pos,40+90*k,0,TAU,64,Color(GOLD,pow(1-k,2)),4*(1-k)+1,true)
		var t=e.age-e.delay
		if t<0: continue
		var half=Vector2(field.card_width(u)/field.flights.styles.squash(u).x/scale_of(u).x,
			field.unit_height(u)/field.flights.styles.squash(u).y/scale_of(u).y)*.5
		var floor_point=u.pos+Vector2(0,half.y)
		if t<LAND+.18:
			var alpha=smoothstep(0,.16,t)*(1-smoothstep(LAND-.06,LAND+.18,t))
			var top=Vector2(u.pos.x,u.pos.y-half.y-DROP-40)
			draw_polygon(PackedVector2Array([top+Vector2(-18,0),top+Vector2(18,0),
				floor_point+Vector2(half.x,0),floor_point-Vector2(half.x,0)]),
				PackedColorArray([Color(GOLD,0),Color(GOLD,0),Color(GOLD,.42*alpha),Color(GOLD,.42*alpha)]))
			ellipse(floor_point,half.x*(.5+.6*smoothstep(0,.3,t)),Color(GOLD,alpha),3)
		if t<LAND: continue
		var after=t-LAND
		var k=after/(DURATION-LAND)
		ellipse(floor_point,half.x+110*sqrt(k),Color(GOLD,pow(1-k,2)),5*(1-k)+1)
		if after<.2:
			var glow=Rect2(u.pos-half,half*2).grow(6+after*40)
			draw_rect(glow,Color(1,.95,.82,.55*(1-after/.2)),false,5)
		for i in 30:
			var side=1 if i%2 else -1
			var speed=Vector2(side*(40+fposmod(i*73.0,150.0)),-(120+fposmod(i*131.0,230.0)))
			var start=floor_point+Vector2(side*half.x*.7,-10)
			var p=start+speed*after+Vector2(0,430)*after*after
			var spin=i*1.7+after*(6+i%5)*side
			var long=Vector2.from_angle(spin)*(4.5+i%3)
			var short=long.orthogonal()*.45*maxf(.2,absf(cos(spin*1.6)))
			draw_colored_polygon(PackedVector2Array([p-long-short,p+long-short,p+long+short,p-long+short]),
				Color(COLORS[i%COLORS.size()],1-smoothstep(.55,1,k)))
