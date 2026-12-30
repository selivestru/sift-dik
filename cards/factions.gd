extends RefCounted

# Ключи совпадают с именами файлов. В картах и колодах храним только ключи.
const NAMES = {
	"diks":"ДИКи", "jocks":"Качки", "hots":"СЕКСи", "nerds":"Ботаны",
	"purple_rose":"Пурпурная роза", "snobs":"Снобы", "br":"B&R",
	"dorm":"Общажные", "feminists":"Феминистки", "others":"Вселенная Being A DIK"
}
# Стили игры из правил 97–106. Не дают автоматических бонусов.
const STYLES={
	"diks":"Братство, агрессия и безрассудство.",
	"jocks":"Физическое превосходство.",
	"hots":"Обаяние, влияние и поддержка.",
	"nerds":"Интеллект и планирование.",
	"purple_rose":"Тайны, интриги и манипуляции.",
	"snobs":"Богатство, статус и превосходство.",
	"br":"Власть, дисциплина и порядок.",
	"dorm":"Взаимовыручка и численность.",
	"feminists":"Солидарность и сопротивление.",
	"others":"Самостоятельность и индивидуальность."
}
static func title(id):
	return preload("res://i18n/lang.gd").t(NAMES[id])

# Сколько фракций можно выбрать для колоды.
const DECK_LIMIT=3
static var icons={}

static func icon(id):
	if !icons.has(id):
		icons[id]=load("res://art/factions/"+id+".webp")
	return icons[id]

static func valid(ids,limit=DECK_LIMIT):
	if ids.is_empty() or ids.size()>limit: return false
	for id in ids:
		if !NAMES.has(id) or ids.count(id)!=1: return false
	return true

# Одно совпадение достаточно и для колоды, и для одного применения эффекта.
static func matches(ids,allowed):
	for id in ids:
		if id in allowed: return true
	return false
