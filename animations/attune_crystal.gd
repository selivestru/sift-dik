extends Node2D

# Эзотерика: осколки собираются над портретом в гранёный кристалл, он отводится назад,
# бьёт в ячейку резерва и разлетается. Временем управляет полёт ENERGY в skill_flights.gd.
# Кристалл собран, бросок, удар в ячейку, конец.
const READY=.32
const GO=.45
const HIT=.62
const TAIL=1.4
const GRAVITY=900.0
# Доля высоты, на которую предмет поднимается на экране.
const LIFT=.7
const GATHER=11
const SHARDS=30
const CYAN=Color("5fe9ff")
const GOLD=Color("ffc452")
const CORNERS=[Vector3(0,-1.7,0),Vector3(0,1.7,0),Vector3(.8,0,0),Vector3(0,0,.8),Vector3(-.8,0,0),Vector3(0,0,-.8)]
var field
var active=[]
var rng=RandomNumberGenerator.new()
# Тени лежат на поле под картами, свет — под осколками.
var ground=Node2D.new()
var light=Node2D.new()

func _ready():
	# Ниже карт руки, чисел урона и плашек навыков.
	z_index=11
	ground.show_behind_parent=true
	ground.z_as_relative=false
	ground.draw.connect(draw_ground)
	light.material=ShaderMaterial.new()
	light.material.shader=preload("res://shaders/flight_glow.gdshader")
	light.show_behind_parent=true
	light.draw.connect(draw_light)
	add_child(light)

func start(flight):
	var unit=flight.source
	var view=ColorRect.new()
	view.mouse_filter=Control.MOUSE_FILTER_IGNORE
	view.material=ShaderMaterial.new()
	view.material.shader=preload("res://shaders/attune_crystal.gdshader")
	view.hide()
	add_child(view)
	active.append({"flight":flight,"unit":unit,"time":-1.0,"slot":field.reserve_center(unit.side,flight.slot),
		"side":-1.0 if unit.side else 1.0,"shards":[],"view":view,"spin":rng.randf()*TAU})

func clear():
	for e in active: e.view.queue_free()
	active.clear()
	redraw()

func redraw():
	queue_redraw()
	ground.queue_redraw()
	light.queue_redraw()

func advance():
	if !active: return
	field.dirty=true
	for i in range(active.size()-1,-1,-1):
		var e=active[i]
		if !field.flights.active.any(func(f): return is_same(f,e.flight)):
			e.view.queue_free()
			active.remove_at(i)
			continue
		if e.flight.wait>0: continue
		var before=maxf(e.time,0)
		e.time=e.flight.age
		if before<HIT and e.time>=HIT: burst(e)
		for s in e.shards: fall(s,e.time-before)
		pose(e)
	redraw()

# Осколок лежит в объёме: точка на поле и высота над ним. Падая, отскакивает.
func fall(s,delta):
	s.age+=delta
	s.rise-=GRAVITY*delta
	s.pos+=s.way*delta
	s.height+=s.rise*delta
	if s.height<0:
		s.height=0.0
		s.rise=absf(s.rise)*s.bounce
		s.way*=.55
		s.turn*=.5
	s.angle+=s.turn*delta

func burst(e):
	var travel=signf(e.slot.x-e.unit.pos.x)
	# Если резерв полон, прибавки нет и удар слабее.
	for i in SHARDS/2 if e.flight.full else SHARDS:
		# Осколки летят от чисел Энергии к краю поля.
		var way=(Vector2.from_angle(rng.randf()*TAU)*Vector2(1.1,.5)+Vector2(travel*.35,e.side*.75))*rng.randf_range(60,230)
		if way.y*e.side<0: way.y*=-.5
		e.shards.append({"pos":e.slot,"height":2.0,"way":way,"rise":rng.randf_range(60,200),"age":0.0,"life":rng.randf_range(.35,.75),
			"size":rng.randf_range(2.6,7.5) if i%4 else rng.randf_range(7,11),"tint":GOLD if rng.randf()<.3 else CYAN,
			"axis":Vector3(rng.randf()-.5,rng.randf()-.5,rng.randf_range(.1,.5)).normalized(),
			"angle":rng.randf()*TAU,"turn":rng.randf_range(-16,16),"bounce":rng.randf_range(.3,.5)})

# Середина портрета. Цифры карты остаются открытыми.
func portrait(e):
	return e.unit.pos+Vector2(0,e.side*17)

func flown(moment):
	return pow(clampf((moment-GO)/(HIT-GO),0,1),2.1)

# Точка на поле и высота кристалла.
func place(e,moment):
	var from=portrait(e)
	var u=flown(moment)
	var back=(e.slot-from).normalized()*-20*smoothstep(READY,GO,moment)
	return {"pos":(from+back*(1-u)).lerp(e.slot,u),"height":7*smoothstep(0,GO,moment)+30*sin(PI*u) if u<1 else 0.0}

func screen(q):
	return q.pos-Vector2(0,q.height*LIFT)

func pose(e):
	var t=e.time
	e.view.visible=t>.06 and t<HIT
	if !e.view.visible: return
	var u=flown(t)
	var turn=clampf((t-GO)/(HIT-GO),0,1)
	var click=(t-READY)/.05
	var size=lerpf(39*smoothstep(.06,READY,t)*(1+.14*exp(-click*click)),27,u*u)
	e.view.position=screen(place(e,t))-Vector2.ONE*size
	e.view.size=Vector2.ONE*size*2
	var aim=(e.slot-portrait(e)).angle()-PI*.5
	var lean=lerpf(.25*sin(t*9),aim,smoothstep(READY,GO,t))
	e.view.material.set_shader_parameter("rot",Basis(Vector3.BACK,lean)*Basis(Vector3.RIGHT,.42*(1-turn))*Basis(Vector3.UP,e.spin+t*5+turn*9))
	e.view.material.set_shader_parameter("heat",.38*exp(-click*click*2.8)+.08*turn)

static func recoil(age,hit,speed,fade):
	return age/hit if age<hit else cos((age-hit)*speed)*exp(-(age-hit)*fade)

# Карту прижимает, пока кристалл собирается, и отбрасывает при броске. Соседей на скамейке толкает.
func push(unit):
	var total=Vector2.ZERO
	for e in active:
		var t=e.time
		if t<0 or unit.side!=e.unit.side: continue
		if is_same(unit,e.unit):
			if t<GO: total+=(Vector2(sin(t*70),cos(t*57))*1.5+Vector2(0,e.side*4))*smoothstep(0,GO,t)
			else: total+=(portrait(e)-e.slot).normalized()*24*recoil(t-GO,.035,19,8)
		elif unit.lane<0:
			var gap=unit.pos.x-e.unit.pos.x
			var late=t-GO-absf(gap)/2600
			if late>0: total.x+=signf(gap)*9*clampf(1.4-absf(gap)/420,0,1)*recoil(late,.04,17,9)
	return total

func squash(unit):
	for e in active:
		if !is_same(unit,e.unit) or e.time<0: continue
		if e.time<GO: return 1-.07*smoothstep(0,GO,e.time)
		return 1-.07*cos((e.time-GO)*22)*exp(-(e.time-GO)*9)
	return 1.0

# Счётчик Энергии вздрагивает от удара.
func jolt(side):
	var total=Vector2.ZERO
	for e in active:
		if e.unit.side!=side or e.time<HIT: continue
		var late=e.time-HIT
		total+=(e.slot-portrait(e)).normalized()*(5 if e.flight.full else 8)*cos(late*36)*exp(-late*11)
	return total

func ellipse(layer,p,size,opacity):
	layer.draw_set_transform(p,0,Vector2(1,.6))
	layer.draw_circle(Vector2.ZERO,size,Color(0,0,.02,opacity),true,-1,true)
	layer.draw_set_transform(Vector2.ZERO)

func draw_ground():
	for e in active:
		if e.time>.05 and e.time<HIT:
			var q=place(e,e.time)
			var p=q.pos+Vector2(q.height*.25+5,q.height*.32+9)
			for i in 4: ellipse(ground,p,17*(1+q.height/260)*(1.25-.22*i),.26/(1+q.height/90))
		for s in e.shards:
			if s.age<s.life: ellipse(ground,s.pos+Vector2(s.height*.25+1,s.height*.3+2),s.size*.8,.5*(1-s.age/s.life)/(1+s.height/50))

func streak(from,to,width,tint,opacity):
	var way=to-from
	light.draw_set_transform((from+to)*.5,way.angle())
	light.draw_texture_rect(field.white_pixel,Rect2(-way.length()*.62,-width,way.length()*1.24,width*2),false,Color(tint,opacity))
	light.draw_set_transform(Vector2.ZERO)

func spot(p,size,tint,opacity):
	light.draw_texture_rect(field.white_pixel,Rect2(p-size,size*2),false,Color(tint,opacity))

func draw_light():
	for e in active:
		var t=e.time
		if t<0: continue
		if t<HIT:
			var p=screen(place(e,t))
			var click=(t-READY)/.05
			spot(p,Vector2.ONE*54,CYAN,.26*smoothstep(0,GO,t))
			spot(p,Vector2.ONE*95,CYAN,.42*exp(-click*click))
			if t>GO:
				var tail=screen(place(e,t-.045))
				streak(tail,p,16,CYAN,.8)
				streak(tail.lerp(p,.4),p,7,Color.WHITE,.7)
			continue
		var late=t-HIT
		var power=.55 if e.flight.full else 1.0
		# Свет ложится низко и вширь, числа остаются читаемыми.
		spot(e.slot+Vector2(0,e.side*6),Vector2(95,47),CYAN,.75*exp(-late*10)*power)
		spot(e.slot,Vector2.ONE*26,Color.WHITE,.95*exp(-late*14)*power)
		spot(e.slot,Vector2.ONE*17,CYAN,.75*exp(-late*3.2)*power)

# Осколок — вытянутый октаэдр. Каждая грань освещена отдельно.
static func draw_shard(layer,p,size,basis,tint,opacity):
	var points=CORNERS.map(func(c): return basis*c)
	for cap in 2:
		for i in 4:
			var a=points[cap]
			var b=points[2+i]
			var c=points[2+(i+1)%4]
			var normal=(b-a).cross(c-a).normalized()
			if normal.dot(a+b+c)<0: normal=-normal
			if normal.z<=0: continue
			var lit=maxf(0,normal.dot(Vector3(-.5,-.7,.52)))
			var color=tint.darkened(.62).lerp(tint,minf(1,lit*1.25)).lerp(Color.WHITE,pow(lit,7)*.95)
			color.a=opacity
			layer.draw_primitive(PackedVector2Array([p+Vector2(a.x,a.y)*size,p+Vector2(b.x,b.y)*size,p+Vector2(c.x,c.y)*size]),
				PackedColorArray([color,color,color]),PackedVector2Array())

func _draw():
	for e in active:
		var t=e.time
		if t<0: continue
		if t>.05 and t<GO+.03:
			# Кристалл висит над портретом и бросает на него тень.
			var p=place(e,t).pos+Vector2(7,13)
			for i in 5: ellipse(self,p,19*smoothstep(.05,.25,t)*(1.3-.18*i),.13)
		if t<READY:
			for i in GATHER:
				var k=(t-.012*i)/.19
				if k<=0 or k>=1: continue
				var a=i*2.39996+e.spin
				var p=portrait(e)+Vector2.from_angle(a+k*1.6)*Vector2(86,70)*(1-k*k)-Vector2(0,9*k)
				draw_shard(self,p,(4+i%4*1.6)*smoothstep(0,.25,k),Basis(Vector3(cos(a),sin(a),.6).normalized(),t*15+i),CYAN if i%3 else GOLD,smoothstep(0,.2,k))
		for s in e.shards:
			if s.age>=s.life: continue
			var left=1-smoothstep(s.life*.6,s.life,s.age)
			draw_shard(self,s.pos-Vector2(0,s.height*LIFT),s.size*(.45+.55*left),Basis(s.axis,s.angle),s.tint,left)
