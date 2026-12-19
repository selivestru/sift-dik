extends RefCounted

const Catalog = preload("res://cards/catalog.gd")
const Combat = preload("res://core/combat/combat.gd")
signal spawned(unit)
signal drawn(kind)
signal hand_full

const MAX_HAND=10
const MAX_UNITS=6
var decks=[[],[]]
var enemy_hand=[]
var units=[]
var stack=[]
var hp=[18,20]
var mana=[6,4]
var reserve=[2,1]
var turn=6
var defending=false
var demo=true
var ending=""
var hand=[]

func reset(example):
	hand=[]
	units=[]
	stack=[]
	enemy_hand=[]
	ending=""
	demo=example
	turn=6 if demo else 1
	defending=false
	hp=[18 if demo else 20,20]
	mana=[6,4] if demo else [1,1]
	reserve=[2,1] if demo else [0,0]
	for side in 2:
		decks[side]=[]
		for i in 40: decks[side].append([0,1,0,2,0,1][i%6])
		for i in (6 if demo else 4): deal(side)
		if demo:
			for i in 2:
				decks[side].erase(0)
				spawn(side,i==0)

func spawn(side,marked=false):
	var u={"side":side,"lane":-1,"power":Catalog.DATA[0].attack,
		"life":Catalog.DATA[0].health,"mark":marked}
	units.append(u)
	spawned.emit(u)
	return u

func deal(side):
	if decks[side].is_empty(): return
	var kind=decks[side].pop_front()
	if side:
		if enemy_hand.size()<MAX_HAND: enemy_hand.append(kind)
		return
	if hand.size()>=MAX_HAND:
		hand_full.emit()
		return
	hand.append(kind)
	drawn.emit(kind)

func group(side,combat=false):
	return units.filter(func(u): return u.side==side and (u.lane>=0)==combat)

func attacker():
	return 1 if defending else 0

func capacity_error():
	if group(0,true).size()>=MAX_UNITS: return "Зона боя заполнена • 6 из 6"
	if group(0).size()>=MAX_UNITS: return "Скамейка заполнена • 6 из 6"
	if group(0).size()+group(0,true).size()>=MAX_UNITS: return "На скамейке и в бою уже 6 бойцов"
	return ""

func can_enter(u):
	if ending!="" or u.side or u.lane>=0: return false
	var limit=group(1,true).size() if defending else MAX_UNITS
	return group(0,true).size()<limit

func affordable(data):
	return mana[0]+(reserve[0] if data.has("speed") else 0)>=data.energy

func can_play(data):
	if ending!="" or !affordable(data): return false
	var allies=group(0).size()+group(0,true).size()
	return allies>0 if data.has("speed") else allies<MAX_UNITS

func play(index,target=null):
	if index<0 or index>=hand.size(): return false
	var kind=hand[index]
	var data=Catalog.lookup(kind)
	if !can_play(data): return false
	var cost=data.energy
	if data.has("speed"):
		if !units.any(func(u): return is_same(u,target) and u.side==0): return false
		var used=mini(cost,reserve[0])
		reserve[0]-=used
		cost-=used
		if data.speed=="Быстрое": stack.append(target)
		else: target.power+=3
	else:
		spawn(0)
	mana[0]-=cost
	hand.remove_at(index)
	return true

func resolve_stack():
	while stack: stack.pop_back().power+=3

func return_to_bench(u):
	# Remove by identity, since two copies can have identical stats.
	for i in units.size():
		if is_same(units[i],u):
			units.append(units.pop_at(i))
			break
	var previous=u.lane
	u.lane=-1
	for ally in group(0,true):
		if ally.lane>previous: ally.lane-=1

func enter_combat(u):
	if can_enter(u):
		u.lane=group(0,true).size()

func prepare_combat():
	return Combat.prepare(self)

func hit(striker,victim):
	Combat.hit(hp,striker,victim)

func finish_combat():
	units=units.filter(func(u): return u.life>0)
	for u in units: u.lane=-1
	if hp.min()==0:
		ending="Победа" if hp[1]==0 else "Поражение"

func next_round():
	for u in units:
		u.lane=-1
		u.power=Catalog.DATA[0].attack
	turn+=1
	for i in 2:
		reserve[i]=mini(3,reserve[i]+mana[i])
		mana[i]=mini(10,turn)
		deal(i)
	if enemy_hand.has(0) and mana[1]>=Catalog.DATA[0].energy and group(1).size()<MAX_UNITS:
		enemy_hand.erase(0)
		mana[1]-=Catalog.DATA[0].energy
		spawn(1)
	defending=!defending and !group(1).is_empty()
	if defending:
		var enemies=group(1)
		for i in enemies.size(): enemies[i].lane=i
