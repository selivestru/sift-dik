extends Node2D

# Заклинанию не на кого подействовать: значок трескается на своём месте и разлетается осколками.
const MEDAL=preload("res://shaders/spell_fizzle.gdshader")
const LIGHT=preload("res://shaders/flight_glow.gdshader")
# Значок приподнимается, чтобы игрок узнал заклинание, затем идут трещины и раскол.
# Подогнано под spell_fizzle.wav: треск с 0,24 с, главный удар на 0,46 с.
const CRACK=.24
const BREAK=.46
# Следующее заклинание можно начинать, осколки догасают сами.
const GONE=.90
const LAST=1.20
const LIFT=20.0
const RAYS=8
const SPARKS=30
# Половина стороны квадрата, в котором шейдер рисует значок радиусом 33.
const QUAD=36.0
const RADIUS=33.0
const PALE=Color("fff6cf")
var field
var entry=null
var age=0.0
var origin=Vector2.ZERO
var pieces=[]
var sparks=[]
var rng=RandomNumberGenerator.new()
var medal=Node2D.new()
var over=Node2D.new()
var lights=Node2D.new()

func _ready():
	medal.material=ShaderMaterial.new()
	medal.material.shader=MEDAL
	lights.material=ShaderMaterial.new()
	lights.material.shader=LIGHT
	medal.draw.connect(draw_medal)
	lights.draw.connect(draw_lights)
	over.draw.connect(draw_over)
	for layer in [medal,lights,over]: add_child(layer)

func start(source,p):
	entry=source
	origin=p
	age=0.0
	field.sounds.play("spell_fizzle")
	split()
	sparks.clear()
	for i in SPARKS:
		sparks.append({"direction":Vector2.from_angle(rng.randf()*TAU),"speed":rng.randf_range(30,125),
			"size":rng.randf_range(1.2,3.4),"life":rng.randf_range(.3,.65)})
	redraw()

func clear():
	entry=null
	redraw()

# Обычный значок в очереди скрыт, пока его заменяет этот эффект.
func holds(source):
	return entry!=null and is_same(source,entry)

func blocking():
	return entry!=null and age<GONE

func advance(delta):
	if entry==null: return
	age+=delta
	if age>=LAST: entry=null
	redraw()

func redraw():
	for layer in [self,medal,lights,over]: layer.queue_redraw()

# Восемь клиньев вокруг смещённого центра, каждый разбит на внутренний и внешний осколок.
func split():
	pieces.clear()
	var hub=Vector2(.08,-.06)
	var angles=[]
	var joints=[]
	for i in RAYS:
		angles.append((i+rng.randf_range(-.28,.28))*TAU/RAYS+.2)
		joints.append(hub+Vector2.from_angle(angles[i])*rng.randf_range(.32,.54))
	for i in RAYS:
		var next=(i+1)%RAYS
		var end=angles[next]+(TAU if next==0 else 0.0)
		add_piece([hub,joints[i],joints[next]])
		var outer=[joints[i]]
		for j in 6: outer.append(Vector2.from_angle(lerpf(angles[i],end,j/5.0)))
		outer.append(joints[next])
		add_piece(outer)

func add_piece(points):
	var center=Vector2.ZERO
	for p in points: center+=p
	center/=points.size()
	# Вбок осколки летят слабее, чтобы не задевать подпись и соседние значки.
	var push=center.normalized()*rng.randf_range(95,215)*(.55+center.length())*Vector2(.65,1)
	pieces.append({"points":points,"center":center,"spin":rng.randf_range(-7,7),"flip":rng.randf_range(4,11),
		"velocity":push+Vector2(rng.randf_range(-18,18),rng.randf_range(-120,-30))})

func lift():
	return LIFT*(1-pow(1-minf(1,age/CRACK),3))

func zoom():
	return field.spells.icon_radius()/RADIUS*(1+lift()*.014)

func center():
	var tremble=smoothstep(.10,CRACK,age)*(1-smoothstep(BREAK,BREAK+.05,age))
	return origin+Vector2(sin(age*151),cos(age*127))*2.0*tremble

func shade(gray,light,alpha):
	return Color(gray,clampf(light*.5,0,1),1.0 if entry.side else 0.0,alpha)

func _draw():
	if entry==null: return
	var fade=1-smoothstep(BREAK,BREAK+.12,age)
	if fade<=0: return
	# Чем выше значок, тем дальше и мягче тень.
	var height=lift()
	for i in 7:
		draw_circle(center()+Vector2(height*.35,4+height*.8),RADIUS*zoom()*.9+i*(1.2+height*.10),Color(0,0,0,.085*fade),true,-1,true)

func draw_medal():
	if entry==null: return
	var texture=field.spells.icon_texture(field.spells.shown_kind(entry))
	var size=zoom()
	var p=center()
	if age<BREAK:
		var tint=shade(.55*smoothstep(CRACK,BREAK,age),1.0,1.0)
		medal.draw_texture_rect(texture,Rect2(p-Vector2.ONE*QUAD*size,Vector2.ONE*QUAD*size*2),false,tint)
		return
	var t=age-BREAK
	var fade=1-smoothstep(.38,LAST-BREAK,t)
	for piece in pieces:
		var at=p+piece.center*RADIUS*size+piece.velocity*(1-exp(-t*3.2))/3.2+Vector2(0,300*t*t)
		# Осколок переворачивается: сжимается и ловит свет.
		var flip=cos(t*piece.flip)
		var squeeze=(1.0 if flip>=0 else -1.0)*maxf(.18,absf(flip))
		var tint=shade(.55,.85+.6*absf(flip),fade)
		var points=PackedVector2Array()
		var uv=PackedVector2Array()
		for v in piece.points:
			var local=(v-piece.center)*RADIUS*size*(1-.25*t)*Vector2(1,squeeze)
			points.append(at+local.rotated(piece.spin*t))
			uv.append(v*RADIUS/(QUAD*2)+Vector2(.5,.5))
		medal.draw_polygon(points,[tint],uv,texture)

func draw_over():
	if entry==null: return
	var p=center()
	var size=RADIUS*zoom()
	if age>CRACK and age<BREAK:
		var grow=smoothstep(CRACK,BREAK-.03,age)
		for i in range(0,pieces.size(),2):
			var hub=p+pieces[i].points[0]*size
			var joint=p+pieces[i].points[1]*size
			var rim=p+pieces[i+1].points[1]*size*.97
			over.draw_line(hub,hub.lerp(joint,minf(1,grow*2)),Color(PALE,.95),1.8,true)
			if grow>.5: over.draw_line(joint,joint.lerp(rim,grow*2-1),Color(PALE,.9),1.5,true)
	var owner_tint=field.spells.ROSE if entry.side else field.spells.SKY
	for spark in sparks:
		var t=(age-BREAK)/spark.life
		if t<=0 or t>=1: continue
		var at=p+spark.direction*(14+(1-exp(-t*3.5))*spark.speed)+Vector2(0,70*t*t)
		var axis=spark.direction*spark.size*2.6*(1-t)
		var normal=spark.direction.orthogonal()*spark.size*.7*(1-t)
		var tint=Color(PALE.lerp(owner_tint,t),1-t*t)
		over.draw_primitive(PackedVector2Array([at-axis,at+normal,at+axis*.6,at-normal]),PackedColorArray([tint,tint,tint,tint]),PackedVector2Array())

func draw_lights():
	if entry==null or age<BREAK: return
	var flash=.75*pow(1-minf(1,(age-BREAK)/.22),2)
	if flash>0: lights.draw_texture_rect(field.white_pixel,Rect2(center()-Vector2.ONE*100,Vector2.ONE*200),false,Color(PALE,flash))
