extends Node2D

# Таран: удар раскалывает стол, трещина бежит под картами к кругу Репутации, плиты вздымаются,
# у круга вырастают каменные шипы. Время — секунды после касания. На HIT меняется число.
# Удар записи ram.wav приходится на то же время, поэтому она звучит с начала эффекта.
const HIT=.50
const TAIL=1.55
# Следующая пара не ждёт, пока трещина закроется.
const RELEASE=.95
const SETTLE=1.15
const GO=.05
const STEPS=30
const KICK=26.0
const HOT=Color("ff8a24")
const STONE=Color("2b3b52")
const ROCK=Color("6f86a3")
const Crystal=preload("res://animations/attune_crystal.gd")
var field
var active=[]
var bits=[]
var rng=RandomNumberGenerator.new()
# Трещина лежит под картами, искры и камни летят над ними.
var ground=Node2D.new()
var puff=GradientTexture2D.new()
# Пакет граней и линии, которые ложатся поверх него.
var order=PackedInt32Array()
var corners=PackedVector2Array()
var tints=PackedColorArray()
var seams=[]

func _ready():
	# Ниже чисел урона и карт руки.
	z_index=11
	var ramp=Gradient.new()
	ramp.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.55),Color(1,1,1,0)])
	ramp.offsets=PackedFloat32Array([0,.45,1])
	puff.gradient=ramp
	puff.fill=GradientTexture2D.FILL_RADIAL
	puff.fill_from=Vector2(.5,.5)
	puff.fill_to=Vector2(1,.5)
	ground.show_behind_parent=true
	ground.draw.connect(draw_ground)

func start(source,_charges):
	var side=1-source.side
	var from=field.far_rail(source)
	var to=field.reputation_pos(side)
	var e={"source":source,"side":side,"amount":0,"time":0.0,"from":from,"to":to,
		"way":(to-from).normalized(),"up":field.strike_direction,"landed":false}
	active.append(e)
	begin(e)
	field.sounds.play("ram")

# Урон Тарана ждёт, пока трещина добежит до круга.
func hold(side,amount):
	if !active or active.back().time>0 or active.back().amount or active.back().side!=side: return false
	active.back().amount=amount
	return true

# Урон Тарана от текущего удара. Он не считается излишком Пробивания.
func fresh():
	return active.back().amount if active and active.back().time==0 else 0

func pending(side):
	var total=0
	for e in active:
		if e.side==side and !e.landed: total+=e.amount
	return total

func blocking():
	return active.any(func(e): return e.time<RELEASE)

func clear():
	active.clear()
	bits.clear()
	refresh()

func refresh():
	queue_redraw()
	ground.queue_redraw()
	# Карты и круг двигаются только в начале, в хвосте поле не перерисовываем.
	if active.any(func(e): return e.time<SETTLE): field.dirty=true

func advance(delta):
	if !active and !bits: return
	for i in range(active.size()-1,-1,-1):
		var e=active[i]
		var before=e.time
		e.time+=delta
		if before<HIT and e.time>=HIT:
			e.landed=true
			field.flights.impact(e.side,e.amount,true)
			land(e)
		if e.time>=TAIL:
			active.remove_at(i)
			continue
		run(e,before)
	for b in bits:
		b.age+=delta
		b.way*=exp(-b.drag*delta)
		b.way.y+=b.fall*delta
		b.pos+=b.way*delta
		b.angle+=b.turn*delta
	bits=bits.filter(func(b): return b.age<b.life)
	refresh()

# Круг отбрасывает по ходу удара, затем он возвращается с дрожью.
func jolt(side):
	var total=Vector2.ZERO
	for e in active:
		var t=e.time-HIT
		if e.side!=side or t<0: continue
		total+=e.way*KICK*(t/.03 if t<.03 else cos((t-.03)*22)*exp(-(t-.03)*7.5))
	return total

func bit(kind,pos,way,life,size,tint,drag,fall):
	bits.append({"kind":kind,"pos":pos,"way":way,"life":life*rng.randf_range(.7,1.2),"age":0.0,"size":size,"tint":tint,"drag":drag,"fall":fall,
		"axis":Vector3(rng.randf()-.5,rng.randf()-.5,.3).normalized(),"angle":rng.randf()*TAU,"turn":rng.randf_range(-13,13)})

# Веер вокруг направления way: spread — половина угла.
func spray(kind,count,pos,way,spread,slow,fast,life,small,big,tint,drag,fall):
	for i in count:
		var out=way.rotated(rng.randf_range(-spread,spread))
		var hue=tint.lerp(Color("fff0cf"),rng.randf()*.5) if kind=="spark" else tint.darkened(rng.randf()*.35)
		bit(kind,pos+out*rng.randf_range(0,10),out*rng.randf_range(slow,fast),life,rng.randf_range(small,big),hue,drag,fall)

func draw_puffs(layer):
	for b in bits:
		if b.kind!="puff": continue
		var t=b.age/b.life
		var size=Vector2.ONE*b.size*(.5+1.3*sqrt(t))
		layer.draw_texture_rect(puff,Rect2(b.pos-size*.5,size),false,Color(b.tint,b.tint.a*smoothstep(0,.12,t)*(1-t)))

func _draw():
	for b in bits:
		var t=b.age/b.life
		var left=1-smoothstep(.5,1,t)
		if b.kind=="chunk":
			draw_circle(b.pos+Vector2(5,9),b.size*.8*left,Color(0,0,0,.3*left),true,-1,true)
			Crystal.draw_shard(self,b.pos,b.size*(.45+.55*left),Basis(b.axis,b.angle),b.tint,left)
		elif b.kind=="spark":
			var tail=b.pos-b.way*.022
			var tip=b.pos+b.way*.008+Vector2(.5,0)
			draw_line(tail,tip,Color(b.tint,.28*left),b.size*3.4,true)
			draw_line(tail,tip,Color(b.tint.lerp(Color.WHITE,.35),left),b.size,true)

func begin(e):
	var goal=e.to-e.way*47
	var side=e.way.orthogonal()
	e.path=[]
	for i in STEPS+1:
		var k=float(i)/STEPS
		var sway=sin(k*7.0+1.3)*13*sin(PI*k)
		var jag=rng.randf_range(-9,9)*(1 if i%2 else -1)*minf(1,sin(PI*k)*3)
		e.path.append(e.from.lerp(goal,k)+side*(sway+jag))
	e.wide=[]
	for i in STEPS+1: e.wide.append(rng.randf_range(4.5,8.0)*(1.0 if i>0 and i<STEPS else .5))
	# Плиты по обе стороны: внутренний край поднимается, внешний остаётся на месте.
	e.slabs=[]
	for s in [-1,1]:
		var i=0
		while i<STEPS:
			var j=mini(STEPS,i+rng.randi_range(2,3))
			e.slabs.append({"i":i,"j":j,"side":s,"deep":rng.randf_range(22,40),"skew":rng.randf_range(-.3,.3),"high":rng.randf_range(13,27),"tint":rng.randf_range(-.12,.12)})
			i=j
	e.twigs=[]
	for i in range(3,STEPS-1,3):
		var s=-1 if rng.randf()<.5 else 1
		var line=[e.path[i]]
		var aim=e.way.rotated(s*rng.randf_range(.6,1.2))
		for n in 4: line.append(line.back()+aim.rotated(rng.randf_range(-.6,.6))*rng.randf_range(11,20))
		e.twigs.append({"i":i,"line":line})
	e.spikes=[]
	for i in 9:
		var a=lerpf(-.85,.85,i/8.0)+rng.randf_range(-.08,.08)
		var out=(-e.way).rotated(a)
		e.spikes.append({"at":e.to+out*rng.randf_range(47,56),"out":out,"tall":rng.randf_range(34,62)*(1.15-.35*absf(a)),"wide":rng.randf_range(9,14),"late":rng.randf_range(0,.035)})
	spray("chunk",14,e.from,e.up,1.3,140,460,.55,3.5,8,ROCK,2,760)
	spray("puff",8,e.from,e.up,1.5,50,220,.7,50,90,Color(.6,.62,.68,.3),4,-20)

# Время, прошедшее с прохода трещины через шаг i.
func since(e,i):
	var k=float(i)/STEPS
	return e.time-(GO+(HIT-GO)*pow(k,.62))

func run(e,before):
	for i in STEPS:
		var k=float(i)/STEPS
		var moment=GO+(HIT-GO)*pow(k,.62)
		if before<moment and e.time>=moment:
			var p=e.path[i]
			var s=1 if i%2 else -1
			bit("chunk",p,e.way.orthogonal()*s*rng.randf_range(40,150)+e.way*90+Vector2(0,-rng.randf_range(90,230)),.5,rng.randf_range(3,7.5),ROCK,1.4,820)
			bit("spark",p,-e.way.orthogonal()*s*rng.randf_range(40,240)+Vector2(0,-rng.randf_range(80,320)),.45,rng.randf_range(1,2),HOT,2.5,420)
			bit("puff",p,Vector2(0,-30),.65,rng.randf_range(50,80),Color(.55,.58,.66,.26),3,-10)

func land(e):
	var p=e.to-e.way*49
	spray("spark",50,p,-e.way,1.5,160,800,.5,1,2.4,HOT,4.5,420)
	spray("chunk",26,p,-e.way,1.5,140,560,.7,4,10,ROCK,1.8,820)
	spray("puff",14,p,-e.way,1.7,70,300,.8,60,110,Color(.6,.62,.68,.32),4,-20)

func rise(age):
	if age<=0: return 0.0
	var up=1-pow(1-minf(1,age/.07),3)
	return up*(.62+.38*exp(-age*9))*(1-smoothstep(.42,.85,age))

# Грани копятся и уходят на видеокарту одним пакетом: сотни отдельных вызовов не укладываются в кадр.
func quad(points,colors):
	var first=corners.size()
	corners.append_array(points)
	tints.append_array(colors)
	for i in range(2,points.size()): order.append_array([first,first+i-1,first+i])

func flush():
	if order: RenderingServer.canvas_item_add_triangle_array(ground.get_canvas_item(),order,corners,tints)
	order.clear()
	corners.clear()
	tints.clear()
	for s in seams: ground.draw_polyline(s.line,s.tint,s.width,true)
	seams.clear()

func draw_ground():
	for e in active:
		var over=1-smoothstep(TAIL-.5,TAIL-.03,e.time)
		var side=e.way.orthogonal()
		# Щель: свет на дне, тёмные стенки, со сдвигом для глубины.
		var ages=[]
		var opened=[]
		for i in STEPS+1:
			ages.append(maxf(0,since(e,i)))
			opened.append((1-exp(-ages[i]*30))*over)
		for layer in 4:
			var spread=side*[2.6,1.25,.78,.34][layer]
			var sink=Vector2(0,[0,0,3.0,4.5][layer])
			for i in STEPS:
				if ages[i]<=0: break
				var hot=exp(-ages[i]*2.2)
				var c=Color(0,0,0,.30*over)
				if layer==1: c=Color(.015,.02,.035,over)
				elif layer==2: c=Color(HOT.darkened(.25),(.35+.6*hot)*over)
				elif layer==3: c=Color(1,.86,.5,hot*over)
				var wa=spread*e.wide[i]*opened[i]
				var wb=spread*e.wide[i+1]*opened[i+1]
				var a=e.path[i]+sink*opened[i]
				var b=e.path[i+1]+sink*opened[i+1]
				quad([a-wa,b-wb,b+wb,a+wa],[c,c,c,c])
		flush()
		for twig in e.twigs:
			var a=since(e,twig.i)
			if a<=0: continue
			var grown=minf(1,a/.10)*(twig.line.size()-1)
			for n in twig.line.size()-1:
				var part=clampf(grown-n,0,1)
				if part<=0: break
				var w=(4.0-n*.9)*over
				var tip=twig.line[n].lerp(twig.line[n+1],part)
				ground.draw_line(twig.line[n],tip,Color(.015,.02,.035,.9*over),w+1.5,true)
				ground.draw_line(twig.line[n],tip,Color(HOT,.75*exp(-a*3)*over),w*.45,true)
		# Дальние плиты рисуются первыми.
		for near in [false,true]:
			for s in e.slabs:
				if (s.side*side.y>0)==near: draw_slab(e,s,side,over)
			flush()
		for s in e.spikes: draw_spike(e,s,over)
		flush()
	draw_puffs(ground)

func draw_slab(e,s,side,over):
	var lift=rise(since(e,(s.i+s.j)*.5))
	if lift<=.01: return
	var out=side*s.side
	var gap=out*6.5
	var a=e.path[s.i]+gap+e.way*1.5
	var b=e.path[s.j]+gap-e.way*1.5
	var mid=e.path[(s.i+s.j)/2]+gap
	var far=a.lerp(b,.2)+out*s.deep*(.85+s.skew*.5)
	var end=b.lerp(a,.12)+out*s.deep*(.85-s.skew*.5)
	var up=Vector2(0,-s.high*lift)
	var hot=exp(-since(e,s.i)*2.4)
	# Тень, боковина с отсветом жара, верх с бликом на поднятом крае.
	var dark=Color(0,0,0,.42*lift)
	quad([a+Vector2(7,12)*lift,b+Vector2(7,12)*lift,end+Vector2(6,11),far+Vector2(6,11)],[dark,dark,Color(0,0,0,.2*lift),Color(0,0,0,.2*lift)])
	var wall_low=Color(HOT,over).lerp(Color(.05,.06,.09,over),1-hot)
	var wall_top=Color(.10,.13,.19,over).lerp(Color(HOT.darkened(.45),over),hot*.7)
	var lit=.10+(.22 if out.y>0 else .02)+s.tint
	var top=STONE.lightened(maxf(0,lit)+.18*lift)
	var low=STONE.darkened(.30)
	top.a=over
	low.a=over*minf(1,lift*3)
	if out.y<0:
		# Плита за щелью: видна стенка, обращённая к зрителю.
		quad([a+up,mid+up,end,far],[top,top,low,low])
		quad([mid+up,b+up,end],[top,top,low])
		quad([a,mid,mid+up,a+up],[wall_low,wall_low,wall_top,wall_top])
		quad([mid,b,b+up,mid+up],[wall_low,wall_low,wall_top,wall_top])
	else:
		quad([a,a+up,far],[wall_low,wall_top,low])
		quad([b,b+up,end],[wall_low,wall_top,low])
		quad([a+up,mid+up,end,far],[top,top,low,low])
		quad([mid+up,b+up,end],[top.darkened(.12),top.darkened(.12),low])
	var edge=Color(.72,.82,.95,.75*lift*over).lerp(Color(1,.75,.4,over),hot*.7)
	seams.append({"line":PackedVector2Array([a+up,mid+up,b+up]),"tint":edge,"width":1.6})

# Каменный шип: две грани, светлая и тёмная, у основания жар.
func draw_spike(e,s,over):
	var age=e.time-HIT-s.late+.02
	if age<=0: return
	var grow=(1-pow(1-minf(1,age/.06),3))*(1+.18*exp(-age*14))*(1-smoothstep(.55,.95,age))
	if grow<=.01: return
	var out=s.out
	var tip=s.at+(out*.75+Vector2(0,-.55))*s.tall*grow
	var across=out.orthogonal()*s.wide
	var a=s.at-across
	var b=s.at+across
	var ridge=s.at+out*6+Vector2(0,-3)
	var hot=exp(-age*3)
	var base=Color(HOT,over).lerp(Color(STONE.darkened(.45),over),1-hot*.8)
	var flip=a.x+a.y>b.x+b.y
	var light=Color(STONE.lightened(.42),over)
	var shade=Color(STONE.darkened(.35),over)
	quad([a+Vector2(8,12),b+Vector2(8,12),tip+Vector2(10,18)*grow],[Color(0,0,0,.4*over),Color(0,0,0,.4*over),Color(0,0,0,0)])
	quad([a,ridge,tip],[base,base,shade if flip else light])
	quad([ridge,b,tip],[base,base,light if flip else shade])
	seams.append({"line":PackedVector2Array([ridge,tip]),"tint":Color(.82,.9,1,.7*over*grow),"width":1.4})

# Карты над трещиной подбрасывает, когда она под ними проходит.
func push(unit):
	var total=Vector2.ZERO
	for e in active:
		if is_same(unit,e.source): continue
		var h=field.card_width(unit)*.5+12
		for i in STEPS+1:
			var p=e.path[i]
			if absf(p.x-unit.pos.x)>8 or absf(p.y-unit.pos.y)>90: continue
			var a=since(e,i)
			if a>0 and a<.6: total=Vector2(sin(a*50)*2,-15*sin(minf(PI,a*17)))*exp(-a*3)
			break
	return total
