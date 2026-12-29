extends Node2D

# Щит: четыре кованые скобы защёлкиваются на углах карты. Удар срывает их
# и сжигает от места попадания, в конце раунда и при Безмолвии замки отщёлкиваются и скобы опадают.
# Запас вокруг скоб для теней и свечения.
const MARGIN=80.0
# Скобы вылетают заранее и садятся вместе с попаданием эмблемы.
const LEAD=.24
# Верхняя пара садится первой, нижняя следом. Левая и правая всегда вместе.
const BEAT=.07
const SETTLE=.9
const BREAK_TIME=1.25
const EXPIRE_TIME=.74
# Следующее действие не ждёт, пока догорят скобы и погаснут искры.
const HOLD=.55
const HOT=Color("ffd884")
const EMBERS=70
var field
var effects=[]
var views=[]
# Искры и обломки выше остальных эффектов карты.
var debris=Node2D.new()
var rng=RandomNumberGenerator.new()

func _ready():
	debris.z_index=11
	debris.draw.connect(draw_debris)
	add_child(debris)

func find(unit):
	for e in effects:
		if e.gone<0 and is_same(e.unit,unit): return e
	return null

func clear():
	effects.clear()
	for view in views: view.hide()
	debris.queue_redraw()

func breaking():
	return effects.filter(func(e): return e.gone>=0 and !e.expire)

func blocking():
	return effects.any(func(e): return e.gone>=0 and e.gone<HOLD and !e.expire)

# Вспышка попадания по бойцу не нужна, если удар принял Щит.
func flashing(unit):
	return effects.any(func(e): return e.gone>=0 and e.gone<.24 and !e.expire and is_same(e.unit,unit))

func half(u):
	return Vector2(field.card_width(u),field.unit_height(u))*.5+Vector2.ONE*field.RIM

func toward(u):
	return Vector2(0,1 if u.side else -1)

func alive(unit):
	return unit.life>0 and field.game.units.any(func(u): return is_same(u,unit))

func add(unit):
	var e={"unit":unit,"age":-LEAD,"gone":-1.0,"expire":false,"seed":rng.randf(),
		"center":field.unit_center(unit),"half":half(unit),"wide":unit.wide,
		"sparks":[],"chips":[],"throw":[]}
	effects.append(e)
	return e

func arriving(unit):
	for f in field.flights.active:
		if f.get("barrier",false) and f.hide_barrier and is_same(f.target,unit):
			return f.wait+(field.flights.landing_age(f)-f.age)*f.duration_scale
	return 0.0

func advance(delta):
	for unit in field.game.units:
		if !unit.barrier or unit.life<=0 or field.entrance.hidden(unit) or find(unit)!=null: continue
		if arriving(unit)<=LEAD: add(unit)
	if !effects: return
	var moving=false
	for i in range(effects.size()-1,-1,-1):
		var e=effects[i]
		if e.gone<0 and (!e.unit.barrier or !alive(e.unit)): release(e)
		var before=e.age
		e.age+=delta
		if e.gone>=0: e.gone+=delta
		elif before<0 and e.age>=0: land(e)
		if e.gone>=0 or before<SETTLE: moving=true
		if e.gone>=(EXPIRE_TIME if e.expire else BREAK_TIME): effects.remove_at(i)
	# Спокойный Щит не перерисовывает поле, блик движется в шейдере.
	if moving: field.dirty=true

func land(e):
	for x in [-1,1]:
		for y in [-1,1]:
			var s=Vector2(x,y)
			for i in 7:
				spark(e,e.half*s,Vector2.from_angle(s.angle()+rng.randf_range(-1.1,1.1))*rng.randf_range(90,330),
					rng.randf_range(.2,.45),0.0 if y<0 else BEAT)

func shatter(unit):
	var e=find(unit)
	if e==null: e=add(unit)
	e.gone=0.0
	e.center=field.unit_center(unit)
	e.half=half(unit)
	e.sparks.clear()
	var to=toward(unit)
	for i in 26:
		var angle=(to if i%2 else -to).angle()+rng.randf_range(-1.6,1.6)
		spark(e,to*e.half.y+Vector2(rng.randf_range(-24,24),0),Vector2.from_angle(angle)*rng.randf_range(140,560),rng.randf_range(.22,.55))
	for i in 4: e.throw.append({"reach":rng.randf_range(9,15),"turn":rng.randf_range(.10,.22)})
	# Тлеющие хлопья отрываются там, куда дошёл огонь, и тянутся вверх.
	for i in EMBERS:
		var along=rng.randf_range(-1,1)
		var from=[Vector2(along,-1),Vector2(1,along),Vector2(along,1),Vector2(-1,along)][i%4]*e.half
		var away=(from-to*e.half.y).length()/(e.half.length()*2)
		e.sparks.append({"from":from,"velocity":Vector2(rng.randf_range(-45,45),rng.randf_range(-120,-25))+from.normalized()*30,
			"life":rng.randf_range(.3,.6),"delay":.08+away*.45+rng.randf()*.12,"fall":-40.0,
			"color":Color("ff8a2a").lerp(Color("ffe08a"),rng.randf())})
	for i in 10:
		var t=rng.randf_range(-.8,.8)
		var p=[Vector2(t,-1),Vector2(1,t),Vector2(t,1),Vector2(-1,t)][rng.randi()%4]*e.half
		var points=PackedVector2Array()
		for j in 4: points.append(Vector2.from_angle(j*PI*.5+rng.randf()*.9)*rng.randf_range(2.5,6.5))
		e.chips.append({"points":points,"from":p,"velocity":p.normalized()*rng.randf_range(80,230)-to*60,
			"spin":rng.randf_range(-12,12),"tilt":rng.randf_range(8,18),"life":rng.randf_range(.4,.7)})
	field.dirty=true

func release(e):
	e.gone=0.0
	e.expire=true
	e.sparks.clear()
	for x in [-1,1]:
		for y in [-1,1]:
			for i in 2: spark(e,e.half*Vector2(x,y),Vector2(x*rng.randf_range(30,90),y*rng.randf_range(20,70)),.25,.04)

func spark(e,from,velocity,life,delay=0.0):
	e.sparks.append({"from":from,"velocity":velocity,"life":life,"delay":delay,"fall":310.0,"color":HOT.lerp(Color.WHITE,rng.randf()*.6)})

# Посадка прижимает карту, удар отталкивает её от противника. Вбок карта не сдвигается.
func push(unit):
	var out=Vector2.ZERO
	for e in effects:
		if !is_same(e.unit,unit) or e.expire: continue
		if e.gone>=0: out-=toward(unit)*10*exp(-e.gone*9)*sin(minf(e.gone*30,PI*.5)+e.gone*22)
		elif e.age>0: out+=Vector2.DOWN*lerpf(2.0,4.0,unit.wide)*dip(e.age)
	return out

func squash(unit):
	var e=find(unit)
	return 1.0 if e==null or e.age<0 else 1.0-.035*dip(e.age)

# Одно плавное нажатие без раскачки.
func dip(t):
	return minf(t/.035,1.0)*exp(-t*13)

# Насколько скобы оторвались от карты после удара.
func torn(e):
	return 1-exp(-e.gone*14) if e.gone>=0 and !e.expire else 0.0

func corners(e):
	var out=[]
	for i in 4:
		var s=Vector2(-1 if i%2==0 else 1,-1 if i<2 else 1)
		var t=e.age-(0.0 if s.y<0 else BEAT)
		var shift=Vector2.ZERO
		var turn=0.0
		var alpha=smoothstep(-LEAD,-LEAD*.5,t)
		if t<0:
			var k=clampf(-t/LEAD,0,1)
			shift=s*lerpf(56,78,e.wide)*k*k
			turn=s.x*s.y*.5*k
		if e.gone>=0 and e.expire:
			var fall=maxf(0,e.gone-.14)
			var unlock=smoothstep(0,.10,e.gone)
			shift=s*11*unlock+Vector2(s.x*26*fall,210*fall*fall)
			turn=s.x*(.10*unlock+1.1*fall)
			alpha=1-smoothstep(.30,.72,e.gone)
		elif e.gone>=0:
			shift=s*e.throw[i].reach*torn(e)+Vector2(0,14*e.gone*e.gone)
			turn=s.x*s.y*e.throw[i].turn*torn(e)
			alpha=1-smoothstep(.75,.85,e.gone)
		out.append(Vector4(shift.x,shift.y,turn,alpha))
	return out

# Что показать сейчас. Прогноз рисует готовые скобы без анимации.
func shown():
	if field.prediction==null: return effects
	var list=[]
	for i in field.game.units.size():
		var result=field.prediction.units[i]
		if result.life<=0 or !result.barrier: continue
		var unit=field.game.units[i]
		var e=find(unit)
		list.append(e if e!=null else {"unit":unit,"age":SETTLE,"gone":-1.0,"expire":false,"seed":i*.317,"wide":unit.wide})
	return list

# Вызывается вместе с перерисовкой поля.
func refresh():
	var list=shown()
	while views.size()<list.size(): views.append(make_view())
	for i in views.size():
		var view=views[i]
		view.visible=i<list.size()
		if !view.visible: continue
		var e=list[i]
		# Сорванные скобы остаются там, где пришёлся удар. Снятые держатся карты, пока она жива.
		if e.gone<0 or (e.expire and alive(e.unit)):
			e.center=field.unit_center(e.unit)
			e.half=half(e.unit)
			e.wide=e.unit.wide
		# Прямоугольник растёт вслед за скобами, иначе его край срежет улетевшие.
		var places=corners(e)
		var reach=0.0
		for c in places:
			if c.w>0: reach=maxf(reach,maxf(absf(c.x),absf(c.y)))
		var size=e.half+Vector2.ONE*(MARGIN+reach*1.3)
		view.position=e.center-size
		view.size=size*2
		view.z_index=10 if e.gone>=0 else 0
		var data=view.material
		data.set_shader_parameter("half_size",e.half)
		data.set_shader_parameter("mid",size)
		data.set_shader_parameter("flip",-toward(e.unit).y)
		data.set_shader_parameter("age",e.age)
		data.set_shader_parameter("gone",e.gone)
		data.set_shader_parameter("expire",float(e.expire))
		data.set_shader_parameter("seed",e.seed)
		data.set_shader_parameter("corner",places)
		data.set_shader_parameter("high",10*torn(e))
		data.set_shader_parameter("melt",smoothstep(.04,.80,e.gone) if !e.expire else 0.0)
	debris.queue_redraw()

func make_view():
	var view=ColorRect.new()
	view.mouse_filter=Control.MOUSE_FILTER_IGNORE
	view.material=ShaderMaterial.new()
	view.material.shader=preload("res://shaders/shield_brackets.gdshader")
	add_child(view)
	return view

func draw_debris():
	if field.prediction!=null: return
	for e in effects:
		var time=e.gone if e.gone>=0 else e.age
		for s in e.sparks:
			var t=time-s.delay
			if t<0 or t>=s.life: continue
			var slow=exp(-t*4.0)
			var p=e.center+s.from+s.velocity*(1-slow)/4.0+Vector2(0,s.fall*t*t)
			var tip=(s.velocity*slow+Vector2(0,2*s.fall*t))*.018+Vector2(.6,0)
			var color=Color(s.color,1-smoothstep(s.life*.5,s.life,t))
			debris.draw_line(p-tip,p+tip,Color(color,color.a*.25),4.2,true)
			debris.draw_line(p-tip,p+tip,color,1.4,true)
		for chip in e.chips: draw_chip(e,chip)

# Обломок кувыркается: сжимается по одной оси, показывает торец и ловит блик.
func draw_chip(e,chip):
	var t=e.gone
	if t>=chip.life: return
	var p=e.center+chip.from+chip.velocity*(1-exp(-t*2.6))/2.6+Vector2(0,380*t*t)
	var fade=1-smoothstep(chip.life*.55,chip.life,t)
	var flat=cos(chip.tilt*t)
	var turned=Transform2D(chip.spin*t,Vector2.ZERO)*Transform2D(Vector2(1,0),Vector2(0,flat if absf(flat)>.2 else .2),Vector2.ZERO)
	var light=.5+.5*flat
	var tone=Color("7a3d08").lerp(Color("f0ab38"),minf(1,light*1.5)).lerp(Color("fff3c4"),pow(light,6)*.85)
	for layer in [[Vector2(5,9)*(1+t*2.2),Color(0,0,.02,.32*fade)],[Vector2(.8,2.4),Color(Color("5a2806"),fade)],[Vector2.ZERO,Color(tone,fade)]]:
		var points=PackedVector2Array()
		for v in chip.points: points.append(p+layer[0]+turned*v)
		debris.draw_primitive(points,PackedColorArray([layer[1],layer[1],layer[1],layer[1]]),PackedVector2Array())
