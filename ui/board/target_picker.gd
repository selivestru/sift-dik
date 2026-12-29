extends Node2D

# Выбор врагов или союзника для способности бойца при розыгрыше. Карта ждёт в центре поля,
# модель не меняется до подтверждения. Лучи и подписи рисует spell_controls.gd.
const Card=preload("res://ui/cards/card.gd")
const CENTER=Vector2(640,400)
const ZOOM=.56
var card=null
var index=-1
# Союзник, которого вытеснит боец на полной скамейке.
var replaced=null
var limit=0
# Союзника выбирают обязательно, от врагов можно отказаться.
var ally=false
var targets=[]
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
	return active() and slot==index

func open(slot,victim,rule):
	close()
	index=slot
	replaced=victim
	ally=rule.ally
	limit=mini(rule.count,field.game.chosen_options(rule,0,victim).size())
	card=Card.new()
	card.setup(field.game.hand[slot])
	card.show_grants(field.game,slot)
	card.position=field.hand[slot].position
	card.scale=field.hand[slot].scale
	add_child(card)
	halo.queue_redraw()

func close():
	if !active(): return
	# Карта руки продолжает движение с этого места.
	if index<field.hand.size():
		field.hand[index].position=card.position
		field.hand[index].scale=card.scale
	card.queue_free()
	card=null
	replaced=null
	targets.clear()
	halo.queue_redraw()

func accepts(unit):
	return active() and unit.side==(0 if ally else 1) and unit.life>0 and !is_same(unit,replaced)

func chosen(unit):
	return targets.any(func(t): return is_same(t,unit))

func pick(point):
	var unit=field.at(point,0 if ally else 1)
	return unit if unit!=null and accepts(unit) else null

# Повторный щелчок снимает цель. Последняя доступная цель завершает розыгрыш.
func toggle(unit):
	if chosen(unit): targets=targets.filter(func(t): return !is_same(t,unit))
	elif targets.size()<limit: targets.append(unit)
	if targets.size()==limit: confirm()

func confirm():
	if ally and targets.size()<limit: return
	field.finish_pick(index,replaced,targets.duplicate())

func hit(point):
	return active() and Rect2(-165,-238,330,476).has_point(card.to_local(field.to_global(point)))

func card_at(point):
	return card if hit(field.to_local(point)) else null

func advance(delta):
	if !active(): return
	var k=1-exp(-delta*14)
	card.position=card.position.lerp(CENTER,k)
	card.scale=card.scale.lerp(Vector2.ONE*ZOOM,k)
	halo.queue_redraw()

func draw_halo():
	if !active(): return
	halo.draw_set_transform_matrix(card.transform)
	halo.draw_texture_rect(field.white_pixel,Rect2(-220,-300,440,600),false,Color(1,1,.66 if card.data.factions.size()==2 else .33,1))
	halo.draw_set_transform_matrix(Transform2D.IDENTITY)
