extends RefCounted

const DATA = [
	{"name":"Лили","art":"lily","energy":3,"factions":["A","B"],"rarity":"Эпическая",
	"quote":"Я просила поставить одну песню. Кто знал, что все останутся до утра?",
	"attack":5,"health":4,"keywords":[],"description":""},
	{"name":"Кинуть снежком","art":"snow","energy":2,"factions":["B"],"rarity":"Редкая",
	"quote":"Ты же сам сказал, что я не попаду.",
	"speed":"Взрывное","description":"Дайте союзнику +3 к атаке\nдо конца раунда."}
]

# The prototype deck uses a third ID to exercise the fast spell queue.
const FAST_SNOW = 2

static func lookup(kind):
	if kind != FAST_SNOW:
		return DATA[kind]
	var variant_data = DATA[1].duplicate(true)
	variant_data.speed = "Быстрое"
	return variant_data
