extends RefCounted

const Catalog=preload("res://cards/catalog.gd")
const Abilities=preload("res://core/match/abilities.gd")

# Без бойца на первые раунды меняем всю руку. Иначе оставляем карты до 3 Энергии
# и одного бойца за 4.
static func mulligan(game):
	var cards=game.enemy_hand.map(Catalog.lookup)
	var ready=cards.any(func(data): return !data.has("speed") and data.energy<=3)
	var late=false
	var replaced=[]
	for i in cards.size():
		var data=cards[i]
		if ready and data.energy<=3: continue
		if ready and !late and data.energy==4 and !data.has("speed"):
			late=true
			continue
		replaced.append(i)
	return replaced

static func prey(game,power,life,attacker=null):
	var best=null
	for foe in game.group(0):
		if attacker!=null and !game.can_force(attacker,foe): continue
		var damage=power-int(Abilities.has_skill(foe,"Стойкость"))
		if foe.barrier or foe.life>damage or foe.power>=life: continue
		if best==null or foe.power>best.power: best=foe
	return best

static func choose(game,options):
	if Catalog.NEUTRAL in options:
		var neutral=Catalog.lookup(Catalog.NEUTRAL)
		if prey(game,neutral.attack,neutral.health)!=null: return Catalog.NEUTRAL
	if Catalog.CHICK in options and (game.hp[1]<=8 or game.group(1).any(func(u): return u.power>=4 and !u.barrier)):
		return Catalog.CHICK
	return Catalog.DIK if Catalog.DIK in options else options.front()

# Кого лечить: сначала Джона Боя ради Щита, затем самого раненого.
static func choose_allies(game,data,replaced=null):
	var rule=Abilities.chosen_rule(data)
	if rule==null or !rule.ally: return []
	var options=game.chosen_options(rule,1,replaced)
	if options.is_empty(): return []
	var best=options.front()
	for unit in options:
		if _need(unit)>_need(best): best=unit
	return [best]

static func _need(unit):
	return Abilities.max_health(unit)-unit.life+(100 if unit.card_id==Catalog.JOHN_BOY and !unit.barrier else 0)

static func arrange(game):
	var row=game.group(1).filter(game.can_enter)
	# Ставим поддержку слева от сильного союзника.
	var supports=row.filter(Abilities.supports)
	if supports:
		row=row.filter(func(u): return !Abilities.supports(u))
		row.sort_custom(func(a,b): return a.power>b.power)
		for i in supports.size(): row.insert(mini(i*2,row.size()),supports[i])
	for unit in row:
		game.enter_combat(unit)
		var target=prey(game,unit.power,unit.life,unit)
		if target!=null: game.challenge(unit,target)

static func block(game):
	var defenders=game.group(1).filter(game.can_arrange)
	if defenders.is_empty(): return
	var special=[]
	var ordinary=[]
	var candidates={}
	for lane in game.combat_width:
		var attacker=game.unit_at_lane(0,lane)
		if attacker==null or attacker.life<=0 or game.unit_at_lane(1,lane)!=null: continue
		if Abilities.has_skill(attacker,"Изворотливость") or Abilities.has_skill(attacker,"Вспыльчивость"):
			special.append(lane)
		else: ordinary.append(lane)
		candidates[lane]=[]
		for i in defenders.size():
			if game.valid_block_slot(defenders[i],lane): candidates[lane].append(i)
	var assigned={}
	for lane in special+ordinary:
		if assigned.size()==defenders.size(): break
		_assign_block(lane,candidates,assigned,{})
	for i in assigned: game.enter_combat(defenders[i],assigned[i])

# Сначала берём свободного защитника. Занятого переводим только если нашли
# ему замену. Индексы различают одинаковые копии, глубина ограничена полем.
static func _assign_block(lane,candidates,assigned,visited):
	for i in candidates[lane]:
		if !assigned.has(i):
			assigned[i]=lane
			return true
	for i in candidates[lane]:
		if visited.has(i): continue
		visited[i]=true
		if _assign_block(assigned[i],candidates,assigned,visited):
			assigned[i]=lane
			return true
	return false

static func snow_target(game):
	if game.hp[0]==1: return 0
	for unit in game.group(0):
		if unit.life==1 and !unit.barrier and !Abilities.has_skill(unit,"Стойкость"): return unit
	if game.can_attack(1) and game.group(1).any(game.can_enter): return 0
	return null
