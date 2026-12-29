extends Node2D

# «Шквал ударов»: руки бьют от заклинателя вглубь стола, левой и правой по очереди. Урон и Оглушение приходят с последним прямым.
# Время до него ведёт skill_flights.gd. Моменты ударов совпадают с flurry.wav.
const BEATS=[.17,.29,.40,.50,.60]
const HIT=.95
const TAIL=.70
const HOLD=.38
# Разгон кулака. У последнего удара рука сначала поднимается к зрителю и замирает.
const RUSH=.10
const LAST_RUSH=.30
const RECOIL=.13
const LAST_RECOIL=.24
const FIST=preload("res://art/effects/fist.webp")
# Костяшки на снимке руки, доля его размера.
const TIP=Vector2(.505,.235)
var field
var runs=[]
var rng=RandomNumberGenerator.new()
var dust=Node2D.new()
var fists=Node2D.new()
var glow=Node2D.new()
var soft=GradientTexture2D.new()

func _ready():
	z_as_relative=false
	# Ниже заклинания, чтобы рука не закрывала его текст.
	z_index=field.spells.z_index-1
	soft.width=64
	soft.height=64
	soft.fill=GradientTexture2D.FILL_RADIAL
	soft.fill_from=Vector2(.5,.5)
	soft.fill_to=Vector2(1,.5)
	soft.gradient=Gradient.new()
	soft.gradient.offsets=PackedFloat32Array([0,.35,1])
	soft.gradient.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.45),Color(1,1,1,0)])
	glow.material=CanvasItemMaterial.new()
	glow.material.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD
	fists.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	dust.draw.connect(draw_dust)
	fists.draw.connect(draw_fists)
	glow.draw.connect(draw_glow)
	for layer in [dust,fists,glow]: add_child(layer)

func clear():
	runs.clear()
	redraw()

func redraw():
	for layer in [dust,fists,glow]: layer.queue_redraw()

func blocking():
	return runs.any(func(e): return e.time<HIT+HOLD)

# Место карты без толчков, чтобы кулак не гонялся за ней.
func center(e):
	return e.pos if e.landed else field.unit_center(e.victim)-push(e.victim)

# Игрок бьёт вверх, соперник вниз.
func ahead(e):
	return -1.0 if e.victim.side else 1.0

func follow(f):
	for e in runs:
		if is_same(e.flight,f): return e
	var e={"flight":f,"victim":f.victim,"time":0.0,"landed":false,"pos":Vector2.ZERO,"beats":[],"heard":false}
	var up=ahead(e)
	for i in BEATS.size():
		var side=1.0 if i%2 else -1.0
		e.beats.append({"time":BEATS[i],"side":side,"way":Vector2(-side*.45,up*.9).normalized(),"force":.36+.05*i,
			"spot":Vector2(side*rng.randf_range(12,24),rng.randf_range(-20,12)),"seed":rng.randf()})
	e.beats.append({"time":HIT,"side":-1.0,"way":Vector2(0,up),"force":1.0,"spot":Vector2(0,-4),"seed":rng.randf()})
	runs.append(e)
	return e

func land(f):
	var e=follow(f)
	e.pos=center(e)
	e.time=HIT
	e.landed=true

func advance(delta):
	for f in field.flights.active:
		if f.get("style")==field.flights.styles.BARRAGE and f.wait<=0:
			follow(f).time=maxf(0,(f.age-field.flights.LAUNCH)*f.duration_scale)
	if !runs: return
	field.dirty=true
	for e in runs:
		if e.landed: e.time+=delta
		if e.heard: continue
		e.heard=true
		field.sounds.play("flurry")
	runs=runs.filter(func(e): return e.time<HIT+TAIL if e.landed else field.flights.active.any(func(f): return is_same(f,e.flight)))
	redraw()

# Каждый удар толкает карту в свою сторону и сминает её.
func push(target):
	var total=Vector2.ZERO
	for e in runs:
		if is_same(e.victim,target): total+=shove(e)
	return total

func shove(e):
	var total=Vector2.ZERO
	for b in e.beats:
		var late=e.time-b.time
		if late>=0: total+=b.way*34*b.force*cos(late*20)*exp(-late*9)
	return total

func squash(target):
	var k=0.0
	for e in runs:
		if !is_same(e.victim,target): continue
		for b in e.beats:
			var late=e.time-b.time
			if late>=0: k+=.14*b.force*cos(late*22)*exp(-late*11)
	return Vector2(1+k*.6,1-k)

# Левая рука — отражение правой.
func paint(tip,angle,size,left,tint):
	fists.draw_set_transform(tip,angle,Vector2(-1 if left else 1,1))
	fists.draw_texture_rect(FIST,Rect2(-TIP*size,Vector2.ONE*size),false,tint)

# Чем ближе рука к зрителю, тем дальше от неё тень.
func hand(tip,angle,size,left,alpha,height):
	for i in 3: paint(tip+Vector2(.55,1)*height*(.75+.25*i),angle,size*(1+.02*i),left,Color(0,0,0,.15*alpha))
	paint(tip,angle,size,left,Color(1,1,1,alpha))

func draw_fists():
	for e in runs:
		for i in e.beats.size():
			var last=i==e.beats.size()-1
			var b=e.beats[i]
			var t=e.time-b.time
			var rush=LAST_RUSH if last else RUSH
			var recoil=LAST_RECOIL if last else RECOIL
			if t<-rush or t>recoil: continue
			var up=ahead(e)
			var left=b.side<0
			var tip=center(e)+b.spot
			var home=tip+Vector2(b.side*40,-up*118)
			var size=280.0 if last else 225.0
			var angle=(0.0 if e.victim.side else PI)+b.side*up*.24
			var near
			var alpha
			if t<0:
				var k=1+t/rush
				var drop=pow(clampf((k-.62)/.38,0,1),2.6) if last else pow(k,1.8)
				if last:
					near=smoothstep(0,.55,k)*(1-drop)
					tip=tip.lerp(home,.55*near+.45*(1-smoothstep(0,.55,k)))
				else:
					near=(1-drop)*.8
					tip=tip.lerp(home,1-drop)
				alpha=smoothstep(0,.3,k)
				# Смаз тянется за падающей рукой.
				if drop>.05:
					for g in 3: paint(tip.lerp(home,.11*(g+1)),angle,size*(1+.65*minf(1,near+.1*(g+1))),left,Color(1,1,1,.15*drop))
			else:
				var k=t/recoil
				# После последнего удара кулак ещё давит на карту.
				var away=smoothstep(.35 if last else .1,1,k)
				tip=tip.lerp(home,away*.6)+shove(e)*(1-away)
				near=away*.5
				alpha=1-smoothstep(.45,1,k)
			hand(tip,angle,size*(1+.65*near),left,alpha,8+46*near)
	fists.draw_set_transform(Vector2.ZERO)

func noise(i,shift):
	return fposmod(sin(i*78.233+shift*17.7)*437.58,1.0)

func blob(layer,p,size,tint):
	layer.draw_texture_rect(soft,Rect2(p-size*.5,size),false,tint)

# Пыль клубится и оседает.
func draw_dust():
	for e in runs:
		for b in e.beats:
			var k=(e.time-b.time)/(.30+.36*b.force)
			if k<0 or k>=1: continue
			for i in 5+roundi(7*b.force):
				var r=noise(i,b.seed)
				var way=b.way.rotated((noise(i+31,b.seed)-.5)*3.4)
				var p=center(e)+b.spot+way*(12+(1-pow(1-k,2.6))*(26+58*r)*(.5+.6*b.force))+Vector2(0,-10*k)
				blob(dust,p,Vector2.ONE*(18+26*r)*(.55+.6*b.force)*(.6+.9*k),Color(.80,.76,.72,.26*pow(1-k,1.5)))

# Короткая вспышка и осколки с тёмной и светлой гранью.
func draw_glow():
	for e in runs:
		for b in e.beats:
			var t=e.time-b.time
			var p=center(e)+b.spot
			if t>=0 and t<.10:
				var heat=pow(1-t/.10,2)
				blob(glow,p,Vector2(1.35,1)*(54+56*b.force)*(1.15-.25*heat),Color(1,.72,.42,.42*heat*(.4+.6*b.force)))
				blob(glow,p,Vector2.ONE*(22+24*b.force),Color(1,.94,.82,.62*heat))
			var k=t/(.24+.26*b.force)
			if k<0 or k>=1: continue
			for i in 5+roundi(11*b.force):
				var r=noise(i+7,b.seed)
				var size=(1.6+4.2*b.force*r)*(1-k)
				if size<.5: continue
				var way=b.way.rotated((noise(i+53,b.seed)-.5)*2.5)
				var q=p+way*(8+(1-pow(1-k,2))*(34+92*r)*(.5+.6*b.force))+Vector2(0,70*k*k)
				var axis=Vector2.from_angle(i*2.4+t*(26-40*r))*size
				var side=axis.orthogonal()*(.35+.55*absf(sin(t*30+i)))
				var tint=Color(1,.93,.78,.95).lerp(Color(.95,.45,.18,0),k)
				glow.draw_primitive(PackedVector2Array([q+axis*1.7,q+side,q-axis,q-side]),PackedColorArray([tint,tint*.8,tint*.35,tint*.6]),PackedVector2Array())
