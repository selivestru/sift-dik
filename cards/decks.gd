extends RefCounted

const C=preload("res://cards/catalog.gd")
const SIZE=40
const COPIES=3
const PATH="user://siftdik_decks.cfg"
var path=PATH
var items=[]
# Пока все основные карты открыты. Значение 0 означает закрытую карту.
var inventory={}
var load_failed=false

# У игрока все карты коллекции примерно поровну: по две или три копии. Новую карту добавляйте
# вместо лишней копии. Первые карты без перемешивания используют тесты, их порядок не меняйте.
static func player_starter():
	return [
		C.LILY,C.SNOW,C.DEREK,C.LOW_BLOW,C.TREMOLO,C.TOGETHER,C.DEREK,C.JOSY,
		C.DEREK,C.TRIAD,C.ARIET,C.MAYA,C.LILY,C.SNOW,C.MAYA,C.LOW_BLOW,
		C.TREMOLO,C.TOGETHER,C.NICK,C.SNOW,C.TOMMY,C.JAW_PUNCH,C.JOSY,C.LICE,
		C.LILY,C.ARIET,C.MAYA,C.SECRETS,C.TREMOLO,C.NICK,C.TOMMY,C.JAW_PUNCH,
		C.ARIET,C.JOSY,C.NICK,C.SECRETS,C.TOMMY,C.JAW_PUNCH,C.LICE,C.TRIAD]

# Временная колода соперника превышает лимит повторов. В редактор обе колоды не попадают.
static func starter(side=0):
	var cards=[]
	if side==0: cards=player_starter()
	else:
		var pattern=[C.DEREK,C.SNOW,C.DEREK,C.LOW_BLOW,C.DEREK,C.TOGETHER]
		for i in SIZE: cards.append(pattern[i%pattern.size()])
		for i in [0,12,24]: cards[i]=C.LILY
		for i in [4,16,28]: cards[i]=C.TREMOLO
	return {"name":"Тестовая колода","cards":cards,"factions":["diks","hots","jocks"]}

# Перебираем решения заново после каждой правки. Сначала пробуем одну фракцию, затем две и три.
static func factions(cards):
	if !cards: return []
	var ids=C.Factions.NAMES.keys()
	for id in ids:
		if C.deck_matches_factions(cards,[id]): return [id]
	for i in ids.size():
		for j in range(i+1,ids.size()):
			if C.deck_matches_factions(cards,[ids[i],ids[j]]): return [ids[i],ids[j]]
	for i in ids.size():
		for j in range(i+1,ids.size()):
			for k in range(j+1,ids.size()):
				if C.deck_matches_factions(cards,[ids[i],ids[j],ids[k]]): return [ids[i],ids[j],ids[k]]
	return []

func owned_count(id):
	return clampi(inventory.get(id,COPIES),0,COPIES)

func issue(cards,id):
	var owned=owned_count(id)
	if !owned or id not in C.collection_ids(): return "Эта карта пока недоступна"
	if cards.count(id)>=owned:
		if owned==COPIES: return "Больше трёх копий одной карты добавить нельзя"
		return "Все доступные копии этой карты уже в колоде"
	if cards.size()>=SIZE: return "В колоде уже 40 карт"
	if !factions(cards+[id]): return "Для этих карт нужно больше трёх фракций"
	return ""

func valid(cards):
	if cards.size()>SIZE: return false
	var allowed=C.collection_ids()
	for id in cards:
		if typeof(id)!=TYPE_INT or id not in allowed or cards.count(id)>owned_count(id): return false
	return cards.is_empty() or !factions(cards).is_empty()

func playable(deck):
	return deck.cards.size()==SIZE and valid(deck.cards)

func load_local():
	items=[]
	load_failed=false
	if !FileAccess.file_exists(path): return
	var cfg=ConfigFile.new()
	if cfg.load(path)!=OK:
		load_failed=true
		return
	var data=cfg.get_value("collection","decks",null)
	if data is Array:
		for deck in data:
			if !(deck is Dictionary and deck.get("name") is String and deck.get("cards") is Array and valid(deck.cards)):
				load_failed=true
				return
		items=data
	else:
		load_failed=true

func commit(next):
	if load_failed: return false
	var cfg=ConfigFile.new()
	cfg.set_value("collection","decks",next)
	if cfg.save(path+".tmp")!=OK: return false
	if DirAccess.rename_absolute(path+".tmp",path)!=OK: return false
	items=next
	return true

func store_deck(index,title,cards):
	if !valid(cards): return false
	var next=items.duplicate()
	var deck={"name":title.strip_edges() if title.strip_edges() else "Новая колода","cards":cards.duplicate()}
	if index<0: next.append(deck)
	else: next[index]=deck
	return commit(next)

func remove(index):
	var next=items.duplicate()
	next.remove_at(index)
	return commit(next)
