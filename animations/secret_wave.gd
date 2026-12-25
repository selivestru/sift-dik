extends Node2D

# Волна крика «Выложить все секреты». Воздух у значка дрожит под гул, на главном ударе
# толстый прозрачный вал искажает поле, как линза, и отбрасывает карты.
# Временем до удара управляет полёт в hit_styles.gd, после него волна затухает сама.
const BURST=-.30
const REACH=330.0
const SPREAD=800.0
const DECAY=3.0
const TAIL=1.15
const PUSH=30.0
const DUST=72
const STREAKS=60
var field
# Секунды от главного удара. До него отрицательные.
var time=INF
var center=Vector2(640,400)
var targets=[]
var streaks=[]
var rng=RandomNumberGenerator.new()
# Пыль лежит под картами, линза — поверх всего поля.
var ground=Node2D.new()
var lens=ColorRect.new()
var puff=GradientTexture2D.new()

func _ready():
	# Ниже чисел урона и карт руки.
	z_index=11
	var ramp=Gradient.new()
	ramp.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.55),Color(1,1,1,0)])
	ramp.offsets=PackedFloat32Array([0,.45,1])
	puff.gradient=ramp
	puff.fill=GradientTexture2D.FILL_RADIAL
	puff.fill_from=Vector2(.5,.5)
	puff.fill_to=Vector2(1,.5)
	ground.show_behind_parent=true
	ground.z_as_relative=false
	ground.draw.connect(draw_dust)
	field.add_child(ground)
	field.move_child(ground,0)
	lens.material=ShaderMaterial.new()
	lens.material.shader=preload("res://shaders/secret_wave.gdshader")
	lens.mouse_filter=Control.MOUSE_FILTER_IGNORE
	lens.z_as_relative=false
	lens.z_index=95
	lens.hide()
	add_child(lens)

func active():
	return time<TAIL

func clear():
	time=INF
	refresh()

# left — сколько секунд осталось до удара.
func approach(left,start):
	if time>=0:
		center=start
		streaks.clear()
		targets=field.game.units.filter(func(u): return u.life>0).map(func(u): return {"unit":u,"pos":u.pos})
	time=-left

func strike():
	time=0.0
	for i in STREAKS:
		var way=Vector2.from_angle(rng.randf()*TAU)
		streaks.append({"pos":center+way*rng.randf_range(120,REACH),"velocity":way*rng.randf_range(200,760),
			"width":rng.randf_range(1.0,2.5),"life":rng.randf_range(.55,TAIL)})

func advance(delta):
	if !active(): return
	if time>=0: time+=delta
	refresh()

func refresh():
	lens.visible=active()
	if lens.visible:
		lens.position=field.area.position
		lens.size=field.area.size
		var data=lens.material
		data.set_shader_parameter("time",time)
		data.set_shader_parameter("front",front(time))
		# Координаты в шейдере считаются от угла прямоугольника.
		data.set_shader_parameter("center",center-field.area.position)
		data.set_shader_parameter("jolt",jolt())
	queue_redraw()
	ground.queue_redraw()
	field.dirty=true

# Радиус вала: разгон до удара, затем плавное затухание с той же скорости.
static func front(moment):
	if moment<BURST: return 0.0
	if moment<0: return REACH*pow((moment-BURST)/-BURST,2.2)
	return REACH+SPREAD*(1-exp(-moment*DECAY))

# Картинку коротко встряхивает на ударе. Само поле не сдвигается, поэтому мышь не сбивается.
func jolt():
	if time<-.35: return Vector2.ZERO
	if time<0: return Vector2(sin(time*190),cos(time*150))*1.6*smoothstep(-.35,0,time)
	return Vector2(sin(time*76+1),cos(time*63))*9*exp(-time*7.5)

# Карту отбрасывает от центра, когда до неё доходит вал.
func push(unit):
	if time<0 or !active(): return Vector2.ZERO
	for t in targets:
		if !is_same(t.unit,unit): continue
		var away=t.pos-center
		var late=clampf((away.length()-REACH)/SPREAD,0,.6)
		var age=time+log(1-late)/DECAY
		if age<=0: return Vector2.ZERO
		return away.normalized()*PUSH*(age/.05 if age<.05 else cos((age-.05)*10)*exp(-(age-.05)*5.5))
	return Vector2.ZERO

# Пыль поднимается с поля позади вала.
func draw_dust():
	if !active() or time<BURST: return
	var reach=front(time)
	var fade=(1-smoothstep(.15,TAIL,time))*smoothstep(0,140,reach)
	for i in DUST:
		var k=fposmod(i*.6180339,1.0)
		var p=center+Vector2.from_angle(i*2.39996)*maxf(0,reach-40-150*k)*(1.0 if i%3 else .72)
		var size=Vector2.ONE*(50+80*k)*(1+maxf(0,time)*1.2)
		ground.draw_texture_rect(puff,Rect2(p-size*.5,size),false,Color(Color("a9b7c6"),.30*fade*(.4+.6*k)))

func _draw():
	if !active() or time<0: return
	var slow=exp(-time*2.6)
	for s in streaks:
		if time>=s.life: continue
		var p=s.pos+s.velocity*(1-slow)/2.6
		var tip=s.velocity*slow*.035
		draw_line(p-tip,p+tip+Vector2(.5,0),Color(Color("dfe9f2"),.55*(1-smoothstep(s.life*.55,s.life,time))),s.width,true)
