extends RefCounted

# Модель уже перешла в новый раунд. На экране раскрываем изменения по очереди.
# Сначала карту берёт соперник, затем игрок. Второй добор начинается, пока первый ещё в пути.
# Индекс массива — сторона: 0 — игрок, 1 — соперник.
const DRAW_START=[1.85,1.20]
const DRAW_TIME=[1.35,.90]
const LAND=3.20
const END=3.36
var elapsed=0.0
var mana
var reserve
var previous_owner
var hands
var decks
const Shatter=preload("res://animations/countdown_break.gd")
const COUNTDOWN_END=LAND+.48
# Щелчок начинается раньше смены числа: главный удар в записи на 0,13 с.
const TICK=LAND+.09
const BREAK_END=LAND+Shatter.DURATION
var has_countdown=false
var expiring=[]
# Эфемерные погибают в конце прошлого раунда, поэтому раскалываются сразу, до добора. Показывает ephemeral_break.gd.
var fading=[]
var stunned=[]
# Бойцы с отсчётами в прежнем виде, чтобы раскрыть изменения по очереди.
var watched=[]
# Все бойцы до смены раунда: просмотр не должен раскрывать будущие изменения.
var states=[]
var hits=[]
var landed=false
var ticked=false
# Карта игрока подешевела: весь переход замирает на это время, пока она стоит в центре.
const PAUSE_AT=DRAW_START[0]+DRAW_TIME[0]*preload("res://animations/card_draw.gd").PAUSE
var pause=0.0

func _init(game,first=false):
	if !first:
		for unit in game.units:
			var state=unit.duplicate(true)
			state.effects=state.effects.filter(func(e): return !e.temporary)
			states.append({"unit":unit,"before":state})
			if unit.stunned: stunned.append(unit)
			if unit.life>0 and game.Abilities.has_skill(unit,"Эфемерность"): fading.append(unit.duplicate(true))
			elif unit.has("countdown") or !unit.delayed.is_empty():
				has_countdown=true
				var old=unit.duplicate(true)
				watched.append({"unit":unit,"before":old})
				if unit.get("countdown",0)==1: expiring.append(old)
	previous_owner=game.round_owner
	mana=[0,0] if first else game.mana.duplicate()
	reserve=[0,0] if first else game.reserve.duplicate()
	hands=[4,4] if first else [game.hand.size(),game.enemy_hand.size()]
	decks=[36,36] if first else [game.decks[0].size(),game.decks[1].size()]

# Вызывается после смены раунда в модели: кто погиб и сколько урона прошло.
func settle(game,struck):
	hits=struck
	# Мимолётные карты исчезли до добора, поэтому раздача начинается уже без них.
	for side in 2: hands[side]-=game.expired[side]
	for item in watched:
		if game.units.any(func(u): return is_same(u,item.unit)): continue
		if !expiring.any(func(u): return is_same(u,item.before)): expiring.append(item.before)

# Щёлкает, только если на экране осталось число больше нуля. На нуле звучат гибель или урон.
func ticking():
	return watched.any(func(item):
		var turns=item.before.delayed.map(func(e): return e.turns)
		if item.before.has("countdown"): turns.append(item.before.countdown)
		return turns.min()>1)

func before(unit):
	for item in watched:
		if is_same(item.unit,unit): return item.before
	return null

func state(unit):
	for item in states:
		if is_same(item.unit,unit): return item.before
	return unit

func lost(unit):
	var total=0
	for hit in hits:
		if is_same(hit.unit,unit): total+=hit.amount
	return total

func advance(delta):
	if pause>0 and elapsed+delta>=PAUSE_AT:
		elapsed=PAUSE_AT
		pause-=delta
		return false
	elapsed+=delta
	if expiring: return elapsed>=BREAK_END+.30
	return elapsed>=END+(.65 if has_countdown else 0.0)

func energy(side,current):
	return roundi(lerpf(mana[side],current,smoothstep(.77,1.15,elapsed)))

func saved(side,current):
	return roundi(lerpf(reserve[side],current,smoothstep(.46,.76,elapsed)))

# Доля пути карты стороны из колоды в руку, равномерно по времени.
func draw_progress(side):
	return clampf((elapsed-DRAW_START[side])/DRAW_TIME[side],0.0,1.0)

func draw_started(side):
	return elapsed>=DRAW_START[side]

# Общая дуга из колоды в руку для добора способностями.
static func draw_path(side,destination,t):
	var start=Vector2(1092,127) if side else Vector2(188,673)
	return start.lerp(destination,t)+Vector2(0,1 if side else -1)*sin(PI*t)*92
