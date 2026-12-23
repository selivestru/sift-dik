extends RefCounted

static func prepare(game):
	var side=game.attacker()
	var attacks=game.group(side,true)
	attacks.sort_custom(func(a,b): return a.lane<b.lane)
	var pairs=[]
	for u in attacks:
		var blocker=game.unit_at_lane(1-side,u.lane)
		# Погибшие остаются на своих местах до finish_combat.
		if u.life<=0 or (blocker!=null and blocker.life<=0): continue
		pairs.append([u,blocker])
	return pairs

const Abilities=preload("res://core/match/abilities.gd")

# Каждый шаг соответствует одному столкновению в анимации и прогнозе.
static func steps(striker,victim):
	if victim==null: return [[striker,null,false]]
	if Abilities.has_skill(striker,"Быстрая атака"):
		return [[striker,victim,false],[victim,striker,false]]
	return [[striker,victim,true]]

static func impact(game,source,target,mutual):
	if target==null:
		game.damage_reputation(1-source.side,source.power)
		return [source.power]
	var victim_alive=target.life>0
	var striker_alive=source.life>0
	var counter=target.power
	var amounts=[Abilities.damage(target,source.power,game)]
	if mutual: amounts.append(Abilities.damage(source,counter,game))
	# Оба участника обычного обмена наносят урон до реакций на гибель.
	if victim_alive and target.life<=0: Abilities.on_death(game,target)
	if mutual and striker_alive and source.life<=0: Abilities.on_death(game,source)
	return amounts

static func hit(game,striker,victim):
	for step in steps(striker,victim):
		if step[0].life>0: impact(game,step[0],step[1],step[2])
