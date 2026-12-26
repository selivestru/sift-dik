extends Node2D

# Бойцу не хватило места после боя: огненная трещина рассекает его карточку прямо на поле,
# половины сгорают. Огонь тот же, что у карты, не поместившейся в руку.
const FIRE=preload("res://shaders/hand_burn.gdshader")
const LIGHT=preload("res://shaders/flight_glow.gdshader")
const Card=preload("res://ui/cards/card.gd")
# Карточка раскаляется и дрожит, затем её рассекает.
const CUT=.20
const BURN=.36
const TAIL=.70
const SPARKS=22
# До какого расстояния от трещины доходит огонь в шейдере.
const FRONT=330.0
const ACROSS=Vector2(.846,.533)
const GOLD=Color("ffd35a")
const PALE=Color("fff6cf")
const EMBER=Color("ff8a3c")
var field
var active=[]
var lights=Node2D.new()
var rng=RandomNumberGenerator.new()

func _ready():
	lights.z_index=1
	lights.material=ShaderMaterial.new()
	lights.material.shader=LIGHT
	lights.draw.connect(draw_lights)
	add_child(lights)

func start(unit,rate=1.0):
	var size=Vector2(field.card_width(unit),field.unit_height(unit))+Vector2.ONE*2*field.RIM
	# Шейдер рассчитан на большую карту, поэтому карточку рисуем крупно и уменьшаем узел.
	var detail=FRONT/ACROSS.dot(size*.5)
	var entry={"unit":unit,"age":0.0,"rate":rate,"pos":field.unit_center(unit),"size":size,"detail":detail,"halves":[],"sparks":[]}
	for side in [-1.0,1.0]:
		var half=Node2D.new()
		half.material=ShaderMaterial.new()
		half.material.shader=FIRE
		half.material.set_shader_parameter("side",side)
		half.scale=Vector2.ONE/detail
		half.position=entry.pos
		half.draw.connect(draw_face.bind(half,unit,size,detail))
		add_child(half)
		entry.halves.append(half)
	for i in SPARKS:
		entry.sparks.append({"pos":Vector2(-.533,.846)*rng.randf_range(-.5,.5)*size.y,
			"velocity":ACROSS*rng.randf_range(90,260)*(1 if i%2 else -1)+Vector2(rng.randf_range(-50,50),rng.randf_range(-110,50)),
			"size":Vector2(rng.randf_range(3,11),rng.randf_range(.8,2.0)),
			"angle":rng.randf()*TAU,"spin":rng.randf_range(-3,3),
			"birth":BURN*rng.randf_range(0,.6),"life":rng.randf_range(.3,.65)})
	active.append(entry)
	redraw()

# Карточка ещё не сгорела: соседи и следующее действие ждут.
func blocking():
	return active.any(func(e): return e.age<CUT+BURN)

func unit_at(p):
	for e in active:
		if e.age<CUT+BURN*.5 and Rect2(e.pos-e.size*.5,e.size).has_point(p): return e.unit
	return null

func clear():
	for e in active: drop(e)
	active.clear()
	redraw()

func drop(e):
	for half in e.halves:
		half.hide()
		half.queue_free()
	e.halves=[]

func redraw():
	queue_redraw()
	lights.queue_redraw()

func advance(delta):
	if !active: return
	for e in active:
		e.age+=delta*e.rate
		if e.age>=CUT+BURN: drop(e)
		else: cut(e)
	active=active.filter(func(e): return e.age<CUT+BURN+TAIL)
	redraw()

func cut(e):
	var warm=smoothstep(0,CUT,e.age)
	var t=clampf((e.age-CUT)/BURN,0,1)
	var shake=Vector2(sin(e.age*171),cos(e.age*143))*1.8*warm*(1-smoothstep(0,.15,t))
	var apart=2*smoothstep(0,.12,t)+15*t*t
	# До разреза светится только сама трещина.
	var front=4.0*warm+FRONT*pow(t,1.7)
	for i in 2:
		var side=1.0 if i else -1.0
		var half=e.halves[i]
		half.position=e.pos+shake+ACROSS*side*apart
		half.rotation=-side*.06*t
		half.material.set_shader_parameter("front",front)
		half.material.set_shader_parameter("hole",FRONT*pow(clampf((t-.5)/.5,0,1),1.4))
		half.material.set_shader_parameter("seam",apart*2.2*e.detail)
		half.material.set_shader_parameter("cold",smoothstep(.02,.25,t))

# Та же карточка, что рисует поле, в увеличенных координатах.
func draw_face(half,unit,size,detail):
	var frame=Rect2(-size*.5*detail,size*detail)
	var border=field.UNIT_BORDER*detail
	var style=StyleBoxFlat.new()
	style.bg_color=field.GOLD
	style.set_corner_radius_all(roundi(field.UNIT_RADIUS*detail))
	half.draw_style_box(style,frame)
	var inner=frame.grow(-border)
	var height=field.stat_height(unit.wide)
	var rail=field.stat_rail(Rect2(inner.position/detail,inner.size/detail),unit.side,unit.wide)
	var art=inner
	art.size.y-=height*detail
	if !unit.side: art.position.y+=height*detail
	half.draw_texture_rect_region(field.portraits[unit.card_id],art,field.portrait_crop(unit,art.size/detail))
	half.draw_rect(Rect2(rail.position*detail,rail.size*detail),Color("987348"))
	var data=field.game.card_data(unit.card_id)
	var font=Card.Fonts.display
	var font_size=roundi(21*detail)
	for i in 2:
		var cell=field.stat_cell(rail,unit.wide,i)
		cell=Rect2(cell.position*detail,cell.size*detail)
		half.draw_rect(cell,Color("9f263e") if i else Color("bc6013"))
		var value=unit.life if i else unit.power
		var baseline=cell.get_center().y+(font.get_ascent(font_size)-font.get_descent(font_size))*.5
		half.draw_string(font,Vector2(cell.position.x,baseline),str(value),HORIZONTAL_ALIGNMENT_CENTER,cell.size.x,font_size,
			Card.stat_color(value,data.health if i else data.attack))
	half.draw_rect(Rect2(rail.get_center().x*detail-border*.5,rail.position.y*detail,border,rail.size.y*detail),field.GOLD)

func _draw():
	for e in active:
		for spark in e.sparks:
			var age=e.age-CUT-spark.birth
			if age<=0 or age>=spark.life: continue
			var t=age/spark.life
			var travel=(1-exp(-age*6.0))/6.0
			var pos=e.pos+spark.pos+spark.velocity*travel+Vector2(0,60*age*age)
			var axis=Vector2.from_angle(spark.angle+spark.spin*travel*4)*spark.size.x*(1-.5*t)
			var normal=axis.normalized().orthogonal()*spark.size.y*(1-.6*t)
			var tint=Color(PALE.lerp(GOLD,smoothstep(0,.4,t)).lerp(EMBER,smoothstep(.5,1,t)),1-smoothstep(.65,1,t))
			draw_primitive(PackedVector2Array([pos-axis,pos+normal,pos+axis*.7,pos-normal]),PackedColorArray([tint,tint,tint,tint]),PackedVector2Array())

func glow(p,extent,tint,opacity):
	if opacity>0: lights.draw_texture_rect(field.white_pixel,Rect2(p-extent,extent*2),false,Color(tint,opacity))

func draw_lights():
	for e in active:
		var age=e.age-CUT
		if age<=0: continue
		var power=smoothstep(BURN*.1,BURN*.75,age)*pow(1-clampf((age-BURN*.8)/.3,0,1),1.6)
		glow(e.pos,e.size*.95,EMBER,.55*power)
		glow(e.pos,e.size*.62,GOLD,.8*power)
		glow(e.pos,e.size*.36,PALE,.85*power)
