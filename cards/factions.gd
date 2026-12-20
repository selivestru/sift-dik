extends RefCounted

# Ключи совпадают с именами файлов. В картах и колодах храним только ключи.
const NAMES = {
	"diks":"ДИКи", "jocks":"Качки", "hots":"СЕКСи", "nerds":"Ботаны",
	"purple_rose":"Пурпурная роза", "snobs":"Снобы", "br":"B&R",
	"dorm":"Общажные", "feminists":"Феменистки", "others":"Другие"
}
static var icons={}

static func icon(id):
	if !icons.has(id):
		icons[id]=load("res://art/factions/"+id+".webp")
	return icons[id]

static func valid(ids,limit=2):
	return ids.size()>=1 and ids.size()<=limit and NAMES.has(ids[0]) \
		and (ids.size()==1 or (ids[0]!=ids[1] and NAMES.has(ids[1])))

# Одно совпадение достаточно и для колоды, и для одного применения эффекта.
static func matches(ids,allowed):
	for id in ids:
		if id in allowed: return true
	return false
