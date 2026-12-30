extends RefCounted

# Русский текст служит ключом: его видят правила и тесты, а перевод появляется только на экране.
# Новый язык — это файл перевода i18n/<код>.po, флаг art/flags/<код>.svg и строка здесь.
const SOURCE="ru"
const LANGUAGES={
	"ru":{"name":"Русский","quotes":"«»","flag":preload("res://art/flags/ru.svg")},
	"en":{"name":"English","quotes":"“”","flag":preload("res://art/flags/en.svg")},
}
const PATH="user://siftdik_language.cfg"
static var path=PATH
static var code=SOURCE
static var messages:Translation=null

# context разделяет одинаковые русские слова с разным смыслом.
static func t(text,context=""):
	if !messages or text=="": return text
	var found=str(messages.get_message(text,context))
	return found if found!="" else text

static func quoted(text):
	var marks=LANGUAGES[code].quotes
	return marks[0]+text+marks[1]

static func apply(next):
	code=next
	messages=null if next==SOURCE else load("res://i18n/%s.po"%next)

# false — язык ещё не выбирали или запись не читается.
static func restore():
	var config=ConfigFile.new()
	if config.load(path)!=OK: return false
	var saved=config.get_value("language","code","")
	if !(saved is String and LANGUAGES.has(saved)): return false
	apply(saved)
	return true

static func choose(next):
	apply(next)
	var config=ConfigFile.new()
	config.set_value("language","code",next)
	return config.save(path)==OK
