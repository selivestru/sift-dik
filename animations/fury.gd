extends Node2D

# Ярость: боец убил врага своим ударом и выжил. Огненный вихрь собирается в расплавленную
# морду зверя, она взрывается, карта раскаляется и остывает. Время — секунды после касания.
# HIT совпадает с шейдером, в этот момент меняются числа.
const HIT=.80
const TAIL=1.50
# Главный удар записи приходится на 0,25 с и совпадает со взрывом. До него рёв нарастает вместе с мордой.
const SOUND=HIT-.25
# Следующий удар не ждёт последних угольков.
const RELEASE=TAIL-.25
# Сторона прямоугольника эффекта с запасом на языки пламени.
const EXTENT=360.0
const SPARKS=58
const CHUNKS=16
const RELIEF=preload("res://art/skills/fury_relief.png")
const Flights=preload("res://animations/skill_flights.gd")
const Crystal=preload("res://animations/attune_crystal.gd")
var field
var active=[]
var rng=RandomNumberGenerator.new()
var views=Node2D.new()
var front=Node2D.new()

func _ready():
	# Ниже плашек навыков, чисел урона и карт руки.
	z_index=11
	front.draw.connect(draw_front)
	add_child(views)
	add_child(front)
	if DisplayServer.get_name()!="headless": prepare()

# Видеокарта собирает шейдер при первом показе, это до 250 мс. Делаем это при появлении поля,
# а не в бою: точка с time=0 прозрачна.
func prepare():
	var view=add_view(-1.0,Vector2.ONE)
	view.draw.connect(func(): RenderingServer.frame_post_draw.connect(view.queue_free,CONNECT_ONE_SHOT),CONNECT_ONE_SHOT)

func add_view(way,size):
	var view=ColorRect.new()
	view.mouse_filter=Control.MOUSE_FILTER_IGNORE
	view.size=size
	var data=ShaderMaterial.new()
	data.shader=preload("res://shaders/fury.gdshader")
	data.set_shader_parameter("relief",RELIEF)
	data.set_shader_parameter("seed",rng.randf())
	data.set_shader_parameter("ahead",way)
	data.set_shader_parameter("extent",EXTENT)
	view.material=data
	views.add_child(view)
	return view

func start(unit):
	var view=add_view(ahead(unit),Vector2.ONE*EXTENT)
	var e={"unit":unit,"time":0.0,"view":view,"bits":[]}
	active.append(e)
	# Прибавку этой Ярости поле уже получило. Её числа ждут взрыва, а обычный звук усиления заменяет рёв.
	var bonus=field.flights.active.back()
	bonus.wait=HIT-Flights.RISE_HIT
	bonus.sounded=true
	pose(e)
	field.dirty=true

func blocking():
	return active.any(func(e): return e.time<RELEASE)

func clear():
	for e in active: e.view.queue_free()
	active.clear()
	front.queue_redraw()

func ahead(unit):
	return 1.0 if unit.side else -1.0

func half(unit):
	return Vector2(field.card_width(unit),field.unit_height(unit))*.5+Vector2.ONE*field.RIM

func finished(e):
	if e.time>=TAIL or e.unit.life<=0 or field.game.ending or field.intro: return true
	return !field.game.units.any(func(u): return is_same(u,e.unit))

func advance(delta):
	if !active: return
	field.dirty=true
	var roared=false
	for i in range(active.size()-1,-1,-1):
		var e=active[i]
		var before=e.time
		e.time+=delta
		if finished(e):
			e.view.queue_free()
			active.remove_at(i)
			continue
		if before<SOUND and e.time>=SOUND: roared=true
		if before<HIT and e.time>=HIT: burst(e)
		# Угольки поднимаются, пока морда набухает и пока карта остывает.
		var rate=60 if e.time>.4 and e.time<HIT else 42 if e.time>HIT and e.time<HIT+.55 else 0
		if rng.randf()<delta*rate: rise(e)
		for b in e.bits:
			b.age+=delta
			b.way*=exp(-b.drag*delta)
			b.way.y+=b.fall*delta
			b.pos+=b.way*delta
			b.angle+=b.turn*delta
		e.bits=e.bits.filter(func(b): return b.age<b.life)
		pose(e)
	if roared: field.sounds.play("fury")
	front.queue_redraw()

func pose(e):
	e.view.position=field.unit_center(e.unit)-Vector2.ONE*EXTENT*.5
	e.view.material.set_shader_parameter("time",e.time)
	e.view.material.set_shader_parameter("card",half(e.unit))
	e.view.material.set_shader_parameter("rail",field.stat_height(e.unit.wide))

func bit(pos,way,life,size,heat,drag,fall,solid=false):
	return {"pos":pos,"way":way,"life":life,"age":0.0,"size":size,"heat":heat,"drag":drag,"fall":fall,"solid":solid,
		"axis":Vector3(rng.randf()-.5,rng.randf()-.5,.3).normalized(),"angle":rng.randf()*TAU,"turn":rng.randf_range(-13,13)}

func rise(e):
	var h=half(e.unit)
	var p=field.unit_center(e.unit)+Vector2(rng.randf_range(-h.x,h.x),rng.randf_range(-h.y,h.y*.6))
	e.bits.append(bit(p,Vector2(rng.randf_range(-26,26),rng.randf_range(-120,-50)),rng.randf_range(.35,.75),rng.randf_range(.8,1.7),.85,1.0,-60))

func burst(e):
	var center=field.unit_center(e.unit)
	var h=half(e.unit)
	for i in SPARKS:
		var out=Vector2.from_angle(rng.randf()*TAU)
		var edge=minf(h.x/maxf(absf(out.x),.01),h.y/maxf(absf(out.y),.01))
		e.bits.append(bit(center+out*edge*.75,out*rng.randf_range(120,560)+Vector2(0,-70),rng.randf_range(.3,.75),rng.randf_range(.9,2.1),1.0,3.6,330))
	for i in CHUNKS:
		var out=Vector2.from_angle(rng.randf()*TAU)
		e.bits.append(bit(center+out*40,out*rng.randf_range(150,380)+Vector2(0,-120),rng.randf_range(.4,.7),rng.randf_range(4,8.5),.8,1.8,760,true))

# Карту трясёт всё сильнее, взрыв отбрасывает её назад.
func push(unit):
	var total=Vector2.ZERO
	for e in active:
		if !is_same(e.unit,unit): continue
		var late=maxf(0,e.time-HIT)
		var strain=smoothstep(.35,HIT,e.time)*(1-smoothstep(0,.03,late))
		total+=Vector2(sin(e.time*97),sin(e.time*79+1))*2.6*strain-Vector2(0,ahead(unit))*15*sin(late*21)*exp(-late*7)
	return total

func squash(unit):
	var total=1.0
	for e in active:
		if !is_same(e.unit,unit): continue
		var late=maxf(0,e.time-HIT)
		total*=1-.045*smoothstep(.3,HIT,e.time)*(1-smoothstep(0,.03,late))+.11*sin(late*17)*exp(-late*6)
	return total

# Та же шкала жара, что в шейдере.
func ember(h):
	return Color(smoothstep(0,.42,h),.97*pow(smoothstep(.14,1.28,h),1.45),.88*pow(smoothstep(.62,1.32,h),1.5))

func draw_front():
	for e in active:
		for b in e.bits:
			var t=b.age/b.life
			var left=1-smoothstep(.45,1,t)
			var tint=ember(b.heat*(1.1-.55*t))
			if b.solid:
				front.draw_circle(b.pos+Vector2(5,9),b.size*.8*left,Color(0,0,0,.28*left),true,-1,true)
				Crystal.draw_shard(front,b.pos,b.size*(.45+.55*left),Basis(b.axis,b.angle),tint,left)
				continue
			var tail=b.pos-b.way*.020
			var tip=b.pos+b.way*.008+Vector2(.5,0)
			front.draw_line(tail,tip,Color(tint,.26*left),b.size*3.4,true)
			front.draw_line(tail,tip,Color(tint.lerp(Color.WHITE,.35),left),b.size,true)
