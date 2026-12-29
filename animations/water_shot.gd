extends Node2D

# «Ничья!»: выстрел из игрушечного водяного пистолета. Время до удара ведёт skill_flights.gd,
# здесь рисуем пистолет, водяную пулю и рикошет в Репутацию соперника, если цель погибла.
# Номера совпадают с ветвями water.gdshader.
enum Part { DROP, STREAM, SPLASH, FILM, RING }
# Время подогнано под water_shot.wav: в записи выстрел на 0,46 с, шлепок на 0,68 с.
# Пистолет выскакивает из значка и наводится, отходит назад и стреляет.
const AIM=.28
const FIRE=.46
const HIT=.68
# Сколько эффект живёт после удара и сколько держит очередь.
const TAIL=1.35
const HOLD=.80
const SPLASH=.42
const WAIT=.10
# Удар в water_ricochet.wav.
const REBOUND=.36
const GUN=150.0
# Конец сопла в долях стороны рисунка.
const NOZZLE=.955/2.24
const GRAVITY=760.0
var field
var shots=[]
var rng=RandomNumberGenerator.new()
# Вода на картах ниже чисел. Пистолет и летящая пуля выше значков очереди.
var stain=Node2D.new()
var ground=Node2D.new()
var air=Node2D.new()
var gun=ColorRect.new()
var shade=ColorRect.new()

func _ready():
	z_index=11
	stain.draw.connect(draw_stain)
	add_child(stain)
	for layer in [ground,air]:
		layer.material=ShaderMaterial.new()
		layer.material.shader=preload("res://shaders/water.gdshader")
		add_child(layer)
	air.z_as_relative=false
	air.z_index=field.spells.z_index+1
	ground.draw.connect(draw_ground)
	air.draw.connect(draw_air)
	for view in [shade,gun]:
		view.mouse_filter=Control.MOUSE_FILTER_IGNORE
		view.material=ShaderMaterial.new()
		view.material.shader=preload("res://shaders/water_gun.gdshader")
		view.size=Vector2.ONE*GUN
		view.pivot_offset=view.size*.5
		view.z_as_relative=false
		view.z_index=field.spells.z_index+1
		view.hide()
		add_child(view)
	shade.material.set_shader_parameter("shadow",1.0)

func clear():
	shots.clear()
	pose()
	redraw()

func redraw():
	for layer in [stain,ground,air]: layer.queue_redraw()

func goal(e):
	return e.pos if e.landed else field.flights.endpoint(e.flight)

func blocking():
	return shots.any(func(e): return e.landed and (e.time-HIT<HOLD or !e.rebound.is_empty() and !e.rebound.done))

func follow(f):
	for e in shots:
		if is_same(e.flight,f): return e
	var e={"flight":f,"victim":f.victim,"from":f.start,"time":0.0,"landed":false,"fresh":false,"pos":Vector2.ZERO,
		"way":Vector2.ZERO,"seed":rng.randf(),"drops":[],"rebound":{}}
	shots.append(e)
	field.sounds.play("water_shot")
	return e

func land(f):
	var e=follow(f)
	e.pos=goal(e)
	e.way=(e.pos-e.from).normalized()
	e.time=HIT
	e.landed=true
	e.fresh=true
	burst(e,e.pos,22,250)

# Урон Репутации от погибшей цели показываем, когда до неё долетит рикошет.
func hold_reputation(side,amount):
	for e in shots:
		if e.fresh and e.rebound.is_empty() and e.victim is Dictionary:
			e.rebound={"side":side,"amount":amount,"done":false,"sounded":false}
			return true
	return false

func pending(side):
	var total=0
	for e in shots:
		if !e.rebound.is_empty() and !e.rebound.done and e.rebound.side==side: total+=e.rebound.amount
	return total

func advance(delta):
	for f in field.flights.active:
		if f.get("style")==field.flights.styles.WATER and f.wait<=0:
			follow(f).time=(f.age-field.flights.LAUNCH)*f.duration_scale
	if !shots: return
	field.dirty=true
	for e in shots:
		e.fresh=false
		if e.landed:
			e.time+=delta
			if !e.rebound.is_empty() and !e.rebound.sounded and e.time-HIT>=WAIT:
				e.rebound.sounded=true
				field.sounds.play("water_ricochet")
			if !e.rebound.is_empty() and !e.rebound.done and e.time-HIT>=WAIT+REBOUND:
				e.rebound.done=true
				burst(e,field.reputation_pos(e.rebound.side),18,190)
				field.flights.styles.splash(e.rebound.side)
				field.flights.impact(e.rebound.side,e.rebound.amount)
		for d in e.drops:
			d.age+=delta
			d.way.y+=GRAVITY*delta
			d.pos+=d.way*delta
		e.drops=e.drops.filter(func(d): return d.age<d.life)
	shots=shots.filter(func(e): return e.time<HIT+TAIL if e.landed else field.flights.active.any(func(f): return is_same(f,e.flight)))
	pose()
	redraw()

func burst(e,p,count,power):
	for i in count:
		var out=Vector2.from_angle(rng.randf()*TAU)
		e.drops.append({"pos":p+out*rng.randf_range(4,16),"way":out*rng.randf_range(.25,1)*power+Vector2(0,-90),"age":0.0,
			"life":rng.randf_range(.35,.75),"size":rng.randf_range(3.5,10)*(1.0 if rng.randf()<.75 else 1.5)})

func alive(target):
	return field.flights.styles.alive(target)

# Поза пистолета в момент t. После выстрела его отбрасывает, он крутится и исчезает.
func aim(e,t):
	var way=(goal(e)-e.from).normalized()
	var angle=way.angle()
	var pull=smoothstep(.24,FIRE-.02,t)*(1-smoothstep(FIRE-.02,FIRE+.03,t))
	var late=t-FIRE
	var kick=0.0 if late<0 else exp(-late*6)*sin(minf(late*22,PI*.5))
	var gone=smoothstep(.36,.68,late)
	var lift=-1.0 if absf(angle)<PI*.5 else 1.0
	var pop=smoothstep(0,.24,t)*(1+.35*sin(PI*clampf(t/.30,0,1)))
	return {"pos":e.from+way*(30-10*pull-26*kick),"angle":angle-1.9*(1-smoothstep(0,AIM,t))-.10*pull+lift*(.75*kick+TAU*gone),
		"size":pop*lerpf(1,.35,gone),"fade":1-smoothstep(.5,1,gone),"squeeze":smoothstep(FIRE-.08,FIRE,t)*(1-gone)}

func pose():
	gun.hide()
	shade.hide()
	for e in shots:
		var q=aim(e,e.time)
		if q.fade<=.01 or q.size<=.02: continue
		var flip=1.0 if goal(e).x>=e.from.x else -1.0
		for view in [shade,gun]:
			view.show()
			view.rotation=q.angle
			view.scale=Vector2(q.size,q.size*flip)
			view.position=q.pos-view.size*.5
			view.material.set_shader_parameter("fade",q.fade)
			view.material.set_shader_parameter("squeeze",q.squeeze)
			view.material.set_shader_parameter("angle",q.angle)
			view.material.set_shader_parameter("flip",flip)
		shade.position+=Vector2(9,16)

func nozzle(e):
	var q=aim(e,FIRE)
	return q.pos+Vector2.from_angle(q.angle)*GUN*NOZZLE*q.size

func part(layer,kind,center,size,t,seed_value,alpha=1.0,angle=0.0):
	layer.draw_set_transform(center,angle)
	layer.draw_texture_rect(field.white_pixel,Rect2(-size*.5,size),false,Color(kind/10.0,t,seed_value,alpha))
	layer.draw_set_transform(Vector2.ZERO)

# Водяная пуля с хвостом, который сужается назад.
func bullet(a,b,u,length,size,seed_value):
	var count=16
	var tail=a.lerp(b,maxf(0,u-length))
	var head=a.lerp(b,u)
	var side=(b-a).normalized().orthogonal()
	var width=size.y*.4
	var tint=Color(Part.STREAM/10.0,0,seed_value,1)
	var tints=PackedColorArray([tint,tint,tint,tint])
	var last=[]
	for i in count+1:
		var k=i/float(count)
		var p=tail.lerp(head,k)
		var thick=side*width*sqrt(minf(1,k/.45))
		var edge=[p-thick,p+thick,tail.distance_to(p)/(width*2)]
		if last:
			air.draw_primitive(PackedVector2Array([last[0],edge[0],edge[1],last[1]]),tints,
				PackedVector2Array([Vector2(last[2],0),Vector2(edge[2],0),Vector2(edge[2],1),Vector2(last[2],1)]),field.white_pixel)
		last=edge
	part(air,Part.DROP,head,size,0,0,1,(b-a).angle())

func draw_air():
	for e in shots:
		var late=e.time-FIRE
		if !e.landed and late>0: bullet(nozzle(e),goal(e),minf(1,late/(HIT-FIRE)),.42,Vector2(50,30),e.seed)
		if late>0 and late<.16: part(air,Part.SPLASH,nozzle(e),Vector2.ONE*62,late/.16,e.seed)
		if e.rebound.is_empty() or e.rebound.done: continue
		var u=(e.time-HIT-WAIT)/REBOUND
		if u>0: bullet(e.pos,field.reputation_pos(e.rebound.side),u*(.6+.4*u),.36,Vector2(46,28),e.seed)

func splash_at(e,p,late,size):
	if late>=SPLASH: return
	part(ground,Part.RING,p,Vector2.ONE*size*1.05,late/SPLASH,e.seed)
	part(ground,Part.SPLASH,p,Vector2.ONE*size,late/SPLASH,e.seed)

func draw_ground():
	for e in shots:
		if !e.landed: continue
		var late=e.time-HIT
		draw_film(e,late)
		splash_at(e,e.pos,late,190)
		if !e.rebound.is_empty() and e.rebound.done: splash_at(e,field.reputation_pos(e.rebound.side),late-WAIT-REBOUND,170)
		for d in e.drops:
			var left=1-smoothstep(.55,1,d.age/d.life)
			part(ground,Part.DROP,d.pos,Vector2(d.size*(1+d.way.length()/420),d.size)*2*(.4+.6*left),0,0,left,d.way.angle())

# Вода остаётся на портрете и стекает. На Репутации плёнки нет, чтобы число было видно.
func draw_film(e,late):
	if e.victim is int or !alive(e.victim): return
	var size=Vector2(field.card_width(e.victim),field.unit_height(e.victim))-Vector2(8,34)
	part(ground,Part.FILM,field.unit_center(e.victim),size,late/TAIL,e.seed,.7)

# Погибший боец синеет, оседает и пропадает под брызгами.
func draw_stain():
	for e in shots:
		var late=e.time-HIT
		if !e.landed or e.victim is int or alive(e.victim) or late>.34 or field.crumble.find(e.victim)!=null: continue
		var size=Vector2(field.card_width(e.victim),field.unit_height(e.victim))
		var gone=smoothstep(.04,.34,late)
		var rect=Rect2(e.pos-size*.5+push(e.victim)+Vector2.DOWN*gone*22,size).grow(-gone*10)
		stain.draw_texture_rect_region(field.portraits[e.victim.card_id],rect,field.portrait_crop(e.victim,size),Color(.55,.80,1,1-gone))

# Карту и круг Репутации отбрасывает по направлению пули.
func push(target):
	var total=Vector2.ZERO
	for e in shots:
		if !e.landed: continue
		var late=e.time-HIT
		if is_same(e.victim,target): total+=e.way*30*cos(late*19)*exp(-late*8)
		if !e.rebound.is_empty() and e.rebound.done and is_same(e.rebound.side,target):
			var after=late-WAIT-REBOUND
			total+=(field.reputation_pos(target)-e.pos).normalized()*12*cos(after*24)*exp(-after*9)
	return total

func squash(target):
	for e in shots:
		if !e.landed or !is_same(e.victim,target): continue
		var late=e.time-HIT
		var k=.07*cos(late*22)*exp(-late*8)
		return Vector2(1+k,1-k)
	return Vector2.ONE
