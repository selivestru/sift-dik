extends Node2D

# Собственные снаряды заклинаний. Стиль задаёт поле hit_style в каталоге,
# без него skill_flights.gd рисует общий огненный снаряд.
enum Part { BALL, PUFF, SPLASH, SMEAR, WAVE, RUSH, SHOCK }
const SNOWBALL="snowball"
const KICK="kick"
const SHOCKWAVE="shockwave"
# Множитель времени полёта: снежок летит мягко, удар длится вместе с замахом.
const PACE={SNOWBALL:1.5,KICK:1.3,SHOCKWAVE:SHOCK_HIT*SHOCK_SLOW/.42}
const LIFE={SNOWBALL:1.30,KICK:.55,SHOCKWAVE:.60*SHOCK_SLOW}
# Волна подогнана под shockwave.wav, секунды от его начала: гул, толчок, главный удар.
# На экране всё идёт в SHOCK_SLOW раз дольше. Звук не растягиваем, а запускаем позже,
# чтобы главный удар по-прежнему совпадал.
const SHOCK_SLOW=1.2
# Движение ease-in: медленное начало и разгон. Энергия стягивается к значку до толчка.
# Фронт трогается раньше, на толчке выходит из-за значка и на ударе задевает скамейки.
const SHOCK_START=.45
const SHOCK_BURST=.61
const SHOCK_HIT=.79
const SHOCK_SOUND_DELAY=SHOCK_HIT*(SHOCK_SLOW-1)
# Второй, слабый фронт идёт вместе с раскатами после удара.
const ECHO_DELAY=.09
const ECHO_TIME=.42
const SHOCK_REACH=Vector2(560,268)
const SHOCK_LIMIT=1.6
const WINDUP=.60
const PULL=40.0
const FREEZE=.075
const RETURN=.26
@onready var flights=get_parent()
@onready var field=flights.field
# Следы попаданий живут отдельно от чисел: они видны и при уроне в Щит.
var marks=[]
var freeze=0.0

func _ready():
	material=ShaderMaterial.new()
	material.shader=preload("res://shaders/hits.gdshader")
	show_behind_parent=true

func clear():
	marks.clear()
	freeze=0.0
	queue_redraw()

func land(f):
	marks.append({"style":f.style,"target":f.victim,"source":f.source,"pos":flights.endpoint(f),
		"direction":Vector2.ZERO if f.victim==null else (flights.endpoint(f)-f.start).normalized(),"age":0.0,"seed":randf()})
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
	if marks:
		for m in marks: m.age+=delta
		marks=marks.filter(func(m): return m.age<LIFE[m.style])
		field.dirty=true
	queue_redraw()

func fresh_style(target):
	for m in marks:
		if m.age==0 and (m.style==SHOCKWAVE or is_same(m.target,target)): return m.style
	return ""

func moves_icon(entry):
	return flights.active.any(func(f): return is_same(f.source,entry) and f.get("style")==KICK)

func progress(f,t):
	return t if f.style in [KICK,SHOCKWAVE] else t*(.72+.28*t)

func point(f,t):
	if f.style==SHOCKWAVE: return f.start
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
	return Vector2.ONE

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
		elif f.style==SHOCKWAVE:
			var time=t*SHOCK_HIT
			if time<SHOCK_BURST: draw_shock(f.start,time/SHOCK_BURST-1)
			if time>SHOCK_START: draw_shock(f.start,shock_reach(time))
		elif t>WINDUP: draw_rush(f,t)
	for m in marks:
		if m.style==SNOWBALL: draw_snow(m)
		elif m.style==SHOCKWAVE:
			var t=m.age/LIFE[SHOCKWAVE]
			draw_shock(m.pos,lerpf(1,SHOCK_LIMIT,1-pow(1-t,2)),pow(1-t,1.6))
			var echo=(m.age/SHOCK_SLOW-ECHO_DELAY)/ECHO_TIME
			if echo>0 and echo<1: draw_shock(m.pos,lerpf(.1,1.25,echo*echo),.55*(1-echo*echo))
		elif m.age<.5: part(Part.WAVE,m.pos+m.direction*26,Vector2(230,230),m.age/.5,m.seed,1.0,m.direction.angle())

# Доля пути фронта до скамеек через time секунд от начала волны.
func shock_reach(time):
	return pow(clampf((time-SHOCK_START)/(SHOCK_HIT-SHOCK_START),0,1),3)

# reach: от -1 до 0 энергия стягивается к значку, 1 — фронт на скамейках.
func draw_shock(center,reach,alpha=1.0):
	if reach<0:
		part(Part.SHOCK,center,Vector2.ONE*300,1+reach,1,smoothstep(0,.9,1+reach))
		return
	part(Part.SHOCK,center,SHOCK_REACH*SHOCK_LIMIT*2,reach/SHOCK_LIMIT,0,alpha)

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
