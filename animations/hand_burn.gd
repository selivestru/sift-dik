extends Node2D

# Карта не поместилась в руку. Как в Legends of Runeterra: она выходит из колоды в центр поля
# её рассекает огненная трещина, пламя съедает обе половины, остаются искры.
# Карта соперника сгорает рубашкой вверх: игрок не должен узнать, что тот потерял.
const Card=preload("res://ui/cards/card.gd")
const LIGHT=preload("res://shaders/flight_glow.gdshader")
const FIRE=preload("res://shaders/hand_burn.gdshader")
# Подъём и переворот считает card_draw.gd, после короткой паузы карта загорается.
const IGNITE=.82
const BURN=.32
# Созданная или возвращённая карта сначала вырастает на месте бойца, чтобы было видно, откуда она.
const FIELD_IGNITE=1.20
const FIELD_GROW=.35
const FIELD_MOVE=Vector2(.45,1.0)
const FIELD_ZOOM=.52
# Карта исчезла, следующее действие можно начинать. Искры догорают сами.
const GONE=IGNITE+BURN
# Сколько ещё догорают искры.
const TAIL=.75
const SPARKS=34
const FRONT=330.0
const GOLD=Color("ffd35a")
const PALE=Color("fff6cf")
const EMBER=Color("ff8a3c")
var active=[]
var lights=Node2D.new()
var rng=RandomNumberGenerator.new()
@onready var field=get_parent()

func _ready():
	z_index=101
	lights.z_index=1
	lights.material=ShaderMaterial.new()
	lights.material.shader=LIGHT
	lights.draw.connect(draw_lights)
	add_child(lights)

# Источник есть у добора способностью. Без него это добор в начале раунда: он ждёт своей очереди в переходе.
func start(side,kind,grants,source,from_field):
	var f={"side":side,"kind":kind,"grants":grants,"source":source,"age":0.0,"ignite":IGNITE,"halves":[],"sparks":[]}
	if from_field:
		f.from=field.unit_center(source)
		f.ignite=FIELD_IGNITE
		f.wait=field.departure_wait(source)
	else:
		f.wait=field.RoundIntro.DRAW_START[side] if source==null else field.flights.burn_wait(source)
	active.append(f)
	field.dirty=true

# Карта с поля ещё не сгорела: следующее действие ждёт.
func creating():
	return active.any(func(f): return f.has("from") and f.age<f.ignite+BURN)

# Сколько ждать карт с поля, появившихся при смене раунда.
func field_hold():
	var result=0.0
	for f in active:
		if f.has("from"): result=maxf(result,f.wait+f.ignite+BURN-f.age)
	return result

func clear():
	for f in active: drop(f)
	active.clear()
	redraw()

func drop(f):
	field.card_draw.drop_shadow(f)
	for half in f.halves: half.queue_free()
	f.halves=[]

func redraw():
	queue_redraw()
	lights.queue_redraw()

# Ещё не вышла из колоды: счётчик на экране её учитывает.
func leaving_deck(side):
	return active.filter(func(f): return f.wait>0 and f.side==side and f.source!=null and !f.has("from")).size()

func from_source(source):
	return active.filter(func(f): return is_same(f.source,source)).size()

func running(source):
	return active.any(func(f): return is_same(f.source,source) and f.age<f.ignite+BURN)

func card_at(point):
	for f in active:
		if f.halves and f.age<f.ignite+BURN*.5 and !f.halves[0].face_down and Rect2(-173,-250,346,504).has_point(f.halves[0].to_local(point)): return f.halves[0]
	return null

func make_half(f,side):
	var card=Card.new()
	card.setup(f.kind)
	card.face_down=f.side==1
	card.grants=f.grants
	if f.grants.any(func(grant): return grant.power or grant.health):
		var stats=Vector2i(card.data.attack,card.data.health)
		for grant in f.grants: stats+=Vector2i(grant.power,grant.health)
		card.current=stats
	add_child(card)
	f.halves.append(card)
	if side: card.material=fire_material(side)
	return card

func fire_material(side):
	var result=ShaderMaterial.new()
	result.shader=FIRE
	result.set_shader_parameter("side",side)
	return result

func advance(delta):
	if !active: return
	# Партия кончилась на этом доборе, перехода не будет.
	if field.game.ending: active=active.filter(func(f): return f.wait<=0)
	for f in active:
		# Бойцы гибнут после добора раунда, поэтому их карты ждут конца перехода.
		if f.has("from") and field.intro: continue
		if f.wait>0:
			f.wait-=delta
			if f.wait>0: continue
			field.dirty=true
		else:
			if f.age==0 and !f.has("from"): field.sounds.draw_card(f.side)
			f.age+=delta
		if f.age<f.ignite:
			if f.has("from"): appear(f)
			else: rise(f)
		elif f.age<f.ignite+BURN: burn(f)
		else: drop(f)
	active=active.filter(func(f): return f.age<f.ignite+BURN+TAIL)
	redraw()

func rise(f):
	if !f.halves: make_half(f,0)
	var draw=field.card_draw
	var t=minf(f.age/field.RoundIntro.DRAW_TIME[f.side],draw.LEAVE[f.side])
	draw.place(f.halves[0],f.side,t,field.DECK_POS[f.side],draw.CENTER,0.0,draw.DECK_ZOOM,f)

func appear(f):
	if !f.halves: make_half(f,0)
	var draw=field.card_draw
	var move=smoothstep(FIELD_MOVE.x,FIELD_MOVE.y,f.age)
	f.halves[0].position=f.from.lerp(draw.CENTER,move)
	f.halves[0].scale=Vector2.ONE*lerpf(FIELD_ZOOM*smoothstep(0,FIELD_GROW,f.age),draw.SHOW_ZOOM[f.side],move)

# Половины расходятся в стороны от трещины, а огонь движется от неё к углам.
func burn(f):
	if !f.sparks: ignite(f)
	var t=(f.age-f.ignite)/BURN
	var zoom=field.card_draw.SHOW_ZOOM[f.side]
	var front=5.0*smoothstep(0,.12,t)+FRONT*pow(t,1.7)
	var apart=3*smoothstep(0,.2,t)+26*t*t
	for i in 2:
		var side=1.0 if i else -1.0
		var card=f.halves[i]
		card.position=field.card_draw.CENTER+Vector2(.846,.533)*side*apart
		card.rotation=-side*.035*t
		card.scale=Vector2.ONE*zoom*(1+.05*t)
		card.skew=0.0
		card.material.set_shader_parameter("front",front)
		card.material.set_shader_parameter("hole",FRONT*pow(clampf((t-.5)/.5,0,1),1.4))
		card.material.set_shader_parameter("seam",apart*2.2/zoom)
		card.material.set_shader_parameter("cold",smoothstep(.02,.25,t))
	field.card_draw.fade_shadow(f,1-smoothstep(0,.6,t))

func ignite(f):
	# При долгом кадре карта могла загореться раньше, чем показалась.
	if !f.halves: make_half(f,0)
	f.halves[0].face_down=f.side==1
	f.halves[0].material=fire_material(-1.0)
	make_half(f,1.0)
	# Щепки вылетают вдоль трещины, быстро тормозят и медленно оседают.
	for i in SPARKS:
		var along=rng.randf_range(-1,1)
		f.sparks.append({"pos":Vector2(-95,150)*along+Vector2(rng.randf_range(-60,60),rng.randf_range(-20,20)),
			"velocity":Vector2(rng.randf_range(-420,420),rng.randf_range(-260,300)),
			"size":Vector2(rng.randf_range(7,30),rng.randf_range(1.6,4.6)),
			"angle":rng.randf_range(-.45,.45),"spin":rng.randf_range(-1.6,1.6),
			"birth":BURN*rng.randf_range(.1,.7),"life":rng.randf_range(.4,.8)})

func _draw():
	var center=field.card_draw.CENTER
	for f in active:
		for spark in f.sparks:
			var age=f.age-f.ignite-spark.birth
			if age<=0 or age>=spark.life: continue
			var t=age/spark.life
			var travel=(1-exp(-age*7.0))/7.0
			var pos=center+spark.pos+spark.velocity*travel+Vector2(0,34*age*age)
			var axis=Vector2.from_angle(spark.angle+spark.spin*travel*4)*spark.size.x*(1-.5*t)
			var normal=axis.normalized().orthogonal()*spark.size.y*(1-.6*t)
			var tint=Color(PALE.lerp(GOLD,smoothstep(0,.4,t)).lerp(EMBER,smoothstep(.5,1,t)),1-smoothstep(.65,1,t))
			draw_primitive(PackedVector2Array([pos-axis,pos+normal,pos+axis*.7,pos-normal]),PackedColorArray([tint,tint,tint,tint]),PackedVector2Array())

func glow(p,extent,tint,opacity):
	if opacity>0: lights.draw_texture_rect(field.white_pixel,Rect2(p-extent,extent*2),false,Color(tint,opacity))

# Вспышка разгорается вместе с пламенем и гаснет столбом света под картой.
func draw_lights():
	var center=field.card_draw.CENTER
	for f in active:
		var age=f.age-f.ignite
		if age<=0: continue
		var power=smoothstep(BURN*.1,BURN*.75,age)*pow(1-clampf((age-BURN*.8)/.34,0,1),1.6)
		glow(center+Vector2(12,-30),Vector2(330,370),EMBER,.6*power)
		glow(center+Vector2(18,-45),Vector2(230,270),GOLD,.95*power)
		glow(center+Vector2(20,-55),Vector2(135,160),PALE,power)
		for i in 3: glow(center+Vector2([-46,8,44][i],70+[10,40,0][i]),Vector2(62,270),GOLD,.5*power)
