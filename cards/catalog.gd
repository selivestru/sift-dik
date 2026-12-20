extends RefCounted

const LILY = 0
const SNOW = 1
const FAST_SNOW = 2
const SLOW_SNOW = 3

# Ключ — постоянный ID. Варианты снежка 2 и 3 создаются только в lookup.
static var _cards = {
	LILY: {"name":"Лили","portrait_x":0.39,"art":"lily","energy":3,"factions":["A","B"],"rarity":"Эпическая",
	"quote":"Я просила поставить одну песню. Кто знал, что все останутся до утра?",
	"attack":5,"health":4,"keywords":[],"description":""},
	SNOW: {"name":"Кинуть снежком","art":"snow","energy":2,"factions":["B"],"rarity":"Редкая",
	"quote":"Ты же сам сказал, что я не попаду.",
	"speed":"Взрывное","targets":1,"power_bonus":3,"description":"Дайте союзнику +3 к атаке\nдо конца раунда."}
}

static func gallery_ids():
	return _cards.keys()

static func lookup(kind):
	if kind not in [FAST_SNOW,SLOW_SNOW]:
		return _cards[kind]
	var variant_data = _cards[SNOW].duplicate(true)
	variant_data.speed = "Быстрое" if kind==FAST_SNOW else "Медленное"
	return variant_data
