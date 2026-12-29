extends Node2D

# Отклик колоды: искра и вспышка. Золотые — карты внутри усилены, искра летит из значка заклинания, рядом числа прибавки.
# Красные — следующая карта этой стороны подорожала, искра летит от бойца, чисел нет.
const Fonts=preload("res://ui/fonts.gd")
const GOLD=Color("ffc452")
const PALE=Color("fff3ba")
const RED=Color("ff4a63")
const PINK=Color("ffc9d0")
const STAT_COLORS=[Color("ffcc58"),Color("ff8caa")]
# Момент, когда усиление долетает до бойцов на поле. Колода отвечает одновременно с ними.
const HIT=.50
# Полная длина эффекта и момент, с которого из колоды могут выходить карты.
const LIFE=1.30
const HOLD=1.00
const DECK=Vector2(80,112)
var active=[]
var lights=Node2D.new()
@onready var field=get_parent()

func _ready():
	z_index=11
	lights.material=ShaderMaterial.new()
	lights.material.shader=preload("res://shaders/flight_glow.gdshader")
	lights.draw.connect(draw_lights)
	add_child(lights)

# Сигнал приходит, только если в колоде есть подходящие бойцы.
func start(source,grant):
	active.append({"source":source,"side":source.side,
		"bonus":[grant.power,grant.health],"start":field.spells.flight_origin(source),"age":0.0,"tint":GOLD,"pale":PALE})
	redraw()

func surcharge(side,source):
	active.append({"source":source,"side":side,"start":field.unit_center(source),"age":0.0,"tint":RED,"pale":PINK})
	redraw()

func running(source):
	return active.any(func(f): return is_same(f.source,source))

func hold(source):
	return HOLD if running(source) else 0.0

func clear():
	active.clear()
	redraw()

func advance(delta):
	if !active: return
	for f in active:
		f.age+=delta
		if !f.has("bonus") and f.age>=HIT and f.age-delta<HIT: field.sounds.play("countdown")
	active=active.filter(func(f): return f.age<LIFE)
	redraw()

func redraw():
	queue_redraw()
	lights.queue_redraw()

func place(f):
	return field.DECK_POS[f.side]

func frame(f,grow=0.0):
	return Rect2(place(f)-DECK*.5,DECK).grow(grow)

func outline(rect,tint,width):
	var box=StyleBoxFlat.new()
	box.draw_center=false
	box.border_color=tint
	box.set_border_width_all(width)
	box.set_corner_radius_all(9)
	draw_style_box(box,rect)

func fill(rect,tint):
	var box=StyleBoxFlat.new()
	box.bg_color=tint
	box.set_corner_radius_all(8)
	draw_style_box(box,rect)

func glow(p,r,tint,opacity):
	if opacity>0: lights.draw_texture_rect(field.white_pixel,Rect2(p-Vector2.ONE*r,Vector2.ONE*r*2),false,Color(tint,opacity))

func path(f,t):
	var a=f.start
	var b=place(f)
	var diff=b-a
	var lift=Vector2(0,1 if f.side else -1)*60
	return a.bezier_interpolate(a+diff*.3+lift,b-diff*.25+lift,b,t)

func flight(f):
	var t=clampf(f.age/HIT,0,1)
	return t*t*(2-t)

# «+2» цветов атаки и здоровья над колодой соперника уходят вниз, над своей вверх.
func numbers(f,since):
	if !f.has("bonus") or since<0 or field.prediction!=null: return
	var t=clampf(since/.80,0,1)
	var fade=1-smoothstep(.55,1,t)
	var pop=1+.5*pow(1-smoothstep(0,.15,since),2)
	var center=place(f)+Vector2(0,(92+12*t) if f.side else (-76-12*t))
	draw_set_transform(center,0,Vector2.ONE*pop)
	for i in 2:
		var origin=Vector2(-46+46*i,8)
		var label="+"+str(f.bonus[i])
		draw_string_outline(Fonts.display,origin,label,HORIZONTAL_ALIGNMENT_CENTER,46,25,7,Color(Color("100b19"),fade))
		draw_string(Fonts.display,origin,label,HORIZONTAL_ALIGNMENT_CENTER,46,25,Color(STAT_COLORS[i],fade))
	draw_set_transform(Vector2.ZERO)

func draw_lights():
	for f in active:
		var since=f.age-HIT
		if since<0:
			var t=flight(f)
			for i in 9:
				if t>=i*.02: glow(path(f,t-i*.02),42.0 if i==0 else 24.0,f.tint,.9*(1-i/9.0))
		else: glow(place(f),150,f.tint,.85*pow(1-clampf(since/.55,0,1),2))

func _draw():
	for f in active: draw_spark(f)

func draw_spark(f):
	var since=f.age-HIT
	if since<0:
		var t=flight(f)
		var p=path(f,t)
		var last=p
		for i in range(1,21):
			var w=1-i/21.0
			var q=path(f,maxf(0,t-.012*i))
			draw_line(last,q,Color(f.tint,w*.86),6*w,true)
			draw_line(last,q,Color(Color.WHITE,w*.86),2*w,true)
			last=q
		if !f.has("bonus"):
			draw_circle(p,8,f.tint,true,-1,true)
			draw_circle(p,4,Color.WHITE,true,-1,true)
			return
		draw_circle(p,13,Color("522e0d"),true,-1,true)
		draw_arc(p,13,0,TAU,40,GOLD,1.5,true)
		for offset in [-3,3]:
			var tip=p+Vector2(0,offset-3)
			draw_polyline([tip+Vector2(-7,5),tip,tip+Vector2(7,5)],Color("fff4ac"),3,true)
		return
	var t=clampf(since/.60,0,1)
	fill(frame(f),Color(f.pale,.75*pow(1-t,3)))
	outline(frame(f,2),Color(f.pale,1-t),3)
	outline(frame(f,2+26*(1-pow(1-t,2))),Color(f.tint,.8*pow(1-t,1.5)),2)
	numbers(f,since)
