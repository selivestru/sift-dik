extends Node2D

# Добор в начале раунда по образцу Legends of Runeterra. Карта поднимается из колоды
# в центр поля, задерживается там и уходит в руку. Свою по пути переворачиваем лицом,
# карта соперника остаётся рубашкой вверх.
const Card=preload("res://ui/cards/card.gd")
const CENTER=Vector2(640,372)
# Масштабы: у колоды, в центре поля для своей карты и для карты соперника.
const DECK_ZOOM=.24
const SHOW_ZOOM=[.72,.66]
# Доли пути: подъём из колоды заканчивается в RISE, уход в руку начинается в LEAVE.
const RISE=[.34,.46]
const LEAVE=[.70,.66]
const FLIP=Vector2(.24,.46)
# Доля пути, на которой подешевевшая карта ждёт в центре, пока меняется её цена.
const PAUSE=.58

var foe=Card.new()
var shadows={}
# Углы тени скруглены, как у рубашки карты.
var shadow_style=StyleBoxFlat.new()

func _ready():
	z_index=100
	shadow_style.set_corner_radius_all(22)
	foe.setup(Card.Catalog.NEUTRAL)
	foe.face_down=true
	foe.z_index=1
	add_child(foe)
	clear()

func clear():
	shadows.clear()
	foe.hide()
	queue_redraw()

# Ставит карту в точку пути. t идёт от 0 (колода) до 1 (рука).
# burning — запись сгорающей карты из hand_burn.gd: у неё своя тень.
func place(card,side,t,start,dest,angle,zoom,burning=null):
	var rise=smoothstep(0.0,RISE[side],t)
	var leave=smoothstep(LEAVE[side],1.0,t)
	var lift=sin(PI*rise)
	var size=lerpf(DECK_ZOOM,SHOW_ZOOM[side],rise)+.16*lift
	card.position=start.lerp(CENTER,rise)+Vector2(0,70*lift if side else -70*lift)
	card.rotation=(-.62 if side else -.34)*lift
	if leave>0:
		size=lerpf(SHOW_ZOOM[side],zoom,leave)
		card.position=CENTER.lerp(dest,leave)
		card.rotation=angle*leave+(-.22 if side else .22)*sin(PI*leave)
	var turn=0.0 if side else PI*(1-smoothstep(FLIP.x,FLIP.y,t))
	card.scale=Vector2(maxf(.02,absf(cos(turn))),1)*size
	card.skew=.10*sin(turn)*signf(cos(turn))
	if !side: card.face_down=cos(turn)<0
	card.show()
	# Чем крупнее карта, тем она «выше» над столом и тем дальше её тень.
	var height=clampf((size-zoom)/(SHOW_ZOOM[side]-zoom),0,1)
	var shadow={"pos":card.position+Vector2(34,50)*height,"angle":card.rotation,"scale":card.scale,"skew":card.skew,"alpha":.34*height}
	if burning==null:
		# Тени ещё нет только в первом кадре полёта.
		if !shadows.has(side): get_parent().sounds.draw_card(side)
		shadows[side]=shadow
	else: burning.shadow=shadow
	queue_redraw()

func fade_shadow(burning,level):
	if burning.has("shadow"): burning.shadow.alpha=.34*level
	queue_redraw()

func drop_shadow(burning):
	burning.erase("shadow")
	queue_redraw()

# Карта долетела: тень исчезает, а временная карта соперника прячется.
func finish(card,side):
	if !shadows.erase(side): return
	card.skew=0.0
	if side:
		card.hide()
	else:
		card.face_down=false
	queue_redraw()

func _draw():
	var burning=(get_parent().hand_burn.active+get_parent().flights.fetches).filter(func(f): return f.has("shadow")).map(func(f): return f.shadow)
	for shadow in burning+shadows.values():
		draw_set_transform_matrix(Transform2D(shadow.angle,shadow.scale,shadow.skew,shadow.pos))
		shadow_style.bg_color=Color(0,0,0,shadow.alpha)
		draw_style_box(shadow_style,Rect2(-165,-238,330,476))
	draw_set_transform(Vector2.ZERO)
