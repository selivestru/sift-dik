extends Node2D

# Снаряды заклинаний. Стиль задаёт поле hit_style в каталоге,
# оно обязательно для урона и Безмолвия.
enum Part { BALL, PUFF, SPLASH, SMEAR, WAVE, RUSH }
const SNOWBALL="snowball"
const KICK="kick"
const SHOCKWAVE="shockwave"
const SILENCE="silence"
const WATER="water"
const BARRAGE="barrage"
const INJECTION="injection"
const Water=preload("res://animations/water_shot.gd")
const Flurry=preload("res://animations/fist_flurry.gd")
const Injection=preload("res://animations/injection.gd")
# Множитель времени полёта: снежок летит мягко, удар длится вместе с замахом.
const PACE={SNOWBALL:1.5,KICK:1.3,SILENCE:1.3,WATER:Water.HIT/.42,BARRAGE:Flurry.HIT/.42,INJECTION:Injection.HIT/.42,SHOCKWAVE:SHOCK_HIT*SHOCK_SLOW/.42}
const LIFE={SNOWBALL:1.30,KICK:.55,SILENCE:.85,WATER:.60,BARRAGE:.40,INJECTION:.40,SHOCKWAVE:.60*SHOCK_SLOW}
# Волна подогнана под shockwave.wav, секунды от его начала: гул, толчок, главный удар.
# На экране всё идёт в SHOCK_SLOW раз дольше. Звук не растягиваем, а запускаем позже,
# чтобы главный удар по-прежнему совпадал.
const SHOCK_SLOW=1.2
const SHOCK_HIT=.79
const SHOCK_SOUND_DELAY=SHOCK_HIT*(SHOCK_SLOW-1)
const WINDUP=.60
const PULL=40.0
const FREEZE=.075
const RETURN=.26
@onready var flights=get_parent()
@onready var field=flights.field
# Следы попаданий живут отдельно от чисел: они видны и при уроне в Щит.
var marks=[]
# Волна по всему полю рисуется отдельно.
var wave=preload("res://animations/secret_wave.gd").new()
# Безмолвие рисуется без шейдера ударов.
var water=Water.new()
var flurry=Flurry.new()
var injection=Injection.new()
# Эффекты с отдельными слоями на поле. У каждого свои land, push и squash.
var scenes={WATER:water,BARRAGE:flurry,INJECTION:injection}
var hush=preload("res://animations/silence_mark.gd").new()
var freeze=0.0

func _ready():
	material=ShaderMaterial.new()
	material.shader=preload("res://shaders/hits.gdshader")
	show_behind_parent=true
	wave.field=field
	add_child(hush)

func clear():
	marks.clear()
	freeze=0.0
	wave.clear()
	for scene in scenes.values(): scene.clear()
	hush.queue_redraw()
	queue_redraw()

func land(f):
	marks.append({"style":f.style,"target":f.victim,"source":f.source,"pos":flights.endpoint(f),
		"direction":Vector2.ZERO if f.victim==null else (flights.endpoint(f)-f.start).normalized(),"age":0.0,"seed":randf()})
	if scenes.has(f.style): scenes[f.style].land(f)
	if f.style==SHOCKWAVE: wave.strike()
	if f.style==SNOWBALL: field.sounds.play("snow")
	if f.style==KICK:
		field.sounds.play("low_blow")
		freeze=FREEZE

# Удар замирает на миг контакта. Возвращает true, пока время остановлено.
func hold(delta):
	if freeze<=0: return false
	freeze-=delta
	return true

func advance(delta):
	for f in flights.active:
		if f.get("style")==SHOCKWAVE and f.age<flights.HIT: wave.approach((1-flights.progress(f))*SHOCK_HIT*SHOCK_SLOW,f.start)
	wave.advance(delta)
	for scene in scenes.values(): scene.advance(delta)
	if marks:
		for m in marks: m.age+=delta
		marks=marks.filter(func(m): return m.age<LIFE[m.style])
		field.dirty=true
	hush.queue_redraw()
	queue_redraw()

func silencing():
	return marks.any(func(m): return m.style==SILENCE)

# Рикошет «Ничьей!» попадает в Репутацию отдельно от полёта.
func splash(side):
	marks.append({"style":WATER,"target":side,"source":null,"pos":field.reputation_pos(side),"direction":Vector2.ZERO,"age":0.0,"seed":randf()})

func fresh_style(target):
	for m in marks:
		if m.age==0 and (m.style==SHOCKWAVE or is_same(m.target,target)): return m.style
	return ""

func moves_icon(entry):
	return flights.active.any(func(f): return is_same(f.source,entry) and f.get("style")==KICK)

func progress(f,t):
	return t if f.style in [KICK,SHOCKWAVE] or scenes.has(f.style) else t*(.72+.28*t)

func point(f,t):
	if f.style==SHOCKWAVE or scenes.has(f.style): return f.start
	var a=f.start
	var b=flights.endpoint(f)
	if f.style==KICK:
		var direction=(b-a).normalized()
		var back=a-direction*PULL
		if t<WINDUP: return a.lerp(back,1-pow(1-t/WINDUP,3))
		return back.lerp(b-direction*16,pow((t-WINDUP)/(1-WINDUP),2.4))
	return a.lerp(b,t)-Vector2(0,arc(f)*4*t*(1-t))

func arc(f):
	return clampf(f.start.distance_to(flights.endpoint(f))*.30,52,105)

# Карту подбрасывает по направлению удара и возвращает на место.
func push(target):
	var thrown=wave.push(target) if target is Dictionary else Vector2.ZERO
	for scene in scenes.values():
		if thrown==Vector2.ZERO: thrown=scene.push(target)
	if thrown!=Vector2.ZERO: return thrown
	for m in marks:
		if m.style==KICK and is_same(m.target,target) and m.age<.42:
			var t=m.age/.42
			return m.direction*27*cos(t*8.5)*pow(1-t,2)+m.direction.orthogonal()*5*sin(t*23)*pow(1-t,2)
	return Vector2.ZERO

func squash(target):
	for m in marks:
		if m.style==KICK and is_same(m.target,target) and m.age<.42:
			var t=m.age/.42
			var k=cos(t*9.5)*pow(1-t,2)
			return Vector2(1+.10*k,1-.15*k)
	for scene in scenes.values():
		var scale_now=scene.squash(target)
		if scale_now!=Vector2.ONE: return scale_now
	return Vector2.ONE

# Следующее действие ждёт, пока эффект на поле не закончится.
func blocking():
	return scenes.values().any(func(scene): return scene.blocking())

func part(kind,center,size,t,seed_value,alpha=1.0,angle=0.0):
	draw_set_transform(center,angle)
	draw_texture_rect(field.white_pixel,Rect2(-size*.5,size),false,Color(kind/10.0,t,seed_value,alpha))
	draw_set_transform(Vector2.ZERO)

func alive(target):
	return target is int or (target.life>0 and field.game.units.any(func(u): return is_same(u,target)))

func _draw():
	if field.intro: return
	for f in flights.active:
		if f.get("style","")=="" or f.age>=flights.HIT: continue
		var t=flights.progress(f)
		if f.style==SNOWBALL: draw_snowball(f,t)
		elif f.style==KICK and t>WINDUP: draw_rush(f,t)
	for m in marks:
		if m.style==SNOWBALL: draw_snow(m)
		elif m.style==KICK and m.age<.5: part(Part.WAVE,m.pos+m.direction*26,Vector2(230,230),m.age/.5,m.seed,1.0,m.direction.angle())

func draw_snowball(f,t):
	for i in range(12,0,-1):
		var u=t-i*.030
		if u<=0: continue
		var drift=Vector2(sin(i*7.3)*4,i*.9)
		part(Part.PUFF,point(f,u)+drift,Vector2.ONE*(20+i*1.9),i/13.0,fposmod(i*.37,1))
	var p=point(f,t)
	# В верхней точке ком ближе к зрителю.
	part(Part.BALL,p,Vector2.ONE*(42+15*sin(PI*t)),fposmod(t*2.2,1),0)

func draw_rush(f,t):
	# След начинается за краем значка, чтобы не закрывать рисунок.
	var head=point(f,t)-(flights.endpoint(f)-f.start).normalized()*(field.spells.icon_radius()*1.2)
	var tail=point(f,maxf(WINDUP,t-.26))
	var delta=head-tail
	if delta.length()<6 or delta.dot(flights.endpoint(f)-f.start)<=0: return
	part(Part.RUSH,(head+tail)*.5,Vector2(delta.length(),64),1.0,0,1.0,delta.angle())

func draw_snow(m):
	var dead=!alive(m.target)
	var center=m.pos if dead else (flights.endpoint({"kind":flights.Kind.DAMAGE,"victim":m.target}))
	if !dead or m.age<.3:
		if m.target is int:
			# Число Репутации должно быстро открыться.
			if m.age<.75: part(Part.SMEAR,center,Vector2(88,88),m.age/.75,m.seed,.92)
		else:
			var size=minf(field.card_width(m.target),field.unit_height(m.target)-26)
			var shift=Vector2(0,-10 if m.target.side else 10)
			part(Part.SMEAR,center+shift,Vector2.ONE*size,m.age/LIFE[SNOWBALL],m.seed)
	if m.age<.55: part(Part.SPLASH,m.pos,Vector2(210,210),m.age/.55,m.seed)
	# Комья падают по дуге, крупные отлетают ближе.
	var t=m.age/.85
	if t>=1: return
	for i in 18:
		var kick=fposmod(sin(i*78.233+m.seed*17)*437.58,1.0)
		var direction=Vector2.from_angle(i*2.39996+m.seed*TAU)
		var p=m.pos+direction*(8+(1-pow(1-t,2.2))*(34+60*kick))+Vector2(0,-26*t+128*t*t)
		part(Part.BALL,p,Vector2.ONE*(15-9*kick)*(1-t*t*.7),fposmod(i*.13+t,1),0,1-smoothstep(.6,1,t))
