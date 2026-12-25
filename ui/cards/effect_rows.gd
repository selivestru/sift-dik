extends RefCounted

# Строки блока действующих эффектов для просмотра бойца с поля.
# Только читает бойца: правила матча сюда не заглядывают.
const Catalog=preload("res://cards/catalog.gd")

static func rounds(n):
	if n%10==1 and n%100!=11: return "%d раунд" % n
	if n%10 in [2,3,4] and n%100 not in [12,13,14]: return "%d раунда" % n
	return "%d раундов" % n

static func add(rows,source,text,skills=[]):
	var title=Catalog.lookup(source).name if source>=0 else "Эффект"
	# Полностью одинаковые эффекты объединяются.
	for row in rows:
		if row.source==title and row.text==text:
			row.count+=1
			return
	rows.append({"source":title,"text":text,"skills":skills,"count":1})

static func build(unit):
	var rows=[]
	if unit.has("countdown"): add(rows,unit.card_id,"Погибнет через "+rounds(unit.countdown))
	for effect in unit.effects:
		var parts=[]
		var skills=[]
		if effect.power or effect.health: parts.append("+%d|+%d" % [effect.power,effect.health])
		if effect.barrier: skills.append("Щит")
		if effect.stun: skills.append("Оглушение")
		if effect.skill!="": skills.append(effect.skill)
		parts.append_array(skills)
		add(rows,effect.source," и ".join(parts)+(" до конца раунда" if effect.temporary else ""),skills)
	for effect in unit.delayed:
		add(rows,effect.card,"%d ед. урона через %s" % [effect.damage,rounds(effect.turns)])
	return rows
