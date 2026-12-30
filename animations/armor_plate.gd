extends Node2D

# Стойкость: половины герба смыкаются над портретом, цельный герб бьёт в ячейку
# здоровья и становится золотой пластиной. Удар оставляет на ней раскалённую вмятину.
# Готовую пластину рисует само поле, здесь только движение, искры и блик.
const Fonts=preload("res://ui/fonts.gd")
const LAYER=preload("res://shaders/armor_plate.gdshader")
# Движения стоят на ударах записей. Меняешь звук — сверь эти числа с ним.
# toughness_gain: 0,00 лязг половин, 0,25 удар в ячейку, 0,36 и 0,42 дребезг, звон до 0,9.
const APPROACH=.18
# От лязга до посадки. Совпадает с JOIN в шейдере.
const JOIN=.25
const RATTLES=[.11,.17]
const TIME=1.05
# Доля TIME, на которой герб садится в ячейку.
const LOCK=(APPROACH+JOIN)/TIME
# toughness_block: 0,00 глухой толчок, 0,04–0,10 нажим, 0,18 разрыв металла, треск до 0,30, звон до 0,8.
const PRESS=.10
# Совпадает с BURST в шейдере.
const BURST=.18
const CRACKLES=[.21,.24,.27,.30]
const BLOCK_TIME=.85
# Дольше следующее действие не ждёт, звон доигрывает поверх него.
const BLOCK_HOLD=.60
const MARGIN=60.0
const HOT=Color("ffd884")
const TEXT_EDGE=Color(.16,.07,0,.9)
var field
var gains=[]
var blocks=[]
var views=[]
# Искры, цифра и подпись поверх металла.
var top=Node2D.new()
var rng=RandomNumberGenerator.new()

func _ready():
	top.draw.connect(draw_top)
	add_child(top)

func clear():
	gains.clear()
	blocks.clear()
	refresh()

func gain(unit,delay):
	gains.append({"unit":unit,"age":-delay,"voiced":false,"sparks":[],"chips":[],"seed":rng.randf()})

func block(unit):
	# Стойкость может сработать ещё до конца анимации её получения.
	for list in [gains,blocks]:
		for i in range(list.size()-1,-1,-1):
			if is_same(list[i].unit,unit): list.remove_at(i)
	var e={"unit":unit,"age":0.0,"voiced":false,"sparks":[],"chips":[],"seed":rng.randf()}
	blocks.append(e)
	# Толчок только высекает искру, металл рвётся позже.
	burst(e,7,120,260)

# Искры от кромки, обращённой к противнику.
func burst(e,count,slow,fast):
	var to=toward(e.unit)
	var edge=cell(e.unit)+to*cell_half(e.unit).y
	for i in count: spark(e,edge,to.angle()+rng.randf_range(-1.7,1.7),rng.randf_range(slow,fast))

func blocking():
	return blocks.any(func(e): return e.age<BLOCK_HOLD)

func progress(unit):
	for e in gains:
		if is_same(e.unit,unit): return e.age/TIME
	return 1.0

func advance(delta):
	if !gains and !blocks: return
	for i in range(gains.size()-1,-1,-1):
		var e=gains[i]
		var before=e.age-LOCK*TIME
		e.age+=delta
		var now=e.age-LOCK*TIME
		if e.age>=TIME or !alive(e.unit): gains.remove_at(i)
		elif before<-JOIN and now>=-JOIN:
			for y in [-1,1]:
				for k in 9: spark(e,home(e.unit)+Vector2(0,y*26),y*PI*.5+rng.randf_range(-.7,.7),rng.randf_range(90,340))
		elif before<0 and now>=0:
			for k in 30:
				var way=Vector2.from_angle(rng.randf()*TAU)
				spark(e,cell(e.unit)+way*cell_half(e.unit),way.angle()+rng.randf_range(-.4,.4),rng.randf_range(90,360))
			scrap(e,cell(e.unit),5)
		else:
			for i_beat in RATTLES.size():
				if before>=RATTLES[i_beat] or now<RATTLES[i_beat]: continue
				# Дребезг выбивает искры из-под углов пластины.
				for x in [-1,1]:
					var way=Vector2(x,1 if i_beat else -1)
					for k in 4-i_beat: spark(e,cell(e.unit)+way*cell_half(e.unit),way.angle()+rng.randf_range(-.5,.5),rng.randf_range(80,220))
	for i in range(blocks.size()-1,-1,-1):
		var e=blocks[i]
		var before=e.age
		e.age+=delta
		if before<BURST and e.age>=BURST:
			burst(e,28,170,620)
			scrap(e,cell(e.unit)+toward(e.unit)*cell_half(e.unit).y,9)
		for beat in CRACKLES:
			if before<beat and e.age>=beat: burst(e,5,110,380)
		# Ушедший с поля боец эффект не держит.
		if e.age>=BLOCK_TIME or !field.game.units.any(func(u): return is_same(u,e.unit)): blocks.remove_at(i)
	voice()
	field.dirty=true

# Герб звучит, когда половины столкнулись, отклик на удар — сразу. Один звук на всех бойцов кадра.
func voice():
	var started=false
	for e in gains:
		if e.voiced or e.age<APPROACH: continue
		e.voiced=true
		# Во время перехода раунда герб не показывается.
		if !field.intro: started=true
	if started: field.sounds.play("toughness_gain")
	# Отложенный урон модель считает раньше, чем удар виден на поле.
	if field.intro and !field.intro.landed: return
	var struck=false
	for e in blocks:
		if !e.voiced:
			e.voiced=true
			struck=true
	if struck: field.sounds.play("toughness_block")

func alive(unit):
	return unit.life>0 and field.game.units.any(func(u): return is_same(u,unit))

func toward(u): return Vector2(0,1 if u.side else -1)
func cell(u): return field.unit_stat_cell(u,1).get_center()-field.unit_center(u)
func cell_half(u): return field.unit_stat_cell(u,1).size*.5
# Герб собирается над портретом и не закрывает цифры.
func home(u): return Vector2(cell(u).x*.15,-toward(u).y*field.stat_height(u.wide)*.5)

func spark(e,from,angle,speed):
	e.sparks.append({"from":from+Vector2(rng.randf_range(-6,6),rng.randf_range(-3,3)),"velocity":Vector2.from_angle(angle)*speed,
		"life":rng.randf_range(.2,.45),"start":e.age,"color":HOT.lerp(Color.WHITE,rng.randf()*.6),"wide":rng.randf_range(1.0,1.9)})

func scrap(e,from,count):
	for i in count:
		var points=PackedVector2Array()
		for j in 4: points.append(Vector2.from_angle(j*PI*.5+rng.randf()*.9)*rng.randf_range(2.0,5.2))
		e.chips.append({"points":points,"from":from,"start":e.age,"velocity":Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(90,260),
			"spin":rng.randf_range(-12,12),"tilt":rng.randf_range(8,18),"life":rng.randf_range(.35,.55)})

# Одно плавное нажатие без раскачки.
func dip(t): return minf(t/.03,1.0)*exp(-t*13) if t>=0 else 0.0

# Сила нажатий на карту: посадка и два дребезга.
func knock(e):
	var t=e.age-LOCK*TIME
	return dip(t)+.4*dip(t-RATTLES[0])+.25*dip(t-RATTLES[1])

# Посадка герба прижимает карту. В бою карту двигает сам удар, поэтому отдача только от заклинаний.
func push(unit):
	var out=Vector2.ZERO
	for e in gains:
		if is_same(e.unit,unit): out+=Vector2.DOWN*lerpf(2.5,5.0,unit.wide)*knock(e)
	if is_same(unit,field.striker) or is_same(unit,field.victim): return out
	for e in blocks:
		if is_same(e.unit,unit): 
			var t=e.age-BURST
			out-=toward(unit)*(3*pressure(e.age)+(8*exp(-t*8)*sin(minf(t*40,PI*.5)+t*22) if t>0 else 0.0))
	return out

# Нажим растёт вместе с гулом и срывается на разрыве.
func pressure(age): return smoothstep(0,PRESS,age)*(1.0 if age<BURST else exp(-(age-BURST)*30))

func squash(unit):
	for e in gains:
		if is_same(e.unit,unit): return 1.0-.04*knock(e)
	return 1.0

# Сдвиг, масштаб, высота, поворот и наклон пластины.
func pose(e,hit):
	var side=signf(e.seed-.5)
	if !hit:
		# После посадки пластина дважды подскакивает и ложится точно на дребезг.
		var t=e.age-LOCK*TIME
		var lift=0.0
		if t>0 and t<RATTLES[0]: lift=sin(PI*t/RATTLES[0])
		elif t>=RATTLES[0] and t<RATTLES[1]: lift=-.5*sin(PI*(t-RATTLES[0])/(RATTLES[1]-RATTLES[0]))
		return [Vector4(0,-3*absf(lift),1+.07*absf(lift),4.5*absf(lift)),Vector2(.07*lift*side,.2*lift)]
	# Удар вдавливает пластину, она дрожит под нажимом, на разрыве выстреливает назад и звенит.
	var p=pressure(e.age)
	var t=maxf(e.age-BURST,0)
	var k=exp(-t*7)*sin(t*44)
	var shiver=p*sin(e.age*150)
	return [Vector4(.7*shiver,-toward(e.unit).y*(2.5*p+4.5*k),1-.10*p+.09*absf(k),4.5*absf(k)),Vector2((.02*shiver+.07*k)*side,.4*p+.5*k)]

func fade(e,hit):
	return 1.0-smoothstep(BLOCK_TIME-.12,BLOCK_TIME,e.age) if hit else 1.0-smoothstep(TIME-.2,TIME,e.age)

# Что показать сейчас: движение, а у остальных пластин только блик.
func shown():
	if field.prediction!=null: return []
	var list=[]
	if !field.intro:
		for e in gains:
			if e.age>=0: list.append([e,false])
	if !field.intro or field.intro.landed:
		for e in blocks:
			if e.unit.life>0 or e.age<.24: list.append([e,true])
	return list

func resting():
	if field.prediction!=null or field.intro or field.game.ending: return []
	# Блик не должен просвечивать через карту, которая движется поверх остальных, и через затемнение.
	if field.drag!=null or field.striker!=null or field.spells.selected>=0 or field.picker.active(): return []
	return field.game.units.filter(func(u): return u.life>0 and field.parts.armored(u) and !field.entrance.hidden(u) \
		and !gains.any(func(e): return is_same(e.unit,u)) and !blocks.any(func(e): return is_same(e.unit,u)))

# Вызывается вместе с перерисовкой поля.
func refresh():
	var list=shown()
	var calm=resting()
	while views.size()<list.size()+calm.size(): views.append(make_view())
	for i in views.size():
		var view=views[i]
		view.visible=i<list.size()+calm.size()
		if !view.visible: continue
		var moving=i<list.size()
		var u=list[i][0].unit if moving else calm[i-list.size()]
		var data=view.material
		var size=cell_half(u)
		var center=field.unit_center(u)
		if moving:
			var e=list[i][0]
			var hit=list[i][1]
			var stance=pose(e,hit)
			size=Vector2(field.card_width(u),field.unit_height(u))*.5+Vector2.ONE*MARGIN
			data.set_shader_parameter("cell",cell(u))
			data.set_shader_parameter("home",home(u))
			data.set_shader_parameter("age",9.0 if hit else e.age-LOCK*TIME)
			data.set_shader_parameter("gone",e.age-BURST if hit else 9.0)
			data.set_shader_parameter("pose",stance[0])
			data.set_shader_parameter("turn",stance[1])
			data.set_shader_parameter("ink",fade(e,hit))
			data.set_shader_parameter("seed",e.seed)
		else:
			center+=cell(u)
			data.set_shader_parameter("cell",Vector2.ZERO)
			data.set_shader_parameter("seed",field.game.units.find(u)*.317)
		view.position=center-size
		view.size=size*2
		data.set_shader_parameter("mid",size)
		data.set_shader_parameter("cell_half",cell_half(u))
		data.set_shader_parameter("shine",float(!moving))
	top.queue_redraw()

func make_view():
	var view=ColorRect.new()
	view.mouse_filter=Control.MOUSE_FILTER_IGNORE
	view.material=ShaderMaterial.new()
	view.material.shader=LAYER
	add_child(view)
	move_child(top,-1)
	return view

static func write(canvas,text,at,size,color,edge=5,alpha=1.0,zoom=1.0,angle=0.0):
	var font=Fonts.display
	var base=Vector2(-90,(font.get_ascent(size)-font.get_descent(size))*.5)
	canvas.draw_set_transform(at,angle,Vector2.ONE*zoom)
	canvas.draw_string_outline(font,base,text,HORIZONTAL_ALIGNMENT_CENTER,180,size,edge,Color(TEXT_EDGE,TEXT_EDGE.a*alpha))
	canvas.draw_string(font,base,text,HORIZONTAL_ALIGNMENT_CENTER,180,size,Color(color,alpha))
	canvas.draw_set_transform(Vector2.ZERO)

func draw_top():
	for item in shown():
		var e=item[0]
		var hit=item[1]
		var u=e.unit
		var center=field.unit_center(u)
		for s in e.sparks: draw_spark(center,s,e.age-s.start)
		for c in e.chips: draw_chip(center,c,e.age-c.start)
		if u.life>0 and (hit or e.age>=LOCK*TIME):
			# Под гаснущим металлом та же цифра поля, поэтому эта остаётся непрозрачной.
			var stance=pose(e,hit)
			var life=field.flights.visible_stats(u,Vector2i(u.power,u.life)).y
			write(top,str(life),center+cell(u)+Vector2(stance[0].x,stance[0].y),21,field.armor_tint(life,field.game.card_data(u.card_id).health),5,1.0,stance[0].z,stance[1].x)
		if hit:
			var place=center-toward(u)*(field.unit_height(u)*.5-27)-Vector2(0,5*e.age)
			# Надпись видна с толчка, а подпрыгивает на разрыве.
			var pop=.4*exp(-(e.age-BURST)*13) if e.age>=BURST else 0.0
			write(top,preload("res://i18n/lang.gd").t("−1 к урону"),place,15,Color("ffd465"),6,smoothstep(0,.05,e.age)*(1.0-smoothstep(BLOCK_TIME-.2,BLOCK_TIME,e.age)),1+pop)

func draw_spark(center,s,t):
	if t<0 or t>=s.life: return
	var slow=exp(-t*4.0)
	var p=center+s.from+s.velocity*(1-slow)/4.0+Vector2(0,310*t*t)
	var tip=(s.velocity*slow+Vector2(0,620*t))*.018+Vector2(.6,0)
	var color=Color(s.color,1-smoothstep(s.life*.5,s.life,t))
	top.draw_line(p-tip,p+tip,Color(color,color.a*.25),3.4*s.wide,true)
	top.draw_line(p-tip,p+tip,color,1.1*s.wide,true)

# Обломок кувыркается: сжимается по одной оси, показывает торец и ловит блик.
func draw_chip(center,chip,t):
	if t<0 or t>=chip.life: return
	var p=center+chip.from+chip.velocity*(1-exp(-t*2.6))/2.6+Vector2(0,380*t*t)
	var alpha=1-smoothstep(chip.life*.55,chip.life,t)
	var flat=cos(chip.tilt*t)
	var turned=Transform2D(chip.spin*t,Vector2.ZERO)*Transform2D(Vector2(1,0),Vector2(0,flat if absf(flat)>.2 else .2),Vector2.ZERO)
	var light=.5+.5*flat
	var tone=Color("7a3d08").lerp(Color("f0ab38"),minf(1,light*1.5)).lerp(Color("fff3c4"),pow(light,6)*.85)
	for layer in [[Vector2(5,9)*(1+t*2.2),Color(0,0,.02,.32*alpha)],[Vector2(.8,2.4),Color(Color("3a1c06"),alpha)],[Vector2.ZERO,Color(tone,alpha)]]:
		var points=PackedVector2Array()
		for v in chip.points: points.append(p+layer[0]+turned*v)
		top.draw_primitive(points,PackedColorArray([layer[1],layer[1],layer[1],layer[1]]),PackedVector2Array())
