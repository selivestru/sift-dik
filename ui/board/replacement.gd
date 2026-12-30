extends Node2D

# Замена бойца на полной скамейке. Карта ждёт в центре поля, пока выбирают,
# кого она вытеснит, затем падает на его место. Луч и подписи рисует spell_controls.gd.
const Card=preload("res://ui/cards/card.gd")
const Shatter=preload("res://animations/countdown_break.gd")
const CENTER=Vector2(640,400)
const ZOOM=.56
const FLIGHT=.40
const FLASH=.34
# Соперник сначала показывает карту и цель.
const ENEMY_TURN=.38
const ENEMY_HOLD=1.35
const HOT=Color("ffd48a")
var card=null
var index=-1
var side=0
# Кого вытесняем. До щелчка игрока пусто.
var target=null
# Враги, уже выбранные для способности нового бойца.
var chosen=[]
var falling=false
var elapsed=0.0
var origin=Vector2.ZERO
var origin_zoom=ZOOM
var landing=null
var aimed=null
var aim_age=0.0
var debris=[]
var halo=Node2D.new()
@onready var field=get_parent()

func _ready():
	z_index=70
	halo.material=ShaderMaterial.new()
	halo.material.shader=preload("res://shaders/aura.gdshader")
	halo.draw.connect(draw_halo)
	add_child(halo)

func active():
	return card!=null

func holds(slot):
	return active() and side==0 and slot==index

func open(slot,owner=0,victim=null):
	close()
	index=slot
	side=owner
	target=victim
	falling=false
	elapsed=0.0
	aim_age=0.0
	aimed=null
	z_index=70
	card=Card.new()
	card.setup((field.game.enemy_hand if side else field.game.hand)[slot])
	card.show_grants(field.game,slot,side)
	if side:
		origin=Vector2(CENTER.x,field.area.position.y+35)
		origin_zoom=.30
		card.face_down=true
	else:
		origin=field.hand[slot].position
		origin_zoom=field.hand[slot].scale.x
	card.position=origin
	card.scale=Vector2.ONE*origin_zoom
	add_child(card)
	halo.queue_redraw()

func close():
	if !active(): return
	# Карта руки продолжает движение с этого места.
	if side==0 and index<field.hand.size():
		field.hand[index].position=card.position
		field.hand[index].scale=card.scale
	card.queue_free()
	card=null
	target=null
	aimed=null
	falling=false
	chosen=[]
	halo.queue_redraw()

func clear():
	close()
	landing=null
	debris.clear()
	queue_redraw()

func drop(victim):
	target=victim
	falling=true
	elapsed=0.0
	origin=card.position
	origin_zoom=card.scale.y
	z_index=90

# Старый боец раскалывается поверх нового. Гибелью это не считается.
func destroy(unit):
	debris.append({"unit":unit,"age":0.0})

func pick(point):
	if !active() or side or falling: return null
	return field.at(point,0)

func hit(point):
	return active() and !falling and Rect2(-165,-238,330,476).has_point(card.to_local(field.to_global(point)))

func card_at(point):
	return card if hit(field.to_local(point)) else null

static func glide(t):
	return t*t*t*(t*(t*6-15)+10)

func advance(delta):
	for item in debris: item.age+=delta
	if debris:
		debris=debris.filter(func(d): return d.age<Shatter.DURATION-Shatter.SPLIT)
		field.dirty=true
		queue_redraw()
	if !active(): return
	elapsed+=delta
	var goal=target if side or falling else pick(field.pointer)
	if side and !falling and elapsed<ENEMY_TURN: goal=null
	if (goal==null)!=(aimed==null) or !is_same(goal,aimed):
		aimed=goal
		aim_age=0.0
	aim_age+=delta
	halo.queue_redraw()
	if falling:
		var t=clampf(elapsed/FLIGHT,0,1)
		var fall=glide(clampf((t-.12)/.88,0,1))
		card.position=(origin+Vector2(0,-22*smoothstep(0,.25,t))).lerp(target.pos,fall)
		card.rotation=(target.pos.x-origin.x)*.0005*sin(PI*fall)
		card.scale=Vector2.ONE*lerpf(origin_zoom*(1+.06*smoothstep(0,.2,t)),.31,fall)
		if t>=1:
			field.sounds.play("unit_land")
			field.deploy(index,target,side,-1,chosen)
	elif side:
		var t=clampf(elapsed/ENEMY_TURN,0,1)
		var angle=PI*(1-smoothstep(.2,1,t))
		card.position=origin.lerp(CENTER,glide(t))
		card.face_down=cos(angle)<0
		card.scale=Vector2(maxf(.02,absf(cos(angle))),1)*lerpf(origin_zoom,ZOOM,glide(t))
		if elapsed>=ENEMY_HOLD: drop(target)
	else:
		var k=1-exp(-delta*14)
		card.position=card.position.lerp(CENTER,k)
		card.scale=card.scale.lerp(Vector2.ONE*ZOOM,k)

func draw_halo():
	if !active() or card.face_down: return
	halo.draw_set_transform_matrix(card.transform)
	halo.draw_texture_rect(field.white_pixel,Rect2(-220,-300,440,600),false,Color(1,1,.66 if card.data.factions.size()==2 else .33,1))
	halo.draw_set_transform_matrix(Transform2D.IDENTITY)

func _draw():
	for item in debris:
		if item.age>=FLASH: continue
		var t=item.age/FLASH
		var size=Vector2(field.card_width(item.unit),field.unit_height(item.unit))
		draw_rect(Rect2(item.unit.pos-size*.5,size),Color(1,.93,.78,.75*pow(1-t,3)))
		draw_arc(item.unit.pos,30+72*(1-pow(1-t,3)),0,TAU,56,Color(HOT,(1-t)*.9),5*(1-t)+.5,true)
