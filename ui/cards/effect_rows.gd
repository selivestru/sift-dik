extends RefCounted

# Строки блока действующих эффектов для просмотра бойца с поля и усиленной карты в руке.
# Только читает данные: правила матча сюда не заглядывают.
const Catalog=preload("res://cards/catalog.gd")

static func rounds(n):
	if n%10==1 and n%100!=11: return "%d раунд" % n
	if n%10 in [2,3,4] and n%100 not in [12,13,14]: return "%d раунда" % n
	return "%d раундов" % n

static func add(rows,source,text,skills=[],turns=0):
	var title=Catalog.lookup(source).name if source>=0 else "Эффект"
	# Полностью одинаковые эффекты объединяются.
	for row in rows:
		if row.source==title and row.text==text:
			row.count+=1
			return
	rows.append({"source":title,"text":text,"skills":skills,"count":1,"turns":turns})

# Прибавки карты в руке. На поле те же строки собирает build.
static func from_grants(grants):
	var rows=[]
	for grant in grants:
		if grant.get("fleeting",false): add(rows,grant.kind,"Мимолётность",["Мимолётность"])
		elif grant.has("discount"): add(rows,grant.kind,("Стоимость −%d" if grant.discount>0 else "Стоимость +%d")%absi(grant.discount))
		else: add(rows,grant.kind,"+%d|+%d" % [grant.power,grant.health])
	return rows

# Сначала всё, что ждёт Отсчёта, от ближайшего срока, затем прочие эффекты.
static func build(unit):
	var rows=[]
	var waiting=[]
	if unit.has("countdown"): waiting.append({"card":unit.card_id,"turns":unit.countdown,"text":"погибнет"})
	for effect in unit.delayed:
		waiting.append({"card":effect.card,"turns":effect.turns,"text":"%d ед. урона" % effect.damage})
	waiting.sort_custom(func(a,b): return a.turns<b.turns)
	for item in waiting:
		add(rows,item.card,"Через %s: %s" % [rounds(item.turns),item.text],[],item.turns)
	for effect in unit.effects:
		var parts=[]
		var skills=[]
		if effect.power or effect.health: parts.append("+%d|+%d" % [effect.power,effect.health])
		if effect.barrier: skills.append("Щит")
		if effect.silence: skills.append("Безмолвие")
		if effect.stun: skills.append("Оглушение")
		if effect.skill!="": skills.append(effect.skill)
		parts.append_array(skills)
		add(rows,effect.source," и ".join(parts)+(" до конца раунда" if effect.temporary else ""),skills)
	return rows
