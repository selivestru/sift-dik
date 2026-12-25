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
	# Сначала оставляем подходящих защитников для тех, кого может блокировать не каждый.
	for picky in [true,false]:
		for lane in game.combat_width:
			var attacker=game.unit_at_lane(0,lane)
			if attacker==null or attacker.life<=0: continue
			if game.unit_at_lane(1,lane)!=null or ["Изворотливость","Вспыльчивость"].any(func(key): return Abilities.has_skill(attacker,key))!=picky: continue
			for defender in game.group(1):
				if game.enter_combat(defender,lane): break

static func snow_target(game):
	if game.hp[0]==1: return 0
	for unit in game.group(0):
		if unit.life==1 and !unit.barrier and !Abilities.has_skill(unit,"Стойкость"): return unit
	if game.can_attack(1) and game.group(1).any(game.can_enter): return 0
	return null
