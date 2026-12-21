extends RefCounted

const Catalog=preload("res://cards/catalog.gd")

static func has_skill(unit,skill):
	return skill in unit.get("granted",[]) or skill in Catalog.lookup(unit.card_id).get("keywords",[])

static func choices(data):
	return data.get("play",{}).get("choices",[])

static func supports(unit):
	var rules=Catalog.lookup(unit.card_id).get("triggers",{}).get("attack",[])
	return rules.any(func(rule): return rule.get("target")=="right")

static func round_stats(unit,effect):
	unit.power+=effect.get("power_bonus",0)
	var health=effect.get("health_bonus",0)
	unit.life+=health
	unit.round_health+=health
	if effect.get("barrier",false): unit.barrier=true

static func on_death(game,fallen):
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

static func trigger(game,event,source,data=null,fallen=null):
	if data==null: data=Catalog.lookup(source.card_id)
	for rule in data.get("triggers",{}).get(event,[]):
		if rule.has("fallen") and (fallen==null or fallen.card_id!=rule.fallen): continue
		# Особые карты могут обработать событие собственным скриптом.
		if rule.has("handler"):
			rule.handler.resolve(game,source,rule)
			continue
		var target=source
		match rule.target:
			"right": target=game.unit_at_lane(source.side,source.lane+1)
			"strongest_enemy": target=strongest_enemy(game,source.side)
			"self": pass
			_: assert(false,"Неизвестная цель"); continue
		if target==null or target.life<=0: continue
		if rule.has("condition") and !rule.condition.matches(game,source,target): continue
		match rule.effect:
			"barrier": target.barrier=true
			"round_stats":
				if target.card_id==rule.get("barrier_instead",-1): target.barrier=true
				else: round_stats(target,rule)
			"grant":
				var power=rule.get("power",0)
				var health=rule.get("health",0)
				target.power+=power
				target.granted_power+=power
				target.life+=health
				target.granted_health+=health
				if !has_skill(target,rule.skill): target.granted.append(rule.skill)
			"draw_card": game.draw_card(source.side,rule.card)
			"heal": game.heal_reputation(source.side,rule.amount)
			"round_power": target.power+=rule.amount
			_: assert(false,"Неизвестный эффект")

static func on_attack(game):
	var row=game.group(game.round_owner,true)
	row.sort_custom(func(a,b): return a.lane<b.lane)
	for unit in row: trigger(game,"attack",unit)

static func damage(unit,amount):
	if amount<=0: return 0
	if unit.barrier:
		unit.barrier=false
		return 0
	if has_skill(unit,"Стойкость"): amount-=1
	unit.life=maxi(0,unit.life-amount)
	return amount
