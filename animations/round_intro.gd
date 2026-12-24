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
const BREAK_END=LAND+Shatter.DURATION
var has_countdown=false
var expiring=[]
var stunned=[]

func _init(game,first=false):
	if !first:
		for unit in game.units:
			if unit.stunned: stunned.append(unit)
			if unit.has("countdown"):
				has_countdown=true
				if unit.countdown==1: expiring.append(unit.duplicate())
	previous_owner=game.round_owner
	mana=[0,0] if first else game.mana.duplicate()
	reserve=[0,0] if first else game.reserve.duplicate()
	hands=[4,4] if first else [game.hand.size(),game.enemy_hand.size()]
	decks=[36,36] if first else [game.decks[0].size(),game.decks[1].size()]

func advance(delta):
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
