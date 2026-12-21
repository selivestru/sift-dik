extends RefCounted

const Factions=preload("res://cards/factions.gd")

const LILY = 0
const SNOW = 1
const FAST_SNOW = 2
const SLOW_SNOW = 3
const TREMOLO = 4
const CHICK = 5
const NEUTRAL = 6
const DIK = 7
const PATHS = [CHICK, NEUTRAL, DIK]

# Только для просмотра. В каждой группе можно открыть любую карту первой.
const RELATED_GROUPS = [[SNOW, FAST_SNOW, SLOW_SNOW], [TREMOLO, CHICK], [TREMOLO, NEUTRAL], [TREMOLO, DIK]]

static func related_ids(id,groups=RELATED_GROUPS):
	var ids=[id]
	for group in groups:
		if id in group:
			for other in group:
				if other not in ids: ids.append(other)
	return ids

# Ключ — постоянный ID. Варианты снежка 2 и 3 создаются только в lookup.
static var _cards = {
	LILY: {"name":"Лили","portrait_x":0.39,"art":"lily","energy":3,"factions":["hots","purple_rose"],"rarity":"Эпическая",
	"quote":"Я просила поставить одну песню. Кто знал, что все останутся до утра?",
	"attack":5,"health":4,"keywords":[],"description":""},
	SNOW: {"name":"Кинуть снежком","art":"snow","energy":2,"factions":["diks"],"rarity":"Редкая",
	"quote":"Ты же сам сказал, что я не попаду.",
	"speed":"Взрывное","targets":1,"power_bonus":3,"description":"Дайте союзнику +3 к атаке\nдо конца раунда."},
	TREMOLO: tremolo("Тремоло",3,3,[], "Розыгрыш: выберите путь —\nТремоло CHICK, Тремоло Neutral\nили Тремоло DIK.",{"play":{"choices":PATHS}}),
	CHICK: tremolo("Тремоло CHICK",2,4,["Стойкость"],"Поддержка: дайте Щит\nподдерживаемому союзнику.",{
		"base":TREMOLO,"triggers":{"attack":[{"target":"right","effect":"barrier"}]}}),
	NEUTRAL: tremolo("Тремоло Neutral",3,3,["Выбор противника"],"",{"base":TREMOLO}),
	DIK: tremolo("Тремоло DIK",4,2,["Быстрая атака"],"Атака: дайте мне +1|+0\nв этом раунде.",{
		"base":TREMOLO,"triggers":{"attack":[{"target":"self","effect":"round_power","amount":1}]}})
}

static func tremolo(title,power,life,skills,description,extra):
	return {"name":title,"art":"tremolo","energy":3,"factions":["diks"],"rarity":"Легендарная",
		"quote":"Если пойдёшь за своим сердцем… окажешься именно там, где должен быть",
		"attack":power,"health":life,"keywords":skills,"description":description}.merged(extra)

static func base_id(id):
	return lookup(id).get("base",id)

static func gallery_ids():
	return _cards.keys().filter(func(id): return base_id(id)==id)

static func valid_factions(data):
	return Factions.valid(data.factions,2 if data.has("attack") else 1)

static func deck_matches_factions(deck,chosen):
	if !Factions.valid(chosen): return false
	for id in deck:
		if !_cards.has(id) and id not in [FAST_SNOW,SLOW_SNOW]: return false
		var data=lookup(id)
		if base_id(id)!=id or !valid_factions(data) or !Factions.matches(data.factions,chosen): return false
	return true

static func lookup(kind):
	if kind not in [FAST_SNOW,SLOW_SNOW]:
		return _cards[kind]
	var variant_data = _cards[SNOW].duplicate(true)
	variant_data.speed = "Быстрое" if kind==FAST_SNOW else "Медленное"
	return variant_data
