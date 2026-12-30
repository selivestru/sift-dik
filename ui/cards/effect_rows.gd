extends RefCounted

# Строки блока действующих эффектов для просмотра бойца с поля и усиленной карты в руке.
# Только читает данные: правила матча сюда не заглядывают.
const Catalog=preload("res://cards/catalog.gd")
const Lang=Catalog.Lang

static func rounds(n):
	if n%10==1 and n%100!=11: return Lang.t("%d раунд") % n
	if n%10 in [2,3,4] and n%100 not in [12,13,14]: return Lang.t("%d раунда") % n
	return Lang.t("%d раундов") % n

static func add(rows,source,text,skills=[],turns=0):
	var title=Catalog.title(Catalog.lookup(source)) if source>=0 else Lang.t("Эффект")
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
		if grant.get("fleeting",false): add(rows,grant.kind,Lang.t("Мимолётность"),["Мимолётность"])
		elif grant.has("discount"): add(rows,grant.kind,Lang.t("Стоимость −%d" if grant.discount>0 else "Стоимость +%d")%absi(grant.discount))
		else: add(rows,grant.kind,"+%d|+%d" % [grant.power,grant.health])
	return rows

# Сначала всё, что ждёт Отсчёта, от ближайшего срока, затем прочие эффекты.
static func build(unit):
	var rows=[]
	var waiting=[]
	if unit.has("countdown"): waiting.append({"card":unit.card_id,"turns":unit.countdown,"text":Lang.t("погибнет")})
	for effect in unit.delayed:
		waiting.append({"card":effect.card,"turns":effect.turns,"text":Lang.t("%d ед. урона") % effect.damage})
	waiting.sort_custom(func(a,b): return a.turns<b.turns)
	for item in waiting:
		add(rows,item.card,Lang.t("Через %s: %s") % [rounds(item.turns),item.text],[],item.turns)
	for effect in unit.effects:
		if effect.get("endured",false):
			add(rows,effect.source,Lang.t("Уже пережил смертельный урон"))
			continue
		var parts=[]
		var skills=[]
		if effect.power or effect.health: parts.append("+%d|+%d" % [effect.power,effect.health])
		if effect.barrier: skills.append("Щит")
		if effect.silence: skills.append("Безмолвие")
		if effect.stun: skills.append("Оглушение")
		if effect.skill!="": skills.append(effect.skill)
		if effect.get("stolen",false): skills.append("Переманивание")
		parts.append_array(skills.map(func(key): return Lang.t(key)))
		var text=Lang.t(" и ").join(parts)
		add(rows,effect.source,Lang.t("%s до конца раунда")%text if effect.temporary else text,skills)
	return rows
