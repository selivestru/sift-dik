extends Node2D

# Розыгрыш бойца на свободное место. Отпущенная карта выходит в центр поля,
# задерживается, сжимается и улетает на скамейку. Модель меняется в момент посадки.
const Card=preload("res://ui/cards/card.gd")
const CENTER=Vector2(640,400)
const ZOOM=.56
const RISE=.22
const HOLD=.50
const FALL=.30
const FLASH=.42
const LIGHT=Color("bfe9ff")
const GLOW=Color("5ab8ff")
var card=null
var index=-1
var elapsed=0.0
var origin=Vector2.ZERO
var origin_zoom=ZOOM
# Место посадки. Задано только пока боец выходит из модели.
var landing=null
# Возраст и место вспышки после посадки.
var flash_age=FLASH
var flash_rect=Rect2()
var halo=Node2D.new()
# Свечение поверх карты и вспышка на скамейке.
var light=Node2D.new()
@onready var field=get_parent()

func _ready():
	z_index=70
	halo.material=ShaderMaterial.new()
	halo.material.shader=preload("res://shaders/aura.gdshader")
	halo.draw.connect(draw_halo)
	add_child(halo)
	light.z_index=1
	light.draw.connect(draw_light)
	add_child(light)

func active():
	return card!=null

func holds(slot):
	return active() and slot==index

# Новый боец садится в конец скамейки.
func seat():
	var count=field.game.group(0).size()
	return Vector2(field.bench_x(count,count+1),field.BENCH.get_center().y)

func seat_size():
	return Vector2(95,field.BENCH_HEIGHT)+Vector2.ONE*2*field.RIM

func open(slot):
	close()
	index=slot
	elapsed=0.0
	origin=field.hand[slot].position
	origin_zoom=field.hand[slot].scale.x
	card=Card.new()
	card.setup(field.game.hand[slot])
	card.position=origin
	card.scale=Vector2.ONE*origin_zoom
	add_child(card)
	redraw()

func close():
	if !active(): return
	card.queue_free()
	card=null
	index=-1
	redraw()

func clear():
	close()
	landing=null
	flash_age=FLASH
	redraw()

func redraw():
	halo.queue_redraw()
	light.queue_redraw()

func card_at(point):
	if !active(): return null
	return card if Rect2(-165,-238,330,476).has_point(card.to_local(point)) else null

static func glide(t):
	return t*t*t*(t*(t*6-15)+10)

# Доля пути от центра до скамейки.
func fall_progress():
	return clampf((elapsed-RISE-HOLD)/FALL,0,1)

func advance(delta):
	if flash_age<FLASH:
		flash_age+=delta
		light.queue_redraw()
	if !active(): return
	elapsed+=delta
	var rise=1-pow(1-clampf(elapsed/RISE,0,1),3)
	var fall=glide(fall_progress())
	var shown=ZOOM*(1+.025*smoothstep(RISE,RISE+HOLD,elapsed))
	var seated=seat_size()/Vector2(330,476)
	card.position=origin.lerp(CENTER,rise).lerp(seat(),fall)
	card.scale=Vector2.ONE*lerpf(origin_zoom,shown,rise)
	card.scale=card.scale.lerp(seated,fall)
	redraw()
	if elapsed>=RISE+HOLD+FALL: land()

func land():
	var slot=index
	var spot=seat()
	flash_rect=Rect2(spot-seat_size()*.5,seat_size())
	flash_age=0.0
	close()
	landing=spot
	field.deploy(slot,null,0)
	landing=null

func draw_halo():
	if !active(): return
	halo.draw_set_transform_matrix(card.transform)
	halo.draw_texture_rect(field.white_pixel,Rect2(-220,-300,440,600),false,Color(1,1,.66 if card.data.factions.size()==2 else .33,1.0-fall_progress()))
	halo.draw_set_transform_matrix(Transform2D.IDENTITY)

func draw_light():
	if active():
		# Перед посадкой карта превращается в сгусток света.
		var glow=smoothstep(0.0,.8,fall_progress())
		if glow>0:
			light.draw_set_transform_matrix(card.transform)
			for i in 4:
				light.draw_rect(Rect2(-165,-238,330,476).grow(i*18),Color(GLOW,.16*glow))
			light.draw_rect(Rect2(-165,-238,330,476),Color(LIGHT,.85*glow))
			light.draw_set_transform_matrix(Transform2D.IDENTITY)
	if flash_age>=FLASH: return
	var t=flash_age/FLASH
	var fade=pow(1-t,2)
	for i in 5:
		light.draw_rect(flash_rect.grow(i*(3+9*t)),Color(GLOW,.17*fade))
	light.draw_rect(flash_rect,Color(LIGHT,.95*fade))
	light.draw_arc(flash_rect.get_center(),36+80*(1-pow(1-t,3)),0,TAU,56,Color(LIGHT,(1-t)*.8),5*(1-t)+.5,true)
