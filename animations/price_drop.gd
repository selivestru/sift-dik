extends Node

# Снижение стоимости вытянутой карты. Она задерживается в центре поля на HOLD, на ней меняется
# только цифра: приподнимается, на пике становится новой зелёной и садится на место.
const HOLD=.75
const START=.12
const CHANGE=.42
# Доля CHANGE, на которой старая цена сменяется новой.
const SWAP=.4
const GROW=.5
# Новая цифра появилась на карте: в этот момент звучит щелчок счётчика.
signal changed
var active=[]

# Пока смена не показана, карта держит прежнюю цену. Без скидки возвращает false.
func prepare(card):
	var amount=0
	# Удорожание следующей карты к добору не относится, оно уже входит в прежнюю цену.
	for grant in card.grants: amount+=maxi(0,grant.get("discount",0))
	if !amount: return false
	card.price_look={"value":card.data.energy+amount,"color":Color.WHITE,"size":1.0}
	active.append({"card":card,"old":card.data.energy+amount,"time":-1.0,"ticked":false})
	return true

# Карта встала в центре.
func begin(card):
	for e in active:
		if is_same(e.card,card) and e.time<0: e.time=0.0

func clear():
	for e in active:
		if is_instance_valid(e.card): e.card.price_look={}
	active.clear()

func advance(delta):
	if !active: return
	for e in active:
		if e.time<0: continue
		e.time+=delta
		var t=clampf((e.time-START)/CHANGE,0,1)
		if t>=SWAP and !e.ticked:
			e.ticked=true
			changed.emit()
		if t>=1:
			e.card.price_look={}
			continue
		e.card.price_look={"value":e.old if t<SWAP else e.card.data.energy,
			"color":Color.WHITE.lerp(e.card.price_tint(),smoothstep(SWAP,.7,t)),"size":1+GROW*sin(PI*t)}
	active=active.filter(func(e): return e.time<START+CHANGE)
