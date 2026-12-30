extends RefCounted

const Catalog=preload("res://cards/catalog.gd")

# Сколько здоровья нужно бойцу, чтобы блокировать Вспыльчивость.
const BRASH_HEALTH=3
# Сколько атаки нужно бойцу, чтобы блокировать Устрашение.
const FEARSOME_POWER=3
# Навыки, заряды которых складываются. Остальные повторно не выдаются.
const STACKING=["Таран"]

static func has_skill(unit,skill):
	return skill in unit.get("granted",[]) or skill in unit.get("round_granted",[]) or skill in innate(unit)

# Навыки самой карты. Безмолвие отключает их до ухода бойца с поля.
static func innate(unit):
	return [] if unit.get("silenced",false) else Catalog.lookup(unit.card_id).get("keywords",[])

# Сколько раз навык действует на бойца: важно только для складывающихся.
static func charges(unit,skill):
	return innate(unit).count(skill)+unit.granted.count(skill)+unit.round_granted.count(skill)

# Боец ещё может пережить смертельный урон. Действует один раз, пока он на поле.
static func endures(unit):
	return !unit.silenced and !unit.get("endured",false) and Catalog.lookup(unit.card_id).get("last_stand",false)

static func choices(data):
	return data.get("play",{}).get("choices",[])

static func supports(unit):
	if unit.get("silenced",false): return false
	var rules=Catalog.lookup(unit.card_id).get("triggers",{}).get("attack",[])
	return rules.any(func(rule): return rule.get("target")=="right")

# Список действующих эффектов только описывает их для просмотра бойца.
# Расчёты ведутся по самим полям бойца.
static func record(unit,source,details):
	var id=-1 if source==null else source.get("card_id",source.get("kind",-1))
	unit.effects.append({"source":id,"power":0,"health":0,"skill":"","barrier":false,"stun":false,"silence":false,
		"temporary":false}.merged(details,true))

static func drop_barrier(unit):
	for effect in unit.effects: effect.barrier=false
	unit.effects=unit.effects.filter(func(e): return e.power or e.health or e.skill!="" or e.stun or e.silence or e.get("stolen",false) or e.get("endured",false))

static func stun(game,source,target):
	if target.life<=0: return
	var previous_lane=target.lane
	if target.lane>=0:
		if game.phase==game.Phase.ACTION:
			if target.side==game.round_owner: game.withdraw_attacker(target)
		elif target.side!=game.round_owner and (target.forced or game.phase!=game.Phase.BLOCK):
			var attacker=game.unit_at_lane(game.round_owner,target.lane)
			if attacker!=null: attacker.blocked=true
		target.lane=-1
		target.forced=false
	if !target.stunned: record(target,source,{"stun":true,"temporary":true})
	target.stunned=true
	game.stun_applied.emit(source,target,previous_lane)

# Снимает всё, что действует на бойца сейчас: навыки, способности, прибавки, Щит, оглушение и отсчёты.
# Текущее здоровье ограничено исходным максимумом. Новые эффекты действуют как обычно.
static func silence(game,source,target):
	if target.life<=0: return
	var data=Catalog.lookup(target.card_id)
	var before=Vector2i(target.power,target.life)
	target.silenced=true
	target.power=data.attack
	target.life=mini(target.life,data.health)
	target.granted_power=0
	target.granted_health=0
	target.round_health=0
	target.granted.clear()
	target.round_granted.clear()
	target.barrier=false
	target.stunned=false
	target.delayed.clear()
	target.erase("countdown")
	# Безмолвие не возвращает переманенного бойца хозяину, поэтому запись об этом остаётся.
	target.effects=target.effects.filter(func(e): return e.get("stolen",false))
	record(target,source,{"silence":true})
	weaken(game,target,before-Vector2i(target.power,target.life))
	game.release_forced()

static func weaken(game,unit,loss):
	loss=loss.maxi(0)
	if loss!=Vector2i.ZERO: game.unit_weakened.emit(unit,loss)

static func grant_skill(game,source,target,skill):
	var present=has_skill(target,skill)
	if !present or skill in STACKING:
		target.granted.append(skill)
		record(target,source,{"skill":skill})
		if skill=="Стойкость": game.toughness_gained.emit(target)
	if skill=="Уязвимость": game.vulnerability_applied.emit(source,target,present)

# Навык до конца раунда. Снимает его _next_round, действующий навык не повторяется.
static func lend_skill(unit,source,skill):
	if has_skill(unit,skill) and skill not in STACKING: return
	unit.round_granted.append(skill)
	record(unit,source,{"skill":skill,"temporary":true})

static func boost(game,source,unit,power,health,permanent=false,barrier=false):
	unit.power+=power
	unit.life+=health
	if permanent:
		unit.granted_power+=power
		unit.granted_health+=health
	else:
		unit.round_health+=health
	var had_barrier=unit.barrier
	if barrier: unit.barrier=true
	# Повторный Щит заряда не добавляет, поэтому и в описании он один.
	var shield=barrier and !had_barrier
	if shield and permanent: record(unit,source,{"barrier":true,"temporary":true})
	if power or health or (shield and !permanent):
		record(unit,source,{"power":power,"health":health,"barrier":shield and !permanent,"temporary":!permanent})
	if power>0 or health>0 or barrier:
		var bonus=Vector2i(maxi(power,0),maxi(health,0))
		game.unit_boosted.emit(source,unit,bonus,barrier,had_barrier)

# Прибавки, полученные картой в руке или колоде, действуют на бойца с момента выхода.
static func carry(unit,grants):
	for grant in grants:
		if !grant.power and !grant.health: continue
		unit.power+=grant.power
		unit.life+=grant.health
		unit.granted_power+=grant.power
		unit.granted_health+=grant.health
		record(unit,grant,{"power":grant.power,"health":grant.health})

# «Ярость»: выживший боец навсегда растёт за каждого врага, убитого его ударом.
static func enrage(game,unit):
	if unit.life<=0 or !has_skill(unit,"Ярость"): return
	boost(game,unit,unit,1,1,true)
	game.enraged.emit(unit)

# Снижение стоимости вытянутой карты. Каждый живой источник действует отдельно, цена не опускается ниже 0.
static func discounts(game,side,kind):
	var data=game.card_data(kind)
	var cost=data.energy
	var grants=[]
	for unit in game.units:
		if unit.side!=side or unit.life<=0 or unit.silenced: continue
		for rule in Catalog.lookup(unit.card_id).get("triggers",{}).get("draw",[]):
			assert(rule.target=="card" and rule.effect=="discount","Неизвестный эффект добора")
			if rule.faction not in data.factions: continue
			var amount=mini(rule.amount,cost)
			if amount<=0: continue
			cost-=amount
			grants.append({"kind":unit.card_id,"discount":amount,"power":0,"health":0})
	return grants

static func round_stats(game,source,unit,effect):
	boost(game,source,unit,effect.get("power_bonus",0),effect.get("health_bonus",0),false,effect.get("barrier",false))

# Кого выбирает игрок при розыгрыше бойца с такими способностями. null, если выбирать некого.
# От врагов можно отказаться, союзника выбирают обязательно, если он есть.
static func chosen_rule(data):
	var triggers=data.get("triggers",{})
	for rule in triggers.get("summon",[]):
		if rule.target=="chosen": return {"count":rule.count,"ally":false}
	for rule in triggers.get("play",[]):
		if rule.target=="chosen_ally": return {"count":1,"ally":true}
	return null

static func max_health(unit):
	return Catalog.lookup(unit.card_id).health+unit.granted_health+unit.round_health

# Лечит раны, но не выше текущего максимума. Без amount восстанавливает здоровье полностью.
static func restore(game,source,unit,amount=null):
	var wound=maxi(0,max_health(unit)-unit.life)
	var gain=wound if amount==null else mini(wound,amount)
	unit.life+=gain
	# Здоровая цель тоже показывает эффект, кроме самого источника.
	if gain or !is_same(source,unit): game.unit_restored.emit(source,unit,gain)

# Навык срабатывает в конце раунда, когда временные прибавки уже сняты.
static func regenerate(game,unit):
	if unit.life>0 and has_skill(unit,"Восстановление"): restore(game,unit,unit)

# Отложенный урон висит на самом бойце. Каждое наложение отсчитывается отдельно.
static func delay(game,source,target,card):
	var data=Catalog.lookup(card)
	var effect={"turns":data.delay,"damage":data.delayed_damage,"card":card}
	target.delayed.append(effect)
	game.delayed_applied.emit(source,target,effect)

static func advance_countdowns(game):
	var expired=[]
	for unit in game.units:
		if unit.life<=0: continue
		var due=[]
		for effect in unit.delayed:
			effect.turns-=1
			if effect.turns<=0: due.append(effect)
		unit.delayed=unit.delayed.filter(func(effect): return effect.turns>0)
		for effect in due:
			if unit.life<=0: break
			var lost=damage(unit,effect.damage,game)
			game.delayed_struck.emit(unit,lost)
		if unit.has("countdown"):
			unit.countdown-=1
			if unit.countdown==0: unit.life=0
		if unit.life<=0: expired.append(unit)
	if expired:
		game.units=game.units.filter(func(unit): return unit.life>0)
		for unit in expired: on_death(game,unit)

# Эфемерные, которые за раунд так и не ударили, погибают в его конце.
static func expire_ephemeral(game):
	var expired=game.units.filter(func(u): return u.life>0 and has_skill(u,"Эфемерность"))
	if !expired: return
	for unit in expired: unit.life=0
	game.units=game.units.filter(func(u): return u.life>0)
	for unit in expired: on_death(game,unit)

static func on_death(game,fallen):
	game.perished.emit(fallen)
	trigger(game,"death",fallen)
	for unit in game.units:
		if unit.side==fallen.side and unit.life>0:
			trigger(game,"ally_death",unit,null,fallen)

static func strongest_enemy(game,side):
	# При равенстве сохраняем первого бойца в порядке скамейки.
	var best=null
	for u in game.units:
		if u.side==side or u.life<=0: continue
		if best==null or u.power>best.power:
			best=u
		elif u.power==best.power:
			if u.life>best.life or (u.life==best.life and game.card_data(u.card_id).energy>game.card_data(best.card_id).energy):
				best=u
	return best

static func weakest_ally(game,side):
	var best=null
	for u in game.units:
		if u.side!=side or u.life<=0: continue
		if best==null or u.power<best.power:
			best=u
		elif u.power==best.power:
			if u.life<best.life or (u.life==best.life and game.card_data(u.card_id).energy<game.card_data(best.card_id).energy):
				best=u
	return best

# other — погибший союзник для ally_death, вышедший на поле для ally_summon или разыгранный для ally_play.
static func trigger(game,event,source,data=null,other=null,chosen=[]):
	if source.get("silenced",false): return
	if event=="summon" and has_skill(source,"Эзотерика"):
		var previous=game.reserve[source.side]
		game.reserve[source.side]=mini(3,previous+1)
		game.attuned.emit(source,previous)
	if data==null: data=Catalog.lookup(source.card_id)
	for rule in data.get("triggers",{}).get(event,[]):
		if rule.has("fallen") and (other==null or other.card_id!=rule.fallen): continue
		if rule.has("summoned") and (other==null or other.card_id!=rule.summoned): continue
		if event=="ally_play" and rule.has("faction") and rule.faction not in Catalog.lookup(other.card_id).factions: continue
		if rule.get("alone",false) and game.group(source.side,true).size()!=1: continue
		# Способность «впервые за раунд» тратится только на подходящего врага. Отметку снимает _next_round.
		if rule.target=="blocked_enemy":
			var enemy=game.unit_at_lane(1-source.side,source.lane)
			if enemy==null or enemy.life<=0 or enemy.power>rule.max_power: continue
			if rule.get("once",false):
				if source.get("block_spent",false): continue
				source.block_spent=true
			match rule.effect:
				"recall": game.recall(enemy,source,rule.get("surcharge",0))
				_: assert(false,"Неизвестный эффект")
			continue
		if event in ["ally_summon","ally_play"]: game.responded.emit(source)
		if event=="reputation_heal": game.healing_answered.emit(source)
		# Целей, выбранных игроком, может быть несколько или ни одной.
		if rule.target=="chosen":
			for enemy in chosen:
				if !game.valid_target(enemy,1-source.side): continue
				match rule.effect:
					"delayed_damage": delay(game,source,enemy,rule.card)
					_: assert(false,"Неизвестный эффект")
			continue
		if rule.target=="chosen_ally":
			for ally in chosen:
				if !game.valid_target(ally,source.side): continue
				match rule.effect:
					"restore":
						restore(game,source,ally,rule.get("amount"))
						if ally.card_id==rule.get("barrier_for",-1): boost(game,source,ally,0,0,false,true)
					_: assert(false,"Неизвестный эффект")
			continue
		if rule.target=="allies":
			for ally in game.units:
				if ally.side!=source.side or ally.life<=0: continue
				match rule.effect:
					"restore": restore(game,source,ally,rule.get("amount"))
					_: assert(false,"Неизвестный эффект")
			continue
		if rule.target=="other_attackers":
			for ally in game.group(source.side,true):
				if is_same(ally,source) or ally.life<=0 or rule.faction not in Catalog.lookup(ally.card_id).factions: continue
				match rule.effect:
					"round_power": boost(game,source,ally,rule.amount,0)
					_: assert(false,"Неизвестный эффект")
			continue
		var target=source
		match rule.target:
			"right": target=game.unit_at_lane(source.side,source.lane+1)
			"strongest_enemy": target=strongest_enemy(game,source.side)
			"weakest_ally": target=weakest_ally(game,source.side)
			"summoned_ally": target=other
			"self": pass
			_: assert(false,"Неизвестная цель"); continue
		# Собственная гибель — единственное событие, где источник уже мёртв.
		if target==null or (target.life<=0 and event!="death"): continue
		match rule.effect:
			"stun": stun(game,source,target)
			"barrier": boost(game,source,target,0,0,false,true)
			"round_stats":
				if target.card_id==rule.get("barrier_instead",-1): boost(game,source,target,0,0,false,true)
				else: round_stats(game,source,target,rule)
			"grant":
				boost(game,source,target,rule.get("power",0),rule.get("health",0),true)
				if rule.has("skill"): grant_skill(game,source,target,rule.skill)
			"draw_card": game.draw_card(source.side,rule.card,source)
			"create_card": game.create_card(source.side,rule.card,source,rule.get("fleeting",false))
			"surcharge": game.add_surcharge(1-source.side,rule.amount,source)
			"round_skill": lend_skill(target,source,rule.skill)
			"summon_attackers": game.summon_attackers(source,rule.cards)
			"heal": game.heal_reputation(source.side,rule.amount,source)
			"round_power": boost(game,source,target,rule.amount,0)
			_: assert(false,"Неизвестный эффект")

static func on_attack(game):
	var row=game.group(game.round_owner,true)
	row.sort_custom(func(a,b): return a.lane<b.lane)
	for unit in row: trigger(game,"attack",unit)

static func damage(unit,amount,game=null):
	if amount<=0: return 0
	if unit.barrier:
		unit.barrier=false
		drop_barrier(unit)
		if game!=null: game.barrier_broken.emit(unit)
		return 0
	if has_skill(unit,"Стойкость"):
		amount-=1
		if game!=null: game.toughness_blocked.emit(unit)
	var before=unit.life
	unit.life=maxi(0,unit.life-amount)
	if unit.life==0 and before>0 and endures(unit):
		unit.life=1
		unit.endured=true
		record(unit,unit,{"endured":true})
	if game!=null and amount>0: game.damage_dealt.emit(unit,amount)
	return before-unit.life if unit.life==1 else amount
