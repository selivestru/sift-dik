extends Node2D

# «Монета Томми»: значок заклинания становится толстой монетой, её подбрасывают,
# она кувыркается, падает на стол, дребезжит и показывает сторону.
# Исход уже выбрала модель: анимация лишь приводит к нему.
# Подогнано под coin_toss.wav: щелчок на 0,30 с, удар на 1,30 с, отскоки на 1,52 и 1,65 с.
# Монета собрана, щелчок, удар о стол, два отскока, лежит, показан исход.
const FORM=.16
const GO=.30
const LAND=1.30
const BOUNCES=[Vector3(LAND,1.52,46),Vector3(1.52,1.65,15)]
const VERDICT=1.86
# Угадали: монета вспыхивает и отдаёт прибавку. Не угадали: замах и удар по бойцу.
const WON=2.50
const WINDUP=2.42
const STRIKE=2.62
const TAIL=.60
const TURNS=5
const LIFT=.7
const GRAVITY=900.0
const WIN=Color("ffc452")
const LOSE=Color("ff5a4c")
const SILVER=Color("b9c6d8")
const Fonts=preload("res://ui/fonts.gd")
const Crystal=preload("res://animations/attune_crystal.gd")
const Catalog=preload("res://cards/catalog.gd")
# Где монета лежит на рендерах 1920×1080: центр и радиус в пикселях.
const FACES={Catalog.DEER:Vector3(889,301,247),Catalog.BEE:Vector3(866,455,203)}
# Рендеры граней держим в памяти, чтобы бросок не начинался с рывка.
const ART={Catalog.DEER:preload("res://art/coin_deer.webp"),Catalog.BEE:preload("res://art/coin_bee.webp")}
# Постановка: место падения, размер, высота броска, затемнение поля.
const RADIUS=54.0
const PEAK=330.0
const DIM=.42
var field
var entry=null
var target=null
var won=false
var age=0.0
var origin=Vector2.ZERO
var spot=Vector2.ZERO
var direction=Vector2.UP
var chips=[]
var rng=RandomNumberGenerator.new()
var light=Node2D.new()
var view=ColorRect.new()
var over=Node2D.new()

func _ready():
	light.material=ShaderMaterial.new()
	light.material.shader=preload("res://shaders/flight_glow.gdshader")
	light.draw.connect(draw_light)
	view.mouse_filter=Control.MOUSE_FILTER_IGNORE
	view.material=ShaderMaterial.new()
	view.material.shader=preload("res://shaders/coin_toss.gdshader")
	view.hide()
	over.draw.connect(draw_over)
	for layer in [light,view,over]: add_child(layer)

func start(source,p,guessed):
	entry=source
	won=guessed
	origin=p
	spot=p
	age=0.0
	chips.clear()
	target=field.game.affected(entry)[0]
	direction=(aim()-spot).normalized()
	# Лицом вверх монета ложится выпавшей стороной, обратная сторона — вторая.
	set_face("front",entry.landed)
	set_face("back",Catalog.BEE if entry.landed==Catalog.DEER else Catalog.DEER)
	view.material.set_shader_parameter("tint",WIN if won else LOSE)
	pose()
	redraw()
	field.sounds.play("coin_toss")

func set_face(slot,kind):
	var texture=ART[kind]
	var size=Vector2(texture.get_size())
	var at=FACES[kind]
	view.material.set_shader_parameter(slot,texture)
	view.material.set_shader_parameter(slot+"_area",Vector4(at.x/size.x,at.y/size.y,at.z/size.x,at.z/size.y))

func clear():
	entry=null
	target=null
	chips.clear()
	view.hide()
	redraw()

# Монета проступает поверх значка очереди, затем полностью его заменяет.
func holds(source):
	return entry!=null and age>=FORM and is_same(source,entry)

# Сколько места монета занимает в очереди: подпись слева отодвигается вместе с её ростом.
func extent(source):
	return RADIUS*smoothstep(0,GO,age) if entry!=null and is_same(source,entry) else 0.0

func finish_time():
	return WON if won else STRIKE

# До этого момента модель не меняется: прибавка или урон приходят вместе с исходом.
func blocking():
	return entry!=null and age<finish_time()

func leaving():
	return entry!=null and !won and age>=WINDUP

func redraw():
	for layer in [self,light,over]: layer.queue_redraw()

func advance(delta):
	if entry==null: return
	var before=age
	age+=delta
	field.dirty=true
	if before<LAND and age>=LAND: burst(spot,14,SILVER,150)
	if before<finish_time() and age>=finish_time():
		burst(spot if won else aim(),34 if won else 22,WIN if won else LOSE,260)
		if !won: field.sounds.play("low_blow")
	for c in chips: fall(c,delta)
	chips=chips.filter(func(c): return c.age<c.life)
	if age>=finish_time()+TAIL:
		clear()
		return
	pose()
	redraw()

func aim():
	return field.unit_center(target)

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

func burst(p,count,tint,power):
	for i in count:
		var out=Vector2.from_angle(rng.randf()*TAU)
		chips.append({"pos":p+out*RADIUS*.8,"height":3.0,"way":out*Vector2(1,.75)*rng.randf_range(.3,1)*power,"rise":rng.randf_range(40,220),
			"age":0.0,"life":rng.randf_range(.3,.6),"size":rng.randf_range(2,5.5),"tint":tint if i%3 else Color("fff0cf"),
			"axis":Vector3(rng.randf()-.5,rng.randf()-.5,.3).normalized(),"angle":rng.randf()*TAU,"turn":rng.randf_range(-14,14)})

# Точка на столе и высота над ним.
func place(moment):
	if moment<LAND:
		var u=clampf((moment-GO)/(LAND-GO),0,1)
		# Перед щелчком монету прижимает к столу.
		return {"pos":origin.lerp(spot,u)+Vector2(0,5*smoothstep(FORM,GO,moment)*(1-smoothstep(GO,GO+.05,moment))),"height":PEAK*4*u*(1-u)}
	for b in BOUNCES:
		if moment<b.y:
			var u=(moment-b.x)/(b.y-b.x)
			return {"pos":spot,"height":b.z*4*u*(1-u)}
	if won or moment<WINDUP-.22: return {"pos":spot,"height":0.0}
	if moment<WINDUP:
		var u=smoothstep(WINDUP-.22,WINDUP,moment)
		return {"pos":spot-direction*30*u,"height":34*u}
	if moment<STRIKE:
		var u=pow((moment-WINDUP)/(STRIKE-WINDUP),2.2)
		return {"pos":(spot-direction*30).lerp(aim()-direction*12,u),"height":34*(1-u)}
	# После удара монета отлетает обратно и гаснет.
	var late=(moment-STRIKE)/TAIL
	return {"pos":aim()-direction*(12+95*(1-pow(1-minf(late,1),2)))+direction.orthogonal()*40*late,"height":70*4*late*(1-late)}

func screen(q):
	return q.pos-Vector2(0,q.height*LIFT)

func rotation_at(moment):
	# На старте видна выбранная сторона, в конце — выпавшая.
	var first=0.0 if won else PI
	var u=clampf((moment-GO)/(LAND-GO),0,1)
	var basis=Basis(Vector3.RIGHT,lerpf(first,TAU*TURNS,u))
	# В полёте ось чуть гуляет, после падения монета дребезжит по краю.
	var air=.30*sin(PI*u)
	basis=Basis(Vector3.UP,air*sin(moment*7))*basis
	if moment>LAND:
		var rattle=.62*pow(1-clampf((moment-LAND)/(VERDICT-LAND),0,1),1.5)
		var turn=(moment-LAND)*(16+moment*9)
		basis=Basis(Vector3(cos(turn),sin(turn),0),rattle)*basis
	if !won and moment>WINDUP: basis=Basis(Vector3(-direction.y,direction.x,0),(moment-WINDUP)*24)*basis
	return basis

func pose():
	var late=age-finish_time()
	var fade=smoothstep(.02,FORM,age)
	var q=place(age)
	var size=lerpf(field.spells.icon_radius(),RADIUS,smoothstep(0,GO,age))*(1+q.height/420)
	var heat=0.0
	if age>VERDICT:
		var shown=age-VERDICT
		heat=.42*exp(-shown*7)+.06
		if won: heat+=.70*smoothstep(WON-.18,WON,age)
	if late>0:
		fade=1-smoothstep(0,.30 if won else TAIL*.8,late)
		if won: size*=1+.35*smoothstep(0,.3,late)
	# Щелчок сжимает монету, удар о стол — тоже.
	size*=1-.10*smoothstep(FORM,GO,age)*(1-smoothstep(GO,GO+.06,age))
	size*=1-.09*exp(-absf(age-LAND)*26)
	view.show()
	# Запас вокруг монеты нужен для сглаживания края, такой же в шейдере.
	view.size=Vector2.ONE*size*2.24
	view.position=screen(q)-view.size*.5
	view.material.set_shader_parameter("rot",rotation_at(age))
	view.material.set_shader_parameter("heat",minf(1,heat))
	view.material.set_shader_parameter("fade",fade)

# Бойца отбрасывает ударом монеты.
func push(unit):
	if entry==null or won or age<STRIKE or !is_same(unit,target): return Vector2.ZERO
	var late=age-STRIKE
	return direction*22*cos(late*20)*exp(-late*9)

func shade():
	return smoothstep(.05,GO,age)*(1-smoothstep(finish_time()-.12,finish_time()+.25,age))

func ellipse(p,size,opacity):
	draw_set_transform(p,0,Vector2(1,.72))
	draw_circle(Vector2.ZERO,size,Color(0,0,.02,opacity),true,-1,true)
	draw_set_transform(Vector2.ZERO)

func _draw():
	if entry==null: return
	if DIM>0:
		# Боец, которого касается бросок, остаётся светлым.
		var frame=Rect2(aim()-Vector2(field.card_width(target),field.unit_height(target))*.5,Vector2(field.card_width(target),field.unit_height(target))).grow(16)
		var all=field.area
		var tint=Color(Color("050b17"),DIM*shade())
		draw_rect(Rect2(all.position,Vector2(all.size.x,frame.position.y-all.position.y)),tint)
		draw_rect(Rect2(all.position.x,frame.end.y,all.size.x,all.end.y-frame.end.y),tint)
		draw_rect(Rect2(all.position.x,frame.position.y,frame.position.x-all.position.x,frame.size.y),tint)
		draw_rect(Rect2(frame.end.x,frame.position.y,all.end.x-frame.end.x,frame.size.y),tint)
	var q=place(age)
	var gone=1-smoothstep(0,.25,age-finish_time())
	# Чем выше монета, тем дальше и мягче её тень.
	var p=q.pos+Vector2(q.height*.30+5,q.height*.34+10)
	for i in 6: ellipse(p,RADIUS*(1+q.height/420)*(1.18-.13*i),.17/(1+q.height/120)*smoothstep(0,FORM,age)*gone)
	for c in chips: ellipse(c.pos+Vector2(c.height*.25+1,c.height*.3+2),c.size*.7,.45*(1-c.age/c.life)/(1+c.height/50))
	var hit=(age-LAND)/.34
	if hit>0 and hit<1:
		draw_set_transform(spot+Vector2(0,8),0,Vector2(1,.72))
		draw_circle(Vector2.ZERO,RADIUS+70*(1-pow(1-hit,2)),Color(SILVER,.5*(1-hit)),false,5*(1-hit)+.5,true)
		draw_set_transform(Vector2.ZERO)

func glow(p,size,tint,opacity):
	if opacity>.005: light.draw_texture_rect(field.white_pixel,Rect2(p-size,size*2),false,Color(tint,opacity))

func draw_light():
	if entry==null: return
	var p=screen(place(age))
	if age>GO and age<LAND:
		glow(p,Vector2.ONE*RADIUS*2.1,SILVER,.30)
		for i in 7: glow(screen(place(maxf(GO,age-.013*(i+1)))),Vector2.ONE*(RADIUS*1.1-i*4),SILVER,.10*(1-i/7.0))
	glow(origin,Vector2.ONE*110,Color.WHITE,.55*exp(-absf(age-GO)*22))
	glow(spot,Vector2(150,110),SILVER,.6*exp(-maxf(0,age-LAND)*12) if age>=LAND else 0.0)
	if age>VERDICT:
		var tint=WIN if won else LOSE
		glow(p,Vector2.ONE*RADIUS*2.6,tint,(.30+.55*exp(-(age-VERDICT)*6))*(1-smoothstep(0,.3,age-finish_time())))
	var late=age-finish_time()
	if late>=0: glow(spot if won else aim(),Vector2.ONE*150,WIN if won else LOSE,.8*exp(-late*9))

func draw_over():
	if entry==null: return
	for c in chips:
		var left=1-smoothstep(c.life*.6,c.life,c.age)
		Crystal.draw_shard(over,c.pos-Vector2(0,c.height*LIFT),c.size*(.45+.55*left),Basis(c.axis,c.angle),c.tint,left)
	var shown=age-VERDICT
	if shown<0: return
	var alpha=smoothstep(0,.08,shown)*(1-smoothstep(finish_time()+.10,finish_time()+.45,age))
	var tint=WIN if won else LOSE
	var x=spot.x+RADIUS+26
	var pop=1+.35*pow(1-smoothstep(0,.18,shown),2)
	over.draw_set_transform(Vector2(x,spot.y-4),0,Vector2.ONE*pop)
	words(Catalog.Lang.t("Угадали!" if won else "Не угадали"),Vector2.ZERO,31,Color(tint,alpha),alpha)
	over.draw_set_transform(Vector2.ZERO)
	words(Catalog.Lang.t(Catalog.lookup(entry.landed).fell),Vector2(x+1,spot.y+22),17,Color(Color("fff5dc"),alpha),alpha)

func words(message,p,size,tint,alpha):
	over.draw_string_outline(Fonts.display,p,message,HORIZONTAL_ALIGNMENT_LEFT,-1,size,8,Color(Color("0b1322"),.95*alpha))
	over.draw_string(Fonts.display,p,message,HORIZONTAL_ALIGNMENT_LEFT,-1,size,tint)
