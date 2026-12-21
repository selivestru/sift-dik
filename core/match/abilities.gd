extends RefCounted

const Catalog=preload("res://cards/catalog.gd")

static func has_skill(unit,skill):
	return skill in Catalog.lookup(unit.card_id).get("keywords",[])

static func choices(data):
	return data.get("play",{}).get("choices",[])

static func supports(unit):
	var rules=Catalog.lookup(unit.card_id).get("triggers",{}).get("attack",[])
	return rules.any(func(rule): return rule.get("target")=="right")

static func trigger(game,event,source,data=null):
	if data==null: data=Catalog.lookup(source.card_id)
	for rule in data.get("triggers",{}).get(event,[]):
		# Особые карты могут обработать событие собственным скриптом.
		if rule.has("handler"):
			rule.handler.resolve(game,source,rule)
			continue
		var target=source
		match rule.target:
			"right": target=game.unit_at_lane(source.side,source.lane+1)
			"self": pass
			_: assert(false,"Неизвестная цель"); continue
		if target==null or target.life<=0: continue
		if rule.has("condition") and !rule.condition.matches(game,source,target): continue
		match rule.effect:
			"barrier": target.barrier=true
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
