extends Node2D

# Лечение бойца: из источника вылетает толстое сердце, бьётся над портретом раненого
# и ныряет в ячейку здоровья. В этот момент число меняется, по карте проходит свет.
# Одинаково для бойцов, заклинаний и навыка «Восстановление».
const GROW=.16
const ARRIVE=.48
const DIVE=.64
const HIT=.76
const TAIL=1.45
# Следующий эффект того же бойца начинается чуть раньше удара и попадает сразу после него.
const STEP=.45
# «Восстановление» видно в самом начале смены раунда.
const ROUND_WAIT=.10
const SIZE=26.0
# Доля высоты, на которую предмет поднимается на экране.
const LIFT=.7
const GRAVITY=620.0
const CHIPS=16
const MINT=Color("59ffb4")
const GOLD=Color("ffc452")
const Fonts=preload("res://ui/fonts.gd")
const Crystal=preload("res://animations/attune_crystal.gd")
var field
var active=[]
var rng=RandomNumberGenerator.new()
var shade=Node2D.new()
var light=Node2D.new()
var views=Node2D.new()
var front=Node2D.new()

func _ready():
	# Как жетон Репутации: ниже плашек навыков, чисел урона и карт руки.
	z_index=11
	shade.draw.connect(draw_shade)
	light.material=ShaderMaterial.new()
	light.material.shader=preload("res://shaders/flight_glow.gdshader")
	light.draw.connect(draw_light)
	front.draw.connect(draw_front)
	for layer in [shade,light,views,front]: add_child(layer)

func start(source,target,amount):
	var wait=null
	# Все союзники одного эффекта лечатся одновременно.
	for e in active:
		if e.fresh and is_same(e.source,source): wait=e.wait
	if wait==null: wait=field.flights.take_turn(source,STEP)
	var view=ColorRect.new()
	view.mouse_filter=Control.MOUSE_FILTER_IGNORE
	view.material=ShaderMaterial.new()
	view.material.shader=preload("res://shaders/unit_heal.gdshader")
	view.hide()
	views.add_child(view)
	var spell=source.has("speed")
	active.append({"source":source,"target":target,"amount":amount,"wait":wait,"time":0.0,"fresh":true,"turn":field.game.turn,
		"spell":spell,"from":field.spells.flight_origin(source) if spell else source.pos,"view":view,"chips":[]})
	field.dirty=true

func drop(e):
	e.view.queue_free()

func clear():
	for e in active: drop(e)
	active.clear()
	redraw()

# При смене раунда остаётся только навык «Восстановление»: он сработал в конце прошлого раунда.
func begin_round():
	var kept=[]
	for e in active:
		if is_same(e.source,e.target) and e.turn==field.game.turn-1:
			e.wait=ROUND_WAIT
			kept.append(e)
		else: drop(e)
	active=kept
	redraw()

func redraw():
	for layer in [shade,light,front]: layer.queue_redraw()

func running(source):
	return active.any(func(e): return is_same(e.source,source))

# Здоровье, которое модель уже вернула, а экран ещё нет.
func pending(unit):
	var total=0
	for e in active:
		if e.time<HIT and is_same(e.target,unit): total+=e.amount
	return total

func advance(delta):
	if !active: return
	field.dirty=true
	var launched=false
	for i in range(active.size()-1,-1,-1):
		var e=active[i]
		e.fresh=false
		if e.target.life<=0 or !field.game.units.any(func(u): return is_same(u,e.target)):
			drop(e)
			active.remove_at(i)
			continue
		if e.wait>0:
			e.wait-=delta
			continue
		var before=e.time
		if before==0:
			launched=true
			if !e.spell: e.from=e.source.pos
		e.time+=delta
		if e.time>=TAIL:
			drop(e)
			active.remove_at(i)
			continue
		if before<HIT and e.time>=HIT: burst(e)
		for c in e.chips:
			c.age+=delta
			c.way.y+=GRAVITY*delta
			c.pos+=c.way*delta
			c.angle+=c.turn*delta
		e.chips=e.chips.filter(func(c): return c.age<c.life)
		pose(e)
	# Сердца, вылетевшие вместе, звучат один раз.
	if launched: field.sounds.play("heal")
	redraw()

func burst(e):
	var p=cell(e)
	var up=1 if e.target.side else -1
	for i in CHIPS:
		var out=Vector2.from_angle(rng.randf()*TAU)
		e.chips.append({"pos":p+out*6,"way":out*rng.randf_range(40,150)+Vector2(0,up*60),"age":0.0,"life":rng.randf_range(.35,.65),
			"size":rng.randf_range(2.0,5.0),"tint":MINT if i%3 else GOLD,"axis":Vector3(rng.randf()-.5,rng.randf()-.5,.3).normalized(),
			"angle":rng.randf()*TAU,"turn":rng.randf_range(-14,14)})

func cell(e):
	return field.unit_stat_cell(e.target,1).get_center()

# Точка под сердцем. Оно висит выше неё и не закрывает числа.
func portrait(unit):
	return unit.pos+Vector2(0,6 if unit.side else 34)

# Точка на поле, высота над ним и размер сердца.
func place(e,moment):
	var flown=smoothstep(GROW*.6,ARRIVE,moment)
	var start=e.from if e.spell else portrait(e.source)
	var goal=portrait(e.target)
	var dive=pow(clampf((moment-DIVE)/(HIT-DIVE),0,1),2.2)
	var arc=0.0 if is_same(e.source,e.target) else minf(110,start.distance_to(goal)*.28)
	return {"pos":start.lerp(goal,flown).lerp(cell(e),dive),
		"height":(arc*sin(PI*flown)+26*smoothstep(0,ARRIVE,moment)+10*smoothstep(ARRIVE,DIVE,moment))*(1-dive),
		"size":SIZE*lerpf(.62,1.0,flown)*smoothstep(0,GROW,moment)*beat(moment)*lerpf(1,.42,dive)}

# Один удар сердца над портретом: сжатие и толчок.
func beat(moment):
	var t=(moment-ARRIVE)/(DIVE-ARRIVE)
	if t<=0 or t>=1: return 1.0
	return 1-.13*sin(PI*minf(1,t*2.4))+.30*pow(sin(PI*clampf((t-.35)/.65,0,1)),2)

func pose(e):
	var t=e.time
	e.view.visible=t<HIT
	if !e.view.visible: return
	var q=place(e,t)
	var side=maxf(1,q.size*2.3)
	e.view.size=Vector2.ONE*side
	e.view.position=q.pos-Vector2(0,q.height*LIFT)-e.view.size*.5
	var settle=1-smoothstep(0,ARRIVE,t)
	e.view.material.set_shader_parameter("yaw",-TAU*settle+.34*sin(t*9)*(1-smoothstep(DIVE,HIT,t)))
	e.view.material.set_shader_parameter("heat",maxf(.8*(1-smoothstep(0,.14,t)),.65*smoothstep(DIVE,HIT,t)))

# Карта вздрагивает от удара сердца и отдаёт назад, когда оно попадает в ячейку.
func push(unit):
	var total=Vector2.ZERO
	for e in active:
		if e.wait>0 or !is_same(e.target,unit): continue
		var late=e.time-HIT
		if late>0: total+=Vector2(0,-6 if unit.side else 6)*sin(late*30+.5)*exp(-late*9)
	return total

func squash(unit):
	var total=1.0
	for e in active:
		if e.wait>0 or !is_same(e.target,unit): continue
		var late=e.time-HIT
		if late>0: total*=1+.075*cos(late*21)*exp(-late*8)
		elif e.time>ARRIVE: total*=1-.03*sin(PI*clampf((e.time-ARRIVE)/(DIVE-ARRIVE),0,1))
	return total

func draw_shade():
	for e in active:
		if e.wait>0 or e.time>=HIT or e.time<=0: continue
		var q=place(e,e.time)
		var p=q.pos+Vector2(q.height*.28+3,q.height*.3+7)
		for i in 5:
			shade.draw_set_transform(p,0,Vector2(1,.72))
			shade.draw_circle(Vector2.ZERO,q.size*(1.05-.14*i)*(1+q.height/260),Color(0,0,.02,.15/(1+q.height/110)),true,-1,true)
	shade.draw_set_transform(Vector2.ZERO)

func spot(p,size,tint,opacity):
	light.draw_texture_rect(field.white_pixel,Rect2(p-size,size*2),false,Color(tint,opacity))

func draw_light():
	for e in active:
		if e.wait>0 or e.time<=0: continue
		var t=e.time
		if t<HIT:
			for i in 12:
				var back=place(e,maxf(0,t-.012*i))
				spot(back.pos-Vector2(0,back.height*LIFT),Vector2.ONE*(46-i*2.4),MINT,.15*(1-i/12.0)*smoothstep(0,GROW,t))
			continue
		var late=t-HIT
		spot(cell(e),Vector2(74,60),MINT,.75*exp(-late*6))
		spot(cell(e),Vector2.ONE*34,Color.WHITE,.6*exp(-late*14))

# Полоса света проходит по портрету от ячейки здоровья к дальнему краю и остаётся внутри карты.
func draw_sweep(e,late):
	var t=late/.5
	if t>=1: return
	var size=Vector2(field.card_width(e.target),field.unit_height(e.target))
	var rect=Rect2(field.unit_center(e.target)-size*.5,size)
	var forward=t if e.target.side==0 else 1-t
	var middle=lerpf(rect.position.y-30,rect.end.y+30,forward)
	var fade=.55*(1-t*t)
	for half in [-34.0,34.0]:
		var a=clampf(middle,rect.position.y,rect.end.y)
		var b=clampf(middle+half,rect.position.y,rect.end.y)
		if absf(a-b)<.5: continue
		var strong=Color(MINT,fade*(1-absf(a-middle)/34.0))
		var weak=Color(MINT,fade*maxf(0,1-absf(b-middle)/34.0))
		front.draw_polygon(PackedVector2Array([Vector2(rect.position.x,a),Vector2(rect.end.x,a),Vector2(rect.end.x,b),Vector2(rect.position.x,b)]),
			PackedColorArray([strong,strong,weak,weak]))

func draw_front():
	for i in range(active.size()-1,-1,-1):
		var e=active[i]
		var late=e.time-HIT
		if e.wait>0 or late<0: continue
		draw_sweep(e,late)
		for c in e.chips:
			var left=1-smoothstep(c.life*.5,c.life,c.age)
			Crystal.draw_shard(front,c.pos,c.size*(.4+.6*left),Basis(c.axis,c.angle),c.tint,left)
		# Здоровому бойцу эффект виден, а прибавки нет.
		if e.amount<=0 or field.prediction!=null: continue
		var t=late/(TAIL-HIT)
		var alpha=1-smoothstep(.6,1,t)
		var out=1 if e.target.side else -1
		var row=active.slice(i+1).filter(func(other): return is_same(other.target,e.target) and other.time>=HIT).size()
		var pop=1+.7*pow(1-smoothstep(0,.16,late),2)
		front.draw_set_transform(cell(e)+Vector2(0,out*(27+15*t+26*row)),0,Vector2.ONE*pop)
		var label="+"+str(e.amount)
		for outline in [[10,Color("03201a")],[4,Color("1fae78")]]:
			front.draw_string_outline(Fonts.display,Vector2(-40,10),label,HORIZONTAL_ALIGNMENT_CENTER,80,28,outline[0],Color(outline[1],alpha))
		front.draw_string(Fonts.display,Vector2(-40,10),label,HORIZONTAL_ALIGNMENT_CENTER,80,28,Color(Color("eafff3"),alpha))
		front.draw_set_transform(Vector2.ZERO)
