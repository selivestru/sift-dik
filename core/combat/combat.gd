extends RefCounted

static func prepare(game):
	var side=game.attacker()
	var attacks=game.group(side,true)
	attacks.sort_custom(func(a,b): return a.lane<b.lane)
	var pairs=[]
	for u in attacks:
		var blocker=game.unit_at_lane(1-side,u.lane)
		# Погибшие остаются на своих местах до finish_combat.
		if u.life<=0: continue
		if (blocker!=null and blocker.life<=0) or (blocker==null and u.blocked):
			if !Abilities.has_skill(u,"Пробивание"): continue
			blocker=null
		pairs.append([u,blocker])
	return pairs

const Abilities=preload("res://core/match/abilities.gd")

# Каждый шаг соответствует одному столкновению в анимации и прогнозе.
static func steps(striker,victim):
	if victim==null: return [[striker,null,false]]
	if Abilities.has_skill(striker,"Быстрая атака"):
		return [[striker,victim,false],[victim,striker,false]]
	return [[striker,victim,true]]

# Эфемерный погибает от собственного удара. Щит и Стойкость не спасают.
static func spend(unit):
	if unit.power>0 and Abilities.has_skill(unit,"Эфемерность"): unit.life=0

# Второй удар отменяется, если один из участников погиб при первом.
static func can_strike(step):
	if step[0].life<=0 or (step[1]!=null and step[1].life<=0): return false
	# При обычном обмене достаточно, чтобы мог ударить один из двух бойцов.
	return step[0].power>0 or (step[2] and step[1].power>0)

static func impact(game,source,target,mutual):
	if target==null:
		game.damage_reputation(1-source.side,source.power)
		Abilities.trigger(game,"reputation_strike",source)
		ram(game,source)
		spend(source)
		if source.life<=0: Abilities.on_death(game,source)
		return [source.power]
	var counter=target.power
	var damage=source.power
	if source.side==game.attacker() and Abilities.has_skill(source,"Пробивание"):
		var required=target.life+int(Abilities.has_skill(target,"Стойкость"))
		if damage>required:
			game.damage_reputation(target.side,damage-required)
			Abilities.trigger(game,"reputation_strike",source)
			damage=required
	ram(game,source)
	return exchange(game,source,target,damage,counter,mutual)

# Таран: каждый заряд отдельно от удара снимает 1 Репутацию. Щит защитника не мешает.
static func ram(game,source):
	if source.side!=game.attacker() or source.power<=0: return
	var charges=Abilities.charges(source,"Таран")
	if !charges: return
	game.rammed.emit(source,charges)
	game.damage_reputation(1-source.side,charges)

# Поединок вне боя: оба бьют одновременно, навыки атакующего не действуют.
static func duel(game,source,target):
	if source.power>0 or target.power>0: exchange(game,source,target,source.power,target.power,true)

static func exchange(game,source,target,damage,counter,mutual):
	var victim_alive=target.life>0
	var striker_alive=source.life>0
	var amounts=[Abilities.damage(target,damage,game)]
	if mutual: amounts.append(Abilities.damage(source,counter,game))
	# Ярость засчитывает только гибель от самого удара, не от Эфемерности.
	var killed=victim_alive and target.life<=0
	var avenged=striker_alive and source.life<=0
	spend(source)
	if mutual: spend(target)
	if killed: Abilities.enrage(game,source)
	if avenged: Abilities.enrage(game,target)
	# Оба участника обычного обмена наносят урон до реакций на гибель.
	if victim_alive and target.life<=0: Abilities.on_death(game,target)
	if striker_alive and source.life<=0: Abilities.on_death(game,source)
	return amounts

static func hit(game,striker,victim):
	if !game.engage(striker,victim): return
	for step in steps(striker,victim):
		if can_strike(step): impact(game,step[0],step[1],step[2])
