extends Node2D

# «На двоих»: к каждому союзнику подлетает шприц, игла колет, поршень вдавливается.
# Урон приходит с уколом, прибавка к атаке — пока поршень идёт вниз. Время до укола ведёт skill_flights.gd.
const ARRIVE=.34
const HIT=.62
const PRESS=Vector2(.10,.52)
const LEAVE=.60
const TAIL=.86
const HOLD=.70
const SIZE=Vector2(176,44)
const DROPS=11
var field
var shots=[]
var rng=RandomNumberGenerator.new()
var tools=Node2D.new()

func _ready():
	z_as_relative=false
	z_index=field.spells.z_index+1
	tools.material=ShaderMaterial.new()
	tools.material.shader=preload("res://shaders/syringe.gdshader")
	tools.draw.connect(draw_tools)
	add_child(tools)

func clear():
	shots.clear()
	redraw()

func redraw():
	queue_redraw()
	tools.queue_redraw()

func blocking():
	return shots.any(func(e): return e.time<HIT+HOLD)

func alive(e):
	return field.flights.styles.alive(e.victim)

# Место укола — верхний угол портрета, чтобы шприц не закрывал числа.
func goal(e):
	if e.landed and !alive(e): return e.pos
	var middle=field.unit_center(e.victim)
	return middle+Vector2(field.card_width(e.victim)*.10*e.turn,-field.unit_height(e.victim)*.04)

func follow(f):
	for e in shots:
		if is_same(e.flight,f): return e
	# Шприцы заходят с внешних сторон.
	var side=1.0 if field.unit_center(f.victim).x>=f.start.x else -1.0
	var e={"flight":f,"victim":f.victim,"from":f.start,"turn":side,"time":0.0,"landed":false,"pos":Vector2.ZERO,"lead":shots.is_empty(),"drops":[]}
	shots.append(e)
	return e

func land(f):
	var e=follow(f)
	e.pos=goal(e)
	e.time=HIT
	e.landed=true
	for i in DROPS:
		e.drops.append({"way":-heading(e).rotated(rng.randf_range(-.9,.9))*rng.randf_range(50,170),"size":rng.randf_range(1.6,4.0),"life":rng.randf_range(.25,.5)})
	if e.lead: field.sounds.play("prick")

func advance(delta):
	for f in field.flights.active:
		if f.get("style")==field.flights.styles.INJECTION and f.wait<=0:
			follow(f).time=(f.age-field.flights.LAUNCH)*f.duration_scale
	if !shots: return
	field.dirty=true
	for e in shots:
		if e.landed: e.time+=delta
	shots=shots.filter(func(e): return e.time<HIT+TAIL if e.landed else field.flights.active.any(func(f): return is_same(f,e.flight)))
	redraw()

func heading(e):
	return Vector2(-e.turn*.80,.60)

# Остриё, наклон, размер, прозрачность и поршень в текущий момент.
func pose(e):
	var way=heading(e)
	var tip=goal(e)
	var t=e.time
	var ready=tip-way*46
	var result={"tip":tip+way*13,"angle":way.angle(),"size":1.0,"fade":1.0,"press":0.0}
	if t<HIT:
		var fly=smoothstep(0,ARRIVE,t)
		var pull=18*smoothstep(ARRIVE,HIT-.09,t)
		var stab=pow(clampf((t-HIT+.08)/.08,0,1),2)
		result.tip=e.from.lerp(ready,fly)-Vector2(0,60*sin(PI*fly))-way*pull
		result.tip=result.tip.lerp(tip+way*13,stab)
		result.angle+=e.turn*1.5*(1-fly)
		result.size=lerpf(.35,1.0,fly)+.12*sin(PI*fly)
		result.fade=smoothstep(0,.10,t)
	else:
		var late=t-HIT
		var out=smoothstep(LEAVE,TAIL,late)
		result.press=smoothstep(PRESS.x,PRESS.y,late)
		result.tip-=way*(70*out)
		result.fade=1-out
	return result

func draw_tools():
	for e in shots:
		var q=pose(e)
		if q.fade<=.01: continue
		var flip=Vector2(1,-1 if e.turn>0 else 1)*q.size
		for shade in [1.0,0.0]:
			tools.draw_set_transform(q.tip+Vector2(8,13)*shade,q.angle,flip)
			tools.draw_texture_rect(field.white_pixel,Rect2(Vector2(-SIZE.x,-SIZE.y*.5),SIZE),false,Color(q.fade,q.press,shade,1))

# Капли от укола и тёплая волна, которая расходится по портрету вслед за поршнем.
func _draw():
	for e in shots:
		if !e.landed: continue
		var late=e.time-HIT
		var p=goal(e)
		for d in e.drops:
			var t=late/d.life
			if t>=1: continue
			var q=p+d.way*late+Vector2(0,260*late*late)
			draw_circle(q,d.size*(1-t*.6),Color(.58,.82,1,1-t*t),true,-1,true)
			draw_circle(q-Vector2.ONE*d.size*.3,d.size*.35*(1-t),Color(1,1,1,1-t),true,-1,true)
		if !alive(e): continue
		var warm=clampf((late-PRESS.x)/.55,0,1)
		if warm<=0 or warm>=1: continue
		var half=Vector2(field.card_width(e.victim),field.unit_height(e.victim))*.5-Vector2.ONE*4
		var middle=field.unit_center(e.victim)
		for i in 5:
			var r=(18+110*warm)*(1-i*.11)
			var ring=PackedVector2Array()
			for j in 41: ring.append(middle+(p+Vector2.from_angle(j*TAU/40)*r-middle).clamp(-half,half))
			draw_polyline(ring,Color(1,.62,.24,.26*(1-warm)*(1-i*.16)),7,true)

# Укол вдавливает карту, затем она мелко вздрагивает.
func push(target):
	for e in shots:
		if !e.landed or !is_same(e.victim,target): continue
		var late=e.time-HIT
		return heading(e)*15*cos(late*24)*exp(-late*9)
	return Vector2.ZERO

func squash(target):
	for e in shots:
		if !e.landed or !is_same(e.victim,target): continue
		var late=e.time-HIT
		var k=-.05*cos(late*24)*exp(-late*9)
		# Пока поршень идёт вниз, карта набирает силу.
		return Vector2.ONE*(1+.05*sin(PI*clampf((late-PRESS.x)/.6,0,1)))+Vector2(k,-k)
	return Vector2.ONE
