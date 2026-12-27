extends Node2D

# Восстановление Репутации: из карты или значка заклинания выскакивает толстый жетон,
# кувыркаясь летит к кругу владельца, впечатывается в него и тает, открывая новое число.
# Временем управляет полёт HEAL в skill_flights.gd.
# Жетон собран и отводится назад, бросок, удар в круг, конец.
const READY=.26
const GO=.30
const HIT=.66
const TAIL=1.35
# За это время после удара жетон тает и число возвращается к обычному виду.
const MELT=.27
const SETTLE=.5
# Пауза между жетонами, если в начале раунда сработало несколько бойцов.
const NEXT=.16
const GRAVITY=900.0
# Доля высоты, на которую предмет поднимается на экране.
const LIFT=.7
const RADIUS=49.0
const CHIPS=34
const MINT=Color("59ffb4")
const GOLD=Color("ffc452")
const Fonts=preload("res://ui/fonts.gd")
const Crystal=preload("res://animations/attune_crystal.gd")
var field
var active=[]
var rng=RandomNumberGenerator.new()
# Тени лежат на поле под картами. Летящий жетон выше числа, вдавленный — ниже.
var ground=Node2D.new()
var light=Node2D.new()
var views=Node2D.new()
var front=Node2D.new()

func _ready():
	# Ниже карт руки, чисел урона и плашек навыков.
	z_index=11
	ground.show_behind_parent=true
	ground.z_as_relative=false
	ground.draw.connect(draw_ground)
	light.material=ShaderMaterial.new()
	light.material.shader=preload("res://shaders/flight_glow.gdshader")
	light.draw.connect(draw_light)
	front.draw.connect(draw_front)
	for layer in [light,views,front]: add_child(layer)

func start(flight):
	var side=flight.source.side
	var view=ColorRect.new()
	view.mouse_filter=Control.MOUSE_FILTER_IGNORE
	view.material=ShaderMaterial.new()
	view.material.shader=preload("res://shaders/reputation_coin.gdshader")
	view.z_index=1
	view.hide()
	views.add_child(view)
	# Заклинание из очереди начинает полёт не с нуля, жетон всё равно вырастает целиком.
	active.append({"flight":flight,"side":side,"dir":-1.0 if side else 1.0,"spell":flight.source.has("speed"),
		"from":flight.start,"to":field.reputation_pos(side),"born":flight.age,"time":-1.0,"chips":[],"view":view})

func clear():
	for e in active: e.view.queue_free()
	active.clear()
	redraw()

func redraw():
	for layer in [ground,light,front]: layer.queue_redraw()

func advance():
	if !active: return
	field.dirty=true
	for i in range(active.size()-1,-1,-1):
		var e=active[i]
		if !field.flights.active.any(func(f): return is_same(f,e.flight)):
			e.view.queue_free()
			active.remove_at(i)
			continue
		if e.flight.wait>0 or field.intro: continue
		var before=maxf(e.time,0)
		e.time=e.flight.age
		# После броска путь не меняется, даже если боец подвинулся.
		if !e.spell and before<GO: e.from=portrait(e)
		if before<HIT and e.time>=HIT: burst(e)
		for c in e.chips: fall(c,e.time-maxf(before,HIT))
		e.chips=e.chips.filter(func(c): return c.age<c.life)
		pose(e)
	redraw()

# Осколок лежит в объёме: точка на поле и высота над ним. Падая, отскакивает.
func fall(c,delta):
	c.age+=delta
	c.rise-=GRAVITY*delta
	c.pos+=c.way*delta
	c.height+=c.rise*delta
	if c.height<0:
		c.height=0.0
		c.rise=absf(c.rise)*.4
		c.way*=.55
		c.turn*=.4
	c.angle+=c.turn*delta

func burst(e):
	for i in CHIPS:
		var out=Vector2.from_angle(rng.randf()*TAU)
		e.chips.append({"pos":e.to+out*RADIUS,"height":3.0,"way":out*Vector2(1,.75)*rng.randf_range(70,250),"rise":rng.randf_range(40,210),
			"age":0.0,"life":rng.randf_range(.35,.68),"size":rng.randf_range(2.2,6),"tint":GOLD if i%3 else MINT,
			"axis":Vector3(rng.randf()-.5,rng.randf()-.5,.3).normalized(),"angle":rng.randf()*TAU,"turn":rng.randf_range(-14,14)})

# Середина портрета. Высота жетона поднимает его на экране, поэтому у игрока точка ниже.
func portrait(e):
	return e.flight.source.pos+Vector2(0,24 if e.dir>0 else -8)

func way(e):
	return (e.to-e.from).normalized()

# Точка на поле и высота жетона.
func place(e,moment):
	var u=pow(clampf((moment-GO)/(HIT-GO),0,1),1.8)
	# От бойца жетон сразу уходит к центру поля, а не вдоль скамейки: цифры соседей открыты.
	var diff=e.to-e.from
	var bend=e.from+(Vector2(diff.x*.6,0) if e.spell else Vector2(diff.x*(.12 if e.dir>0 else .02),diff.y-e.dir*36))
	var pos=e.from.lerp(bend,u).lerp(bend.lerp(e.to,u),u)-way(e)*18*smoothstep(.16,GO,moment)*(1-u)
	var arc=90 if e.dir>0 else 20
	return {"pos":pos,"height":18*smoothstep(e.born,READY,moment)*(1-u)+arc*sin(PI*pow(u,.75)),"flown":u}

func screen(q):
	return q.pos-Vector2(0,q.height*LIFT)

func pose(e):
	var t=e.time
	var late=t-HIT
	e.view.visible=t>e.born+.02 and late<MELT
	if !e.view.visible: return
	var q=place(e,t)
	var p=screen(q)
	var size=lerpf(30*smoothstep(e.born,READY,t),RADIUS+3,smoothstep(.55,1,q.flown))
	var fade=1.0
	var click=(t-READY)/.05
	var heat=.5*exp(-click*click)
	if late>=0:
		e.view.z_index=0
		p=e.to+jolt(e.side)
		size=(RADIUS+3)*(1-.05*sin(minf(late*22,PI)))
		fade=1-smoothstep(.05,MELT,late)
		heat=.75*exp(-late*14)
	# Запас вокруг жетона нужен для сглаживания края, такой же в шейдере.
	e.view.size=Vector2.ONE*size*2.24
	e.view.position=p-e.view.size*.5
	var aim=way(e)
	var wobble=.55*(1-smoothstep(.75,1,q.flown))
	# Два полных оборота через край: в круг жетон ложится лицом вверх.
	var rot=Basis(Vector3(-aim.y,aim.x,0),TAU*2*q.flown)*Basis(Vector3.RIGHT,wobble*cos(t*8))*Basis(Vector3.UP,wobble*sin(t*8)-7*(1-smoothstep(e.born,READY,t)))
	e.view.material.set_shader_parameter("rot",rot)
	e.view.material.set_shader_parameter("heat",heat)
	e.view.material.set_shader_parameter("fade",fade)

# Карту прижимает, пока жетон собирается, и отбрасывает при броске.
func push(unit):
	var total=Vector2.ZERO
	for e in active:
		var t=e.time
		if t<0 or !is_same(unit,e.flight.source): continue
		if t<GO: total+=(Vector2(sin(t*70),cos(t*57))*1.3+Vector2(0,e.dir*4))*smoothstep(0,GO,t)
		else: total-=way(e)*15*Crystal.recoil(t-GO,.035,19,8)
	return total

func squash(unit):
	for e in active:
		if e.time<0 or !is_same(unit,e.flight.source): continue
		if e.time<GO: return 1-.06*smoothstep(0,GO,e.time)
		return 1-.06*cos((e.time-GO)*22)*exp(-(e.time-GO)*9)
	return 1.0

# Круг Репутации вздрагивает от удара.
func jolt(side):
	var total=Vector2.ZERO
	for e in active:
		var late=e.time-HIT
		if e.side==side and late>0: total+=way(e)*11*sin(late*34+.6)*exp(-late*9)
	return total

# Последний жетон, который только что попал в круг. Пока он тает, число рисуем поверх него.
func landed(side):
	var last=null
	for e in active:
		var late=e.time-HIT
		if e.side==side and late>=0 and late<SETTLE and (last==null or e.time<last.time): last=e
	return last

func ellipse(p,size,opacity):
	ground.draw_set_transform(p,0,Vector2(1,.6))
	ground.draw_circle(Vector2.ZERO,size,Color(0,0,.02,opacity),true,-1,true)
	ground.draw_set_transform(Vector2.ZERO)

func draw_ground():
	for e in active:
		if e.time>e.born and e.time<HIT:
			var q=place(e,e.time)
			var p=q.pos+Vector2(q.height*.28+5,q.height*.35+10)
			for i in 5: ellipse(p,24*smoothstep(e.born,READY,e.time)*(1+q.height/220)*(1.3-.2*i),.24/(1+q.height/110))
		for c in e.chips:
			ellipse(c.pos+Vector2(c.height*.25+1,c.height*.3+2),c.size*.7,.45*(1-c.age/c.life)/(1+c.height/50))

func spot(p,size,tint,opacity):
	light.draw_texture_rect(field.white_pixel,Rect2(p-size,size*2),false,Color(tint,opacity))

func draw_light():
	for e in active:
		var t=e.time
		if t<0: continue
		spot(e.from,Vector2(70,80),MINT,.40*smoothstep(e.born,e.born+.12,t)*(1-smoothstep(.2,.45,t)))
		var late=t-HIT
		if late>=0:
			spot(e.to,Vector2.ONE*135,MINT,.62*exp(-late*5.5))
			spot(e.to,Vector2.ONE*85,Color.WHITE,.42*exp(-late*15))
			continue
		for i in 22:
			var back=screen(place(e,maxf(e.born,t-.004*i)))
			spot(back,Vector2.ONE*(48-i*1.7),MINT.lerp(GOLD,i/21.0),.13*(1-i/22.0)*smoothstep(e.born,GO,t))

func draw_front():
	for side in 2:
		var e=landed(side)
		if e!=null: draw_number(e)
	var rows=[0,0]
	for i in range(active.size()-1,-1,-1):
		var e=active[i]
		for c in e.chips:
			var left=1-smoothstep(c.life*.6,c.life,c.age)
			Crystal.draw_shard(front,c.pos-Vector2(0,c.height*LIFT),c.size*(.45+.55*left),Basis(c.axis,c.angle),c.tint,left)
		# При полной Репутации удар есть, а прибавки нет.
		if e.time<HIT or e.flight.amount<=0 or field.prediction!=null: continue
		draw_gain(e,rows[e.side])
		rows[e.side]+=1

func draw_number(e):
	var late=e.time-HIT
	var look=field.reputation_look(e.side)
	var tint=look.tint.lerp(Color.WHITE,.9*exp(-late*5)*(1-smoothstep(.35,SETTLE,late)))
	var origin=Vector2(-60,(Fonts.display.get_ascent(look.size)-Fonts.display.get_descent(look.size))*.5)
	front.draw_set_transform(e.to+jolt(e.side),0,Vector2.ONE*(1+.42*exp(-late*9)*cos(late*14)))
	front.draw_string_outline(Fonts.display,origin,str(look.value),HORIZONTAL_ALIGNMENT_CENTER,120,look.size,7,Color(Color("04211f"),.85*(1-smoothstep(MELT,SETTLE,late))))
	front.draw_string(Fonts.display,origin,str(look.value),HORIZONTAL_ALIGNMENT_CENTER,120,look.size,tint)
	front.draw_set_transform(Vector2.ZERO)

func draw_gain(e,row):
	var late=e.time-HIT
	var alpha=1-smoothstep(.45,TAIL-HIT,late)
	var pop=1+.7*pow(1-smoothstep(0,.16,late),2)
	var text="+"+str(e.flight.amount)
	front.draw_set_transform(e.to+Vector2(92,-6-20*smoothstep(.3,TAIL-HIT,late)-32*row),0,Vector2.ONE*pop)
	for outline in [[12,Color("03201a")],[4,Color("1fae78")]]:
		front.draw_string_outline(Fonts.display,Vector2(-40,13),text,HORIZONTAL_ALIGNMENT_CENTER,80,36,outline[0],Color(outline[1],alpha))
	front.draw_string(Fonts.display,Vector2(-40,13),text,HORIZONTAL_ALIGNMENT_CENTER,80,36,Color(Color("eafff3"),alpha))
	front.draw_set_transform(Vector2.ZERO)
