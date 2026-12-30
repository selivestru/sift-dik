extends Node2D

# Возврат бойца в руку: блокирующий замахивается и бьёт его своей картой, тот кувырком улетает к хозяину.
# Карта летит плитой с толщиной, тенью и бликом. С одной стороны на ней лицо бойца, с другой карта руки,
# у соперника вместо неё рубашка. Модель уже вернула карту, до посадки поле её прячет.
const Card=preload("res://ui/cards/card.gd")
const WINDUP=.26
const HIT=.34
const LAND=1.16
const TIME=1.30
# Искры и пыль догорают уже после посадки.
const TAIL=.4
const SWING=34.0
const PUNCH=62.0
const HEIGHT=250.0
# Нечётное число полуоборотов кладёт карту нужной стороной вверх.
const TURNS=3
# Расстояние до зрителя: чем меньше, тем сильнее перспектива.
const FOCUS=900.0
const GRID=6
const LAYERS=5
const CARD=Vector2(400,560)
const CARD_DETAIL=1.15
const UNIT_DETAIL=3.0
const EDGE=Color(.36,.25,.11)
const GOLD=Color("ffd98a")
const DUST=Color("b9a58a")
const LIGHT=Vector3(-.35,-.55,.76)
var field
var active=[]
var lights=Node2D.new()
var rng=RandomNumberGenerator.new()
var cells=PackedInt32Array()
var haze=GradientTexture2D.new()

func _ready():
	lights.material=ShaderMaterial.new()
	lights.material.shader=preload("res://shaders/flight_glow.gdshader")
	lights.draw.connect(draw_lights)
	add_child(lights)
	for y in GRID:
		for x in GRID:
			var i=y*(GRID+1)+x
			cells.append_array([i,i+1,i+GRID+2,i,i+GRID+2,i+GRID+1])
	haze.gradient=Gradient.new()
	haze.gradient.set_color(0,Color.WHITE)
	haze.gradient.set_color(1,Color(1,1,1,0))
	haze.fill=GradientTexture2D.FILL_RADIAL
	haze.fill_from=Vector2(.5,.5)
	haze.fill_to=Vector2(1,.5)

# card — карта в руке игрока, у соперника null. delay — сколько боец ещё стоит на поле.
func start(unit,card,delay):
	if card!=null: card.hide()
	active.append({"unit":unit,"card":card,"side":unit.side,"keeper":field.game.unit_at_lane(1-unit.side,unit.lane),
		"age":-delay,"faces":[],"parts":[],"struck":false,"home":false})

func hiding(card):
	return active.any(func(e): return !e.home and is_same(e.card,card))

func waiting(side):
	return active.filter(func(e): return e.side==side and !e.home).size()

func blocking():
	return active.any(func(e): return !e.home)

# Веер соперника раздвигается заранее, пока карта летит.
func opening(side):
	var room=0.0
	for e in active:
		if e.side==side and !e.home: room+=smoothstep(HIT,LAND,e.age)
	return room

func unit_at(p):
	for e in active:
		if !e.faces or e.home: continue
		var now=pose(e)
		var half=now.half*FOCUS/(FOCUS-now.height)
		if Rect2(now.pos-half,half*2).has_point(p): return e.unit
	return null

func clear():
	for e in active: settle(e)
	active.clear()
	redraw()

func redraw():
	queue_redraw()
	lights.queue_redraw()

func texture_of(node,size):
	var view=SubViewport.new()
	view.size=size
	view.transparent_bg=true
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	view.add_child(node)
	add_child(view)
	return view

# Лицо бойца и карту руки снимаем в текстуры один раз, дальше двигаются только плиты.
func prepare(e):
	var u=e.unit
	e.from=u.pos
	e.half=Vector2(field.card_width(u),field.unit_height(u))*.5+Vector2.ONE*field.RIM
	var face=Node2D.new()
	face.position=e.half*UNIT_DETAIL
	face.draw.connect(field.unit_cut.draw_face.bind(face,u,e.half*2,UNIT_DETAIL))
	var card=Card.new()
	card.setup(Card.Catalog.base_id(u.card_id))
	card.face_down=e.side==1
	if e.card!=null: card.grants=e.card.grants
	card.position=CARD*.5*CARD_DETAIL
	card.scale=Vector2.ONE*CARD_DETAIL
	e.faces=[texture_of(face,Vector2i(e.half*2*UNIT_DETAIL)),texture_of(card,Vector2i(CARD*CARD_DETAIL))]
	# Место в руке с учётом всех, кто ещё летит туда же.
	var slot=0
	for other in active:
		if is_same(other,e): break
		if other.side==e.side and !other.home: slot+=1
	if e.side:
		var count=field.enemy_hand_count()
		var spread=float(count+waiting(1))
		e.dest=field.enemy_hand_pos(count+slot,spread)
		e.angle=field.enemy_hand_angle(count+slot,spread)
		e.zoom=.27
	else:
		var count=field.hand_count()
		var spread=count+waiting(0)
		var a=(count+slot-(spread-1)*.5)/maxf(1,spread*.5)
		e.dest=Vector2(field.slot_x(count+slot,false,spread),field.area.end.y+38+a*a*10)
		e.angle=a*.068
		e.zoom=.38

func advance(delta):
	if !active: return
	for e in active:
		e.age+=delta
		if e.age<0: continue
		if !e.faces and !e.home: prepare(e)
		for p in e.parts: p.age+=delta
		e.parts=e.parts.filter(func(p): return p.age<p.life)
		if !e.struck and e.age>=HIT:
			e.struck=true
			field.sounds.play("low_blow")
			field.sounds.draw_card(e.side)
			scatter(e)
		if !e.home and e.age>=TIME: settle(e)
	active=active.filter(func(e): return e.age<TIME+TAIL)
	field.dirty=true
	redraw()

# Карта легла в руку. Дальше её ведёт обычный веер.
func settle(e):
	e.home=true
	for view in e.faces: view.queue_free()
	e.faces=[]
	if e.card==null: return
	if e.has("dest"):
		e.card.position=e.dest
		e.card.rotation=e.angle
		e.card.scale=Vector2.ONE*e.zoom
	e.card.show()
	e.card=null

# В какую сторону уходит карта: вверх к сопернику или вниз к игроку.
func away(e):
	return -1.0 if e.side else 1.0

# Блокирующий отходит, резко бьёт и возвращается на место.
func offset(unit):
	for e in active:
		if e.age<0 or !is_same(e.keeper,unit): continue
		var reach=0.0
		if e.age<WINDUP: reach=-SWING*sin(e.age/WINDUP*PI*.5)
		elif e.age<HIT: reach=lerpf(-SWING,PUNCH,pow((e.age-WINDUP)/(HIT-WINDUP),1.6))
		else: reach=PUNCH*cos(minf(1,(e.age-HIT)/.46)*PI*.5)
		return Vector2(0,away(e)*reach)
	return Vector2.ZERO

func pose(e):
	var way=away(e)
	if e.age<HIT:
		# Предчувствует удар: дрожит и чуть откидывается.
		var fear=smoothstep(.05,HIT,e.age)
		return {"pos":e.from+Vector2(sin(e.age*95)*2.2*fear,0),"height":0.0,"tilt":-way*.10*fear,"turn":0.0,"half":e.half}
	var t=clampf((e.age-HIT)/(LAND-HIT),0,1)
	var arc=sin(PI*t)
	var pos=e.from.lerp(e.dest,1-pow(1-t,1.7))+Vector2(arc*(70 if e.from.x<640 else -70),0)
	if e.age>LAND:
		var after=e.age-LAND
		pos.y+=way*16*sin(after*24)*exp(-after*11)
	return {"pos":pos,"height":HEIGHT*sin(PI*pow(t,.85)),"tilt":-way*PI*TURNS*(1-pow(1-t,1.35)),
		"turn":e.angle*t+arc*.55,"half":e.half.lerp(CARD*.5*e.zoom,smoothstep(.12,.55,t))}

func scatter(e):
	var edge=e.from-Vector2(0,away(e)*e.half.y)
	for i in 26:
		var push=(Vector2.from_angle(rng.randf()*TAU)+Vector2(0,away(e)*.9))*rng.randf_range(126,420)
		e.parts.append({"dust":false,"pos":edge+Vector2(rng.randf_range(-.7,.7)*e.half.x,0),"push":push,"size":rng.randf_range(.8,2.0),
			"life":rng.randf_range(.2,.5),"age":0.0,"tint":GOLD.lerp(Color.WHITE,rng.randf()*.5)})
	for i in 16:
		e.parts.append({"dust":true,"pos":edge+Vector2(rng.randf_range(-.9,.9)*e.half.x,rng.randf_range(-5,5)),
			"push":Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(34,170),"size":rng.randf_range(14,34),
			"life":rng.randf_range(.35,.7),"age":0.0,"tint":DUST})

# Один слой плиты в перспективе. depth — сдвиг слоя по толщине, streak — где идёт блик, без него слой ровный.
func layer(now,axes,height,texture,depth,color,flipped,streak=null):
	var points=PackedVector2Array()
	var uvs=PackedVector2Array()
	var tints=PackedColorArray()
	for y in GRID+1:
		for x in GRID+1:
			var uv=Vector2(x,y)/GRID
			var v=axes*Vector3((uv.x*2-1)*now.half.x,(uv.y*2-1)*now.half.y,depth)
			points.append(now.pos+Vector2(v.x,v.y)*FOCUS/maxf(120,FOCUS-v.z-height))
			# С обратной стороны картинка перевёрнута, поэтому читаем её снизу вверх.
			if flipped: uv.y=1-uv.y
			uvs.append(uv)
			var shine=1.0 if streak==null else exp(-pow((uv.x+uv.y*.5-streak)/.16,2))
			tints.append(Color(color,color.a*shine))
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),cells,points,tints,uvs,PackedInt32Array(),PackedFloat32Array(),texture.get_rid())

func draw_plate(e):
	var now=pose(e)
	var axes=Basis(Vector3.BACK,now.turn)*Basis(Vector3.RIGHT,now.tilt)
	var normal=axes*Vector3.BACK
	var back=normal.z<0
	var facing=-1.0 if back else 1.0
	normal*=facing
	var texture=e.faces[int(back)].get_texture()
	# Тень уходит дальше и мягче с высотой.
	var ground=now.duplicate()
	ground.pos+=Vector2(.16,.24)*now.height+Vector2(3,4)
	var center=ground.pos
	for i in 7:
		if i: ground.pos=center+Vector2.from_angle(i*TAU/6)*(2+now.height*.055)
		layer(ground,axes,0.0,texture,0.0,Color(0,0,0,.115*(1-minf(.5,now.height/700))),back)
	var light=clampf(normal.dot(LIGHT.normalized()),0,1)
	for i in range(LAYERS,0,-1): layer(now,axes,now.height,texture,-facing*i*1.3,EDGE*Color(.5+light*.8,.5+light*.8,.5+light*.8),back)
	var level=minf(1,.42+.72*light)
	layer(now,axes,now.height,texture,0.0,Color(level,level,level),back)
	var lean=normal.x+normal.y
	if absf(lean)>.03: layer(now,axes,now.height,texture,facing*.3,Color(1,1,1,.55*minf(1,absf(lean)*2.2)),back,.75+lean*1.1)

func _draw():
	for e in active:
		if e.age<0: continue
		if e.faces: draw_plate(e)
		for p in e.parts:
			var t=p.age/p.life
			var slow=exp(-p.age*5)
			var pos=p.pos+p.push*(1-slow)/5
			if p.dust:
				var extent=Vector2.ONE*p.size*(1+t)
				draw_texture_rect(haze,Rect2(pos-extent,extent*2),false,Color(p.tint,.34*(1-t)))
				continue
			pos+=Vector2(0,240*p.age*p.age)
			var tail=(p.push*slow+Vector2(0,480*p.age))*.03
			draw_line(pos-tail,pos,Color(p.tint,(1-t)*.3),p.size*3,true)
			draw_line(pos-tail,pos,Color(p.tint,1-t),p.size,true)

func draw_lights():
	for e in active:
		if !e.struck: continue
		var extent=Vector2(170,80)
		var center=e.from-Vector2(0,away(e)*e.half.y)
		lights.draw_texture_rect(field.white_pixel,Rect2(center-extent,extent*2),false,Color(GOLD,.9*exp(-(e.age-HIT)*11)))
