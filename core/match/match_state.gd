extends RefCounted

const Catalog = preload("res://cards/catalog.gd")
const Abilities=preload("res://core/match/abilities.gd")
const Combat = preload("res://core/combat/combat.gd")
signal spawned(unit)
# Бойца призвали сразу в атаку. Сигнал приходит после spawned.
signal reinforced(source,unit)
# Сработала Ярость. Сигнал приходит сразу после unit_boosted.
signal enraged(unit)
# Заклинание поменяло местами двух союзников.
signal places_swapped(first,second)
# Боевой ряд полон: этот боец на поле не вышел, его только показывают.
signal crowded_out(source,unit)
signal toughness_gained(unit)
signal damage_dealt(target,amount)
signal stun_applied(source,target,previous_lane)
signal toughness_blocked(unit)
signal barrier_broken(unit)
# Сразу после сигнала придёт урон Репутации от Тарана.
signal rammed(source,charges)
signal perished(unit)
signal unit_boosted(source,target,bonus,barrier,had_barrier)
# Боец потерял часть атаки или здоровья не от урона: спали усиления.
signal unit_weakened(unit,loss)
signal unit_restored(source,target,amount)
# Союзник source откликается на выход бойца: его эффекты ждут посадки.
signal responded(source)
signal reputation_restored(source,amount,previous_display)
# Боец откликается на восстановление Репутации, о котором только что сообщил reputation_restored.
signal healing_answered(unit)
signal attuned(source,previous)
signal vulnerability_applied(source,target,already_present)
signal drawn(kind)
# Карту вытянула способность бойца, а не обычный добор.
signal card_fetched(source)
# Карта не поместилась в руку. source пуст при обычном доборе. from_field — карта создана или возвращена бойцом source.
signal card_burned(side,kind,grants,source,from_field)
# Карта пришла в руку не из колоды: её создал боец или вернули с поля вместо самого бойца.
signal card_created(source)
# Сторона постоянно усилила своих бойцов на поле, в руке и в колоде.
signal strengthened(side)
# Постоянные прибавки получили карты в колоде: там есть подходящие бойцы.
signal deck_strengthened(source,grant)
# Способность возвращает бойца в руку. Приходит до card_created или card_burned.
signal returning(unit)
signal card_removed(index)
# Мимолётная карта игрока не сыграна и исчезает из руки в конце раунда.
signal card_expired(index)
# Следующая карта стороны side подорожала из-за бойца source.
signal surcharged(side,source)
signal card_swapped(index,kind)
signal delayed_applied(source,target,effect)
signal delayed_struck(unit,amount)
# Боец сменил сторону: его переманили или он вернулся к хозяину.
signal defected(unit)
# На новой стороне нет места: боец уходит с поля без гибели.
signal turned_away(unit)

const MAX_HAND=10
const OPENING_HAND=4
const MAX_UNITS=6
var decks=[[],[]]
# Выбор фракций не зависит от оставшихся после добора карт.
var deck_factions=[["diks","hots"],["diks","purple_rose"]]
var enemy_hand=[]
# Постоянные прибавки и снижение стоимости карт вне поля. В руке у каждой карты свой список по её индексу.
# В колоду карты по ходу матча не попадают, поэтому прибавки общие для всех её подходящих карт.
var hand_grants=[[],[]]
var deck_grants=[[],[]]
# Удорожание следующей карты каждой стороны. Действует на всю руку и снимается с первой разыгранной картой.
var surcharges=[[],[]]
# Сколько мимолётных карт исчезло у каждой стороны при последней смене раунда.
var expired=[0,0]
var units=[]
var stack=[]
# Десятое место отведено для мгновенно срабатывающего взрывного.
const MAX_STACK=9
var pending=[]
var initiator=-1
var hp=[20,20]
# Избыточный урон нужен только счётчику и прогнозу. Лечение начинается с нуля.
var excess_damage=[0,0]
var mana=[1,1]
var reserve=[0,0]
var turn=1
enum Phase { ACTION, BLOCK, RESPONSE, RESOLVING, LOCKED, STRIKES, MULLIGAN }
var phase=Phase.ACTION
var round_owner=0
var priority=0
var attack_available=true
var passed=false
var burst_response=false
var mulligan_done=[true,true]
var history=[]
var defending: bool:
	get: return in_combat() and round_owner==1
const Decks=preload("res://cards/decks.gd")
var combat_width=0
var preview_only=false
var ending=""
var hand=[]

func record(event,side=-1):
	history.append({"round":turn,"event":event,"side":side})

# Сразу первый раунд, обе стороны оставляют стартовые карты.
func reset(shuffle_cards=true,first_side=-1,player_deck=null):
	prepare(shuffle_cards,first_side,player_deck)
	for side in 2: mulligan(side,[])
	begin()

# Раздаём по четыре карты и ждём замену от обеих сторон.
func prepare(shuffle_cards=true,first_side=-1,player_deck=null):
	clear_match(randi_range(0,1) if first_side<0 else first_side)
	for side in 2:
		var starter=Decks.starter(side)
		var source=player_deck if side==0 and player_deck!=null else starter
		decks[side]=source.cards.duplicate()
		deck_factions[side]=source.factions.duplicate()
		assert(decks[side].size()==Decks.SIZE and Decks.within_copies(decks[side]) and Catalog.deck_matches_factions(decks[side],deck_factions[side]))
		if shuffle_cards: decks[side].shuffle()
		for i in OPENING_HAND: deal(side)
	phase=Phase.MULLIGAN
	mulligan_done=[false,false]

# Замена разрешена один раз. Новые карты берём до возврата старых,
# поэтому отложенная копия не может сразу прийти обратно.
func mulligan(side,indices):
	if phase!=Phase.MULLIGAN or mulligan_done[side]: return false
	var cards=enemy_hand if side else hand
	for i in indices.size():
		if indices[i]<0 or indices[i]>=cards.size() or indices.find(indices[i])!=i: return false
	mulligan_done[side]=true
	var returned=[]
	for index in indices:
		returned.append(cards[index])
		cards[index]=decks[side].pop_front()
		if side==0: card_swapped.emit(index,cards[index])
	for kind in returned:
		decks[side].insert(randi_range(0,decks[side].size()),kind)
	record("mulligan",side)
	history.back().count=indices.size()
	return true

func begin():
	if phase!=Phase.MULLIGAN or false in mulligan_done: return false
	phase=Phase.ACTION
	draw_round()
	return true

func clear_match(owner):
	history=[]
	combat_width=0
	hand=[]
	hand_grants=[[],[]]
	deck_grants=[[],[]]
	surcharges=[[],[]]
	expired=[0,0]
	units=[]
	stack=[]
	pending=[]
	initiator=-1
	enemy_hand=[]
	ending=""
	turn=1
	phase=Phase.ACTION
	round_owner=owner
	priority=round_owner
	attack_available=true
	passed=false
	burst_response=false
	mulligan_done=[true,true]
	record("round",round_owner)
	hp=[20,20]
	excess_damage.fill(0)
	mana=[1,1]
	reserve=[0,0]

func make_unit(side,card_id,lane=-1):
	var data=card_data(card_id)
	var u={"side":side,"card_id":card_id,"lane":lane,"power":data.attack,
		"granted":[],"round_granted":[],"granted_power":0,"granted_health":0,"round_health":0,
		"blocked":false,"stunned":false,"silenced":false,"barrier":false,"forced":false,"life":data.health,"delayed":[],"effects":[]}
	if data.has("countdown"): u.countdown=data.countdown
	# Собственный Щит есть только с момента выхода и до конца раунда, дальше он не возвращается.
	u.barrier=Abilities.has_skill(u,"Щит")
	return u

func spawn(side,card_id=Catalog.LILY,slot=-1,chosen=[],lane=-1,grants=[]):
	if card_data(card_id).has("speed"): return null
	var u=make_unit(side,card_id,lane)
	Abilities.carry(u,grants)
	if slot<0: units.append(u)
	else: units[slot]=u
	spawned.emit(u)
	Abilities.trigger(self,"summon",u,null,null,chosen)
	for ally in units:
		if ally.side==side and ally.life>0 and !is_same(ally,u): Abilities.trigger(self,"ally_summon",ally,null,u)
	return u

# Призванные встают справа от всех атакующих. Скамейка не мешает: важны только шесть мест в бою.
func summon_attackers(source,cards):
	for id in cards:
		var row=group(source.side,true).size()
		if row>=MAX_UNITS:
			crowded_out.emit(source,make_unit(source.side,id))
			continue
		combat_width=row+1
		var unit=spawn(source.side,id,-1,[],row)
		unit.reinforcement=true
		reinforced.emit(source,unit)

# Меняются места в бою и на скамейке. Враг напротив остаётся на своей позиции.
# Принудительный и пробитый блок относятся к позиции, поэтому переходят к новому бойцу.
func swap_places(first,second):
	# Оглушённый не может войти в бой.
	if (first.lane<0 and first.stunned and second.lane>=0) or (second.lane<0 and second.stunned and first.lane>=0): return
	for key in ["lane","forced","blocked"]:
		var value=first[key]
		first[key]=second[key]
		second[key]=value
	var i=units.find_custom(func(u): return is_same(u,first))
	var j=units.find_custom(func(u): return is_same(u,second))
	units[i]=second
	units[j]=first
	places_swapped.emit(first,second)

# Переманенный боец до конца раунда служит стороне side. Ранения и эффекты остаются при нём.
# Призывом это не считается. При полной скамейке боец исчезает, но сделка всё равно состоялась.
func steal(source,unit,side):
	var room=units.filter(func(u): return u.side==side).size()<MAX_UNITS
	units=units.filter(func(u): return !is_same(u,unit))
	unit.effects=unit.effects.filter(func(e): return !e.get("stolen",false))
	if room:
		var home=unit.get("home",unit.side)
		unit.side=side
		unit.lane=-1
		unit.forced=false
		# Хозяин вернул своего бойца: в конце раунда тот никуда не уйдёт.
		if home==side: unit.erase("home")
		else:
			unit.home=home
			Abilities.record(unit,source,{"stolen":true,"temporary":true})
		units.append(unit)
		defected.emit(unit)
	else: turned_away.emit(unit)
	for ally in units:
		if ally.side==side and ally.life>0 and !is_same(ally,unit): Abilities.trigger(self,"steal",ally,null,unit)

# Сначала уходят все переманенные, поэтому встречный обмен на полных скамейках никого не вытесняет.
func return_stolen():
	var guests=units.filter(func(u): return u.has("home"))
	units=units.filter(func(u): return !u.has("home"))
	for unit in guests:
		if units.filter(func(u): return u.side==unit.home).size()>=MAX_UNITS:
			turned_away.emit(unit)
			continue
		unit.side=unit.home
		unit.erase("home")
		units.append(unit)
		defected.emit(unit)

func finish(result):
	ending=result
	record(result)

func draw_round():
	var empty_player=decks[0].is_empty()
	var empty_enemy=decks[1].is_empty()
	for side in 2:
		if !decks[side].is_empty(): deal(side)
	if empty_player and empty_enemy:
		finish("Ничья")
	elif empty_player or empty_enemy:
		finish("Победа" if empty_enemy else "Поражение")

func deal(side):
	if ending: return
	if decks[side].is_empty():
		finish("Победа" if side else "Поражение")
		return
	var kind=decks[side].pop_front()
	draw_to_hand(side,kind,null)

func draw_to_hand(side,kind,source):
	var grants=matching_grants(side,kind)+Abilities.discounts(self,side,kind)
	if add_to_hand(side,kind,"draw",grants,source) and source!=null: card_fetched.emit(source)

func draw_card(side,kind,source=null):
	var i=decks[side].find(kind)
	if i<0: return
	decks[side].remove_at(i)
	draw_to_hand(side,kind,source)

# Созданная карта не берётся из колоды. При полной руке она сгорает.
func create_card(side,kind,source=null,fleeting=false):
	var grants=[{"kind":source.card_id,"fleeting":true,"power":0,"health":0}] if fleeting else []
	if add_to_hand(side,kind,"create",grants,source) and source!=null: card_created.emit(source)

func heal_reputation(side,amount,source=null):
	var previous=hp[side]
	var previous_display=displayed_hp(side)
	hp[side]=mini(20,hp[side]+amount)
	if hp[side]>0: excess_damage[side]=0
	# Эффект показывается и при полной Репутации, когда прибавлять нечего.
	if source!=null:
		reputation_restored.emit(source,hp[side]-previous,previous_display)
	# Отклик не зависит от прибавки: при полной Репутации он тоже срабатывает.
	for unit in units:
		if unit.side==side and unit.life>0: Abilities.trigger(self,"reputation_heal",unit)

func suits(grant,kind):
	var data=card_data(kind)
	return !data.has("speed") and grant.faction in data.factions

func matching_grants(side,kind):
	return deck_grants[side].filter(func(grant): return suits(grant,kind))

func grants_at(index,side=0):
	var list=hand_grants[side]
	return list[index] if index<list.size() and list[index]!=null else []

# Атака и здоровье бойца в руке с учётом прибавок. null, если карта не изменена.
# У карты с выбором формы kind — ID показанной формы.
func hand_stats(index,side=0,kind=-1):
	var grants=grants_at(index,side)
	if !grants.any(func(grant): return grant.power or grant.health): return null
	var data=card_data((enemy_hand if side else hand)[index] if kind<0 else kind)
	var stats=Vector2i(data.attack,data.health)
	for grant in grants: stats+=Vector2i(grant.power,grant.health)
	return stats

# Данные карты в руке: Энергия с учётом снижения стоимости.
func hand_data(index,side=0):
	return Catalog.priced(card_data((enemy_hand if side else hand)[index]),shown_grants(index,side))

# Всё, что действует на карту в руке, вместе с удорожанием следующей карты.
func shown_grants(index,side=0):
	return grants_at(index,side)+surcharge_for((enemy_hand if side else hand)[index],index,side)

# Подготовленная карта занимает удорожание. Взрывное сработает раньше неё, поэтому тоже показывает его.
func surcharge_for(kind,index,side):
	if surcharges[side].is_empty(): return []
	var first=null if pending.is_empty() or pending[0].side!=side else pending[0]
	if first==null or first.index==index or card_data(kind).get("speed")=="Взрывное": return surcharges[side]
	return []

func surcharge_sum(side):
	var total=0
	for grant in surcharges[side]: total-=grant.discount
	return total

# Отрицательная скидка удорожает карту. Несколько ударов складываются.
func add_surcharge(side,amount,source):
	surcharges[side].append({"kind":source.card_id,"discount":-amount,"surcharge":true,"power":0,"health":0})
	surcharged.emit(side,source)

# Удорожание лежит на первой подготовленной карте. Вызывается, когда вся подготовка уже возвращена.
func _surcharge_pending():
	for i in pending.size():
		var entry=pending[i]
		var extra=surcharges[entry.side] if i==0 else []
		entry.energy=entry.price+(surcharge_sum(entry.side) if i==0 else 0)
		entry.grants=entry.grants.filter(func(grant): return !grant.has("surcharge"))+extra

# Усиливает бойцов фракции на поле, в руке и в колоде. Созданные позже карты прибавку не получают.
func grant_everywhere(entry,rule):
	var side=entry.side
	var grant={"kind":entry.kind}.merged(rule)
	for u in units:
		if u.side==side and u.life>0 and suits(grant,u.card_id): Abilities.boost(self,entry,u,rule.power,rule.health,true)
	var cards=enemy_hand if side else hand
	var list=[]
	for i in cards.size(): list.append(grants_at(i,side)+([grant] if suits(grant,cards[i]) else []))
	hand_grants[side]=list
	deck_grants[side].append(grant)
	strengthened.emit(side)
	if decks[side].any(func(kind): return suits(grant,kind)): deck_strengthened.emit(entry,grant)

func add_to_hand(side,kind,event,grants=[],source=null):
	kind=Catalog.base_id(kind)
	var cards=enemy_hand if side else hand
	if cards.size()>=MAX_HAND:
		record("overflow",side)
		card_burned.emit(side,kind,grants,source,event!="draw" and source!=null)
		return false
	hand_grants[side].resize(cards.size())
	hand_grants[side].append(grants)
	cards.append(kind)
	record(event,side)
	if !side: drawn.emit(kind)
	return true

# Карта возвращается хозяину без ранений и эффектов. Способность source достаёт бойца и из боя,
# surcharge удорожает карту до её розыгрыша.
func recall(unit,source=null,surcharge=0):
	for i in units.size():
		if !is_same(units[i],unit): continue
		if unit.lane>=0 and source==null: return false
		units.remove_at(i)
		# Отметка нужна прогнозу: он показывает бойца на прежнем месте.
		unit.recalled=true
		var grants=[{"kind":source.card_id,"discount":-surcharge,"power":0,"health":0}] if surcharge else []
		if source!=null: returning.emit(unit)
		if add_to_hand(unit.get("home",unit.side),unit.card_id,"recall",grants,unit) and source!=null: card_created.emit(unit)
		return true
	return false

func group(side,combat=false):
	return units.filter(func(u): return u.side==side and (u.lane>=0)==combat)

func attacker():
	return round_owner

func can_act(side):
	return !ending and phase==Phase.ACTION and priority==side

func in_combat():
	return phase in [Phase.BLOCK,Phase.LOCKED,Phase.STRIKES] or (phase in [Phase.RESPONSE,Phase.RESOLVING] and initiator<0)

func can_attack(side):
	return can_act(side) and attack_available and round_owner==side and (pending.is_empty() or pending[0].speed!="Медленное")

func can_pass(side):
	return can_act(side) and !pending and !group(side,true)

func needs_replacement(side):
	return group(side).size()==MAX_UNITS

func pass_turn(side):
	if !can_pass(side): return false
	record("pass",side)
	if passed:
		_next_round()
	else:
		passed=true
		priority=1-side
	return true

func can_arrange(u):
	if u.stunned or u.forced or ending or u.side!=priority or u.life<=0: return false
	if !units.any(func(unit): return is_same(unit,u)): return false
	return can_attack(u.side) or (phase==Phase.BLOCK and u.side!=round_owner)

func can_block(u,lane):
	var attacker_unit=unit_at_lane(round_owner,lane)
	if u.stunned or attacker_unit==null or attacker_unit.life<=0: return false
	if Abilities.has_skill(attacker_unit,"Вспыльчивость") and u.life<Abilities.BRASH_HEALTH: return false
	if Abilities.has_skill(attacker_unit,"Устрашение") and u.power<Abilities.FEARSOME_POWER: return false
	return !Abilities.has_skill(attacker_unit,"Изворотливость") or Abilities.has_skill(u,"Изворотливость")

func valid_block_slot(u,lane):
	if !can_block(u,lane): return false
	var other=unit_at_lane(u.side,lane)
	if other==null or is_same(other,u): return true
	return u.lane>=0 and !other.forced and can_block(other,u.lane)

func can_enter(u):
	if u.lane>=0 or !can_arrange(u): return false
	if phase==Phase.BLOCK:
		return group(round_owner,true).any(func(a): return valid_block_slot(u,a.lane))
	return group(u.side,true).size()<MAX_UNITS

# Боец стоит в защите: назначен сам или вызван принудительно.
func blocking(u):
	return u.lane>=0 and u.side!=round_owner

func unit_at_lane(side,lane):
	for unit in units:
		if unit.side==side and unit.lane==lane: return unit
	return null

func bench_index(u):
	var index=0
	for unit in units:
		if is_same(unit,u): return index
		if unit.side==u.side and unit.lane<0: index+=1
	return -1

func affordable(data,side=0):
	return mana[side]+(reserve[side] if data.has("speed") else 0)>=data.energy-relief(data,side)

# Взрывное забирает удорожание у подготовленной карты, и та дешевеет на столько же.
func relief(data,side=0):
	return surcharge_sum(side) if data.get("speed")=="Взрывное" and !pending.is_empty() and pending[0].side==side else 0

func card_data(kind):
	return Catalog.lookup(kind)

# Кого можно выбрать, кроме одной из сторон: любого бойца или Репутацию либо только любого бойца.
const ANY_TARGET=-1
const ANY_FIGHTER=-2

# index — номер цели: в поединке первым выбирают союзника, вторым врага.
func target_side(data,side,index=0):
	if data.has("duel"): return side if index==0 else 1-side
	if data.get("target_side")=="any": return ANY_TARGET
	if data.get("target_side")=="fighter": return ANY_FIGHTER
	return 1-side if data.get("target_side","ally")=="enemy" else side

func enough_targets(data,side):
	if data.targets==0: return true
	if data.has("duel"): return range(2).all(func(i): return units.any(func(u): return suits_spell(u,data,target_side(data,side,i))))
	var team=target_side(data,side)
	if team==ANY_TARGET: return true
	var missing=data.targets
	for u in units:
		if !suits_spell(u,data,team): continue
		missing-=1
		if missing==0: return true
	return false

func can_play(data,side=0):
	if ending or priority!=side or phase not in [Phase.ACTION,Phase.BLOCK,Phase.RESPONSE] or !affordable(data,side): return false
	if data.has("speed"):
		if data.speed!="Взрывное" and pending.size()+stack.size()>=MAX_STACK: return false
		if data.speed!="Медленное": return enough_targets(data,side)
	elif data.has("base"): return false
	# Бойцы и медленные заклинания доступны до расстановки атаки.
	if phase!=Phase.ACTION or pending: return false
	var allies:=0
	for unit in units:
		if unit.side!=side: continue
		if unit.lane>=0: return false
		allies+=1
	return enough_targets(data,side) if data.has("speed") else allies<=MAX_UNITS

func reserved(index,side=0):
	return pending.any(func(entry): return entry.side==side and entry.index==index)

func remove_card(index,side):
	var cards=enemy_hand if side else hand
	cards.remove_at(index)
	if index<hand_grants[side].size(): hand_grants[side].remove_at(index)
	for entry in pending:
		if entry.side==side and entry.index>index: entry.index-=1
	if side==0: card_removed.emit(index)

func valid_target(unit,side):
	# Целое число обозначает сторону счётчика Репутации, словарь — бойца.
	if unit is int: return side==ANY_TARGET and unit in [0,1]
	return units.any(func(u): return is_same(u,unit) and (side in [ANY_TARGET,ANY_FIGHTER] or u.side==side) and u.life>0)

# Цель заклинания с учётом его условий: «Стэнли!» действует только на блокирующего.
func suits_spell(unit,data,side):
	return valid_target(unit,side) and (!data.get("blocker",false) or blocking(unit))

func valid_targets(targets,data,caster):
	if targets.size()!=data.targets: return false
	for i in data.targets:
		if !suits_spell(targets[i],data,target_side(data,caster,i)): return false
		for j in i:
			if is_same(targets[i],targets[j]): return false
	return true

# Кого можно выбрать для способности разыгрываемого бойца. replaced уйдёт с поля раньше.
func chosen_options(rule,side,replaced=null):
	var team=side if rule.ally else 1-side
	return units.filter(func(u): return u.side==team and u.life>0 and !is_same(u,replaced))

# Выбранные бойцы: не больше числа на карте, без повторов, только живые.
func valid_chosen(chosen,data,side,replaced=null):
	var rule=Abilities.chosen_rule(data)
	if rule==null: return chosen.is_empty()
	var options=chosen_options(rule,side,replaced)
	if chosen.size()>rule.count or (rule.ally and chosen.size()<mini(rule.count,options.size())): return false
	for i in chosen.size():
		if chosen[i] is int or !options.any(func(u): return is_same(u,chosen[i])): return false
		for j in i:
			if is_same(chosen[i],chosen[j]): return false
	return true

func play(index,target=null,side=0,choice=-1,chosen=[]):
	var cards=enemy_hand if side else hand
	if index<0 or index>=cards.size() or reserved(index,side): return false
	var kind=cards[index]
	var data=hand_data(index,side)
	if !can_play(data,side): return false
	var options=Abilities.choices(data)
	if (options and choice not in options) or (!options and choice!=-1): return false
	if !valid_chosen(chosen,card_data(choice) if options else data,side,target if needs_replacement(side) else null): return false
	var cost=data.energy
	if data.has("speed"):
		var targets=target if target is Array else ([] if target==null else [target])
		if !valid_targets(targets,data,side): return false
		var entry={"kind":kind,"index":index,"side":side,"speed":data.speed,
			"targets":targets.duplicate(),"energy":cost,"grants":shown_grants(index,side)}
		entry.price=cost-(surcharge_sum(side) if surcharge_for(kind,index,side) else 0)
		if options: entry.choice=choice
		if data.speed!="Взрывное":
			_pay_spell(entry)
			pending.append(entry)
			return true
		surcharges[side]=[]
		_reprice_pending(entry)
		remove_card(index,side)
		passed=false
		burst_response=phase in [Phase.BLOCK,Phase.RESPONSE]
		record("burst",side)
		apply_spell(entry)
		check_result()
		return true
	else:
		var slot=-1
		if needs_replacement(side):
			# У одинаковых копий могут совпадать все характеристики.
			for i in units.size():
				if units[i].side==side and units[i].lane<0 and is_same(units[i],target):
					slot=i
					break
			if slot<0: return false
		elif target!=null:
			return false
		# Разыгранный боец освобождает место в руке до своих способностей.
		var grants=grants_at(index,side)
		mana[side]-=cost
		surcharges[side]=[]
		remove_card(index,side)
		var unit=spawn(side,choice if options else kind,slot,chosen,-1,grants)
		Abilities.trigger(self,"play",unit,data,null,chosen)
		for ally in units:
			if ally.side==side and ally.life>0 and !is_same(ally,unit): Abilities.trigger(self,"ally_play",ally,null,unit)
		passed=false
		priority=1-side
		record("replace" if slot>=0 else "summon",side)
		return true

func _pay_spell(entry):
	entry.saved=mini(entry.energy,reserve[entry.side])
	reserve[entry.side]-=entry.saved
	mana[entry.side]-=entry.energy-entry.saved

func _refund_spell(entry):
	reserve[entry.side]+=entry.saved
	mana[entry.side]+=entry.energy-entry.saved

# Взрывное оплачивается до неподтверждённых карт. Освободившийся при отмене
# резерв также идёт в оплату оставшихся заклинаний раньше основной Энергии.
func _reprice_pending(burst=null):
	for entry in pending: _refund_spell(entry)
	_surcharge_pending()
	if burst!=null: _pay_spell(burst)
	for entry in pending: _pay_spell(entry)

func cancel_spell(i):
	if ending or i<0 or i>=pending.size(): return false
	_refund_spell(pending.pop_at(i))
	_reprice_pending()
	return true

# choice меняет и выбранный вариант карты, например сторону монеты. -1 оставляет прежний.
func retarget(i,targets,choice=-1):
	if ending or i<0 or i>=pending.size(): return false
	var entry=pending[i]
	var data=card_data(entry.kind)
	if !valid_targets(targets,data,entry.side) or (choice!=-1 and choice not in Abilities.choices(data)): return false
	if choice!=-1: entry.choice=choice
	entry.targets=targets.duplicate()
	return true

func move_spell(i,j):
	if ending or mini(i,j)<0 or maxi(i,j)>=pending.size(): return false
	if pending[i].speed!="Быстрое" or pending[j].speed!="Быстрое": return false
	pending.insert(j,pending.pop_at(i))
	_reprice_pending()
	return true

func _commit_spells():
	burst_response=false
	if !pending: return
	var indices=[]
	for entry in pending: indices.append(entry.index)
	surcharges[priority]=[]
	stack.append_array(pending)
	pending.clear()
	indices.sort()
	indices.reverse()
	for index in indices: remove_card(index,priority)
	passed=false
	record("spells",priority)

func confirm_spells(side):
	if ending or priority!=side or !pending: return false
	if phase==Phase.ACTION:
		if group(side,true): return false
		initiator=side
	elif phase!=Phase.RESPONSE: return false
	_commit_spells()
	phase=Phase.RESPONSE
	priority=1-side
	return true

func skip_response(side):
	if ending or phase!=Phase.RESPONSE or priority!=side or pending: return false
	if burst_response:
		burst_response=false
		priority=1-side
		return true
	record("skip",side)
	phase=Phase.RESOLVING if stack else Phase.LOCKED
	return true

func displayed_hp(side):
	return hp[side]-excess_damage[side]

func damage_reputation(side,amount):
	var remaining=hp[side]-amount
	excess_damage[side]+=maxi(0,-remaining)
	hp[side]=maxi(0,remaining)
	if amount>0: damage_dealt.emit(side,amount)

# На кого заклинание подействует прямо сейчас: выбранные цели, все живые бойцы, все союзники (all) или союзники фракции.
func affected(entry):
	var data=card_data(entry.kind)
	if data.get("everyone",false): return units.filter(func(u): return u.life>0)
	if data.has("allies"):
		return units.filter(func(u): return u.side==entry.side and u.life>0 and (data.allies=="all" or data.allies in card_data(u.card_id).factions))
	var live=[]
	for i in entry.targets.size():
		if suits_spell(entry.targets[i],data,target_side(data,entry.side,i)): live.append(entry.targets[i])
	return live

# Цели исчезли, заклинание сработает впустую.
func fizzles(entry):
	var data=card_data(entry.kind)
	var live=affected(entry)
	return (data.targets>0 and !live) or (data.get("require_all",false) and live.size()!=data.targets)

# Монета подбрасывается один раз. Поле делает это до анимации, чтобы показать ту же сторону.
func flip_coin(entry):
	if !entry.has("landed"): entry.landed=Abilities.choices(card_data(entry.kind)).pick_random()
	return entry.landed==entry.choice

# Заклинание ждёт, согласится ли противник. Если цель исчезла, спрашивать не о чем.
func awaiting_offer(entry):
	return card_data(entry.kind).has("offer") and !entry.has("accepted") and !fizzles(entry)

func answer_offer(entry,accepted):
	if ending or phase!=Phase.RESOLVING or !stack or !is_same(stack.back(),entry) or !awaiting_offer(entry): return false
	entry.accepted=accepted
	record("offer",1-entry.side)
	history.back().accepted=accepted
	return true

func resolve_offer(entry,unit):
	var offer=card_data(entry.kind).offer
	if entry.accepted:
		mana[1-entry.side]+=offer.energy
		steal(entry,unit,entry.side)
	else:
		Abilities.stun(self,entry,unit)
		heal_reputation(entry.side,offer.heal,entry)

# Боец с этой картой, готовый выйти со скамейки: первый слева. Оглушённый войти в бой не может.
func on_call(side,card_id):
	for u in group(side):
		if u.card_id==card_id and u.life>0 and !u.stunned: return u
	return null

# Прибавка положена, только если из двоих выжил один союзник.
func resolve_duel(entry,ally,enemy,bonus):
	Combat.duel(self,ally,enemy)
	# Прогноз оставляет погибших на местах, чтобы показать результат.
	if !preview_only: units=units.filter(func(u): return u.life>0 or !(is_same(u,ally) or is_same(u,enemy)))
	if ally.life>0 and enemy.life<=0: Abilities.boost(self,entry,ally,bonus.power,bonus.health)

func apply_spell(entry):
	if fizzles(entry): return
	var data=card_data(entry.kind)
	var live=affected(entry)
	if data.has("coin"):
		# Прогноз не угадывает бросок, а только отмечает бойца.
		if preview_only:
			for u in live: u.uncertain=true
			return
		data=data.merged(data.coin.win if flip_coin(entry) else data.coin.lose)
	if data.has("offer"):
		# Ответ противника заранее неизвестен.
		if preview_only and !entry.has("accepted"): live[0].uncertain=true
		else: resolve_offer(entry,live[0])
		return
	if data.has("call"):
		var caller=on_call(entry.side,data.call)
		if caller!=null:
			swap_places(caller,live[0])
			return
	if data.has("duel"):
		resolve_duel(entry,live[0],live[1],data.duel)
		return
	# Урон получают все сразу. Гибели обрабатываем, когда ранения уже нанесены.
	if data.has("target_damage"):
		for u in live:
			if u is int: damage_reputation(u,data.target_damage)
			else: Abilities.damage(u,data.target_damage,self)
		for u in live:
			if u is int or u.life>0: continue
			if phase==Phase.BLOCK and u.side!=round_owner and !u.forced:
				u.lane=-1
			if phase==Phase.ACTION and u.lane>=0:
				if u.side==round_owner: withdraw_attacker(u)
				else: u.lane=-1
			Abilities.on_death(self,u)
			if !preview_only and (!in_combat() or u.lane<0):
				units=units.filter(func(v): return !is_same(v,u))
		# Репутация не погибает, поэтому считаем только бойцов.
		if data.has("kill_damage") and live.any(func(u): return !(u is int) and u.life<=0): damage_reputation(1-entry.side,data.kill_damage)
	if data.has("self_damage"): damage_reputation(entry.side,data.self_damage)
	for u in live:
		if u is int or u.life<=0: continue
		# Безмолвие идёт первым, чтобы не снять остальные эффекты того же заклинания.
		if data.get("silence",false): Abilities.silence(self,entry,u)
		if data.get("restore",false): Abilities.restore(self,entry,u)
		if data.has("delayed_damage"): Abilities.delay(self,entry,u,entry.kind)
		if data.get("stun",false): Abilities.stun(self,entry,u)
		Abilities.round_stats(self,entry,u,data)
		if data.has("grant_skill"): Abilities.grant_skill(self,entry,u,data.grant_skill)
	if data.get("swap",false) and live.size()==2: swap_places(live[0],live[1])
	if data.has("damage"):
		damage_reputation(1-entry.side,data.damage)
	if data.has("heal"): heal_reputation(entry.side,data.heal,entry)
	# Усиление идёт до добора, чтобы вытянутые карты пришли уже усиленными.
	if data.has("everywhere"): grant_everywhere(entry,data.everywhere)
	for kind in data.get("fetch",[]): draw_card(entry.side,kind,entry)
	for i in data.get("draw",0):
		deal(entry.side)
		if ending: return

func resolve_next():
	if ending or phase!=Phase.RESOLVING or !stack or (!preview_only and awaiting_offer(stack.back())): return false
	var entry=stack.pop_back()
	record("resolve",entry.side)
	history.back().kind=entry.kind
	apply_spell(entry)
	if !ending and !stack:
		check_result()
		if !ending:
			if initiator<0: phase=Phase.LOCKED
			else:
				phase=Phase.ACTION
				priority=1-initiator
				initiator=-1
	return true

# Только известные действия. Не запускаем сценарий соперника и следующий раунд.
func forecast():
	var sim=get_script().new()
	sim.preview_only=true
	sim.hp=hp.duplicate()
	sim.excess_damage=excess_damage.duplicate()
	sim.units=units.duplicate(true)
	# Обмен местами и возврат в руку меняют список, а поле сверяет бойцов по прежнему порядку.
	var shown=sim.units.duplicate()
	sim.hand=hand.duplicate()
	sim.enemy_hand=enemy_hand.duplicate()
	sim.decks=decks.duplicate(true)
	sim.hand_grants=hand_grants.duplicate(true)
	sim.deck_grants=deck_grants.duplicate(true)
	sim.surcharges=surcharges.duplicate(true)
	sim.deck_factions=deck_factions.duplicate(true)
	sim.turn=turn
	sim.mana=mana.duplicate()
	sim.reserve=reserve.duplicate()
	sim.round_owner=round_owner
	sim.priority=priority
	sim.attack_available=false
	var battle=in_combat() or !group(round_owner,true).is_empty()
	sim.initiator=-1 if battle else priority
	# Копии Лили могут совпадать по всем значениям. Связываем цели по ссылке.
	var entries=stack+pending
	for j in entries.size():
		var entry=entries[j]
		var copy=entry.duplicate()
		copy.targets=[]
		for target in entry.targets:
			if target is int:
				copy.targets.append(target)
				continue
			for i in units.size():
				if is_same(units[i],target):
					copy.targets.append(sim.units[i])
					break
		if j>=stack.size(): sim.pending.append(copy)
		else: sim.stack.append(copy)
	sim._commit_spells()
	if battle and phase==Phase.ACTION: Abilities.on_attack(sim)
	sim.phase=Phase.RESOLVING if sim.stack else Phase.LOCKED
	while sim.resolve_next(): pass
	if battle and !sim.ending:
		for pair in sim.prepare_combat():
			sim.hit(pair[0],pair[1])
		sim.check_result()
	# Оставляем погибших на местах для показа результата.
	return {"hp":sim.hp,"displayed_hp":[sim.displayed_hp(0),sim.displayed_hp(1)],
		"units":shown+sim.units.filter(func(u): return !shown.any(func(v): return is_same(u,v))),"ending":sim.ending}

func can_challenge(u):
	return u!=null and u.lane>=0 and can_attack(u.side) and can_arrange(u) and Abilities.has_skill(u,"Выбор противника")

func can_force(u,enemy):
	if u==null or u.lane<0 or !can_attack(u.side) or !can_arrange(u): return false
	if enemy==null: return unit_at_lane(1-u.side,u.lane)!=null
	if enemy.side==u.side or enemy.life<=0 or enemy.lane>=0: return false
	if !units.any(func(v): return is_same(v,enemy)): return false
	return can_challenge(u) or Abilities.has_skill(enemy,"Уязвимость")

# Пока атака не подтверждена, вызванный враг возвращается на скамейку,
# если исчез навык, который позволял его вызвать.
func release_forced():
	if phase!=Phase.ACTION: return
	for enemy in units:
		if !enemy.forced or Abilities.has_skill(enemy,"Уязвимость"): continue
		var caller=unit_at_lane(1-enemy.side,enemy.lane)
		if caller!=null and Abilities.has_skill(caller,"Выбор противника"): continue
		enemy.lane=-1
		enemy.forced=false

func challenge(u,enemy):
	if !can_force(u,enemy): return false
	var old=unit_at_lane(1-u.side,u.lane)
	if old!=null:
		old.lane=-1
		old.forced=false
	if enemy!=null:
		enemy.lane=u.lane
		enemy.forced=true
	return true

func return_to_bench(u):
	if u.lane<0 or !can_arrange(u): return false
	if phase==Phase.ACTION: withdraw_attacker(u)
	else:
		u.lane=-1
		# Заклинание, которому нужен блокирующий, возвращается в руку вместе со снятым блоком.
		for i in range(pending.size()-1,-1,-1):
			if card_data(pending[i].kind).get("blocker",false) and pending[i].targets.any(func(v): return is_same(u,v)): cancel_spell(i)
	return true

func withdraw_attacker(u):
	var previous=u.lane
	var defender=unit_at_lane(1-u.side,previous)
	if defender!=null:
		defender.lane=-1
		defender.forced=false
	u.lane=-1
	# Только атакующие смыкают ряд. Блок остаётся напротив своей цели.
	for ally in units:
		if ally.lane>previous: ally.lane-=1

func enter_combat(u,lane=-1):
	if !can_arrange(u): return false
	var row=group(u.side,true)
	if u.lane<0:
		if !can_enter(u): return false
		if phase==Phase.ACTION: lane=row.size()
	if lane<0 or lane>=MAX_UNITS: return false
	if phase==Phase.BLOCK and !valid_block_slot(u,lane): return false
	var other=unit_at_lane(u.side,lane)
	if other!=null:
		if u.lane<0 or other.forced: return false
		if phase==Phase.ACTION:
			var left=unit_at_lane(1-u.side,u.lane)
			var right=unit_at_lane(1-u.side,lane)
			if left!=null: left.lane=lane
			if right!=null: right.lane=u.lane
		other.lane=u.lane
	elif phase==Phase.ACTION and u.lane>=0:
		return false
	u.lane=lane
	return true

func declare_attack(side):
	if !can_attack(side) or !group(side,true): return false
	_commit_spells()
	attack_available=false
	combat_width=group(side,true).size()
	Abilities.on_attack(self)
	passed=false
	phase=Phase.BLOCK
	priority=1-side
	record("attack",side)
	return true

func confirm_blocks(side):
	if ending or phase!=Phase.BLOCK or priority!=side: return false
	# Принудительный блок выбрал атакующий. Защитник этим ничего не добавил.
	var respond=burst_response or !pending.is_empty() or units.any(func(u): return u.side==side and u.lane>=0 and !u.forced)
	_commit_spells()
	if respond:
		phase=Phase.RESPONSE
		priority=round_owner
	else:
		phase=Phase.RESOLVING if stack else Phase.LOCKED
	record("blocks",side)
	return true

func prepare_combat():
	if ending or stack or phase!=Phase.LOCKED: return []
	phase=Phase.STRIKES
	return Combat.prepare(self)

# До пары дошла очередь: сначала срабатывает способность блокирующего. false, если атакующий ушёл и удара не будет.
func engage(striker,victim):
	if victim!=null and striker.life>0 and victim.life>0: Abilities.trigger(self,"block",victim)
	return units.any(func(u): return is_same(u,striker))

func hit(striker,victim):
	Combat.hit(self,striker,victim)

# Выжившие садятся на скамейку в том порядке, в котором стояли в бою.
# Они делят между собой свои места, оставшиеся на скамейке не сдвигаются.
func keep_combat_order(side):
	var fighters=group(side,true)
	fighters.sort_custom(func(a,b): return a.lane<b.lane)
	for i in units.size():
		if units[i].side==side and units[i].lane>=0: units[i]=fighters.pop_front()

# После боя на стороне снова не больше шести. Лишними оказываются только призванные в эту атаку,
# начиная с последнего. Удаление не считается гибелью.
# Поле вызывает функцию до finish_combat, чтобы показать исчезновение, пока ряд стоит на месте.
func remove_overflow():
	var excess=[]
	if ending or phase!=Phase.STRIKES: return excess
	for side in 2:
		var alive=units.filter(func(u): return u.side==side and u.life>0)
		var extra=alive.size()-MAX_UNITS
		if extra>0: excess.append_array(alive.filter(func(u): return u.has("reinforcement")).slice(-extra))
	units=units.filter(func(u): return !excess.any(func(v): return is_same(u,v)))
	return excess

func finish_combat():
	if ending or phase!=Phase.STRIKES: return
	remove_overflow()
	units=units.filter(func(u): return u.life>0)
	for side in 2: keep_combat_order(side)
	for u in units:
		u.lane=-1
		u.forced=false
		u.blocked=false
		u.erase("reinforcement")
	combat_width=0
	phase=Phase.ACTION
	priority=1-round_owner
	record("combat",round_owner)
	check_result()

func check_result():
	if ending: return
	if hp.min()==0:
		if hp.max()==0: finish("Ничья")
		else: finish("Победа" if hp[1]==0 else "Поражение")

# Мимолётные карты уходят до добора, поэтому освобождают место в руке.
func expire_fleeting():
	for side in 2:
		var cards=enemy_hand if side else hand
		expired[side]=0
		for i in range(cards.size()-1,-1,-1):
			if !grants_at(i,side).any(func(grant): return grant.get("fleeting",false)): continue
			cards.remove_at(i)
			hand_grants[side].remove_at(i)
			expired[side]+=1
			record("fleeting",side)
			if !side: card_expired.emit(i)

func _next_round():
	Abilities.expire_ephemeral(self)
	expire_fleeting()
	return_stolen()
	var losses=[]
	for u in units:
		var before=Vector2i(u.power,u.life)
		u.barrier=false
		u.stunned=false
		u.erase("block_spent")
		var data=card_data(u.card_id)
		u.power=data.attack+u.granted_power
		if u.round_health: u.life=mini(u.life,data.health+u.granted_health)
		u.round_health=0
		u.round_granted.clear()
		u.effects=u.effects.filter(func(e): return !e.temporary)
		losses.append({"unit":u,"loss":before-Vector2i(u.power,u.life)})
		Abilities.regenerate(self,u)
	for side in 2:
		reserve[side]=mini(3,reserve[side]+mana[side])
	turn+=1
	# Сообщаем уже в новом раунде и до его способностей: сначала спадает старое.
	for item in losses: Abilities.weaken(self,item.unit,item.loss)
	round_owner=1-round_owner
	attack_available=true
	passed=false
	priority=round_owner
	record("round",round_owner)
	mana.fill(mini(10,turn))
	draw_round()
	if ending: return
	Abilities.advance_countdowns(self)
	for u in units:
		if u.life>0: Abilities.trigger(self,"round_start",u)
