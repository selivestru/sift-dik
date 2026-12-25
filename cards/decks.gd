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

# Обе временные колоды превышают лимит повторов. В редактор они не попадают.
static func starter(side=0):
	var pattern=[C.DEREK,C.SNOW,C.DEREK,C.LOW_BLOW,C.DEREK,C.TOGETHER]
	var cards=[]
	for i in SIZE: cards.append(pattern[i%pattern.size()])
	for i in [0,12,24]: cards[i]=C.LILY
	for i in [4,16,28]: cards[i]=C.TREMOLO
	if side==0:
		cards[7]=C.JOSY
		cards[9]=C.TRIAD
		for i in [11,14,26]: cards[i]=C.MAYA
		cards[17]=C.TOGETHER
		cards[23]=C.DEREK
		cards[32]=C.ARIET
		cards[38]=C.LICE
	return {"name":"Тестовая колода","cards":cards,"factions":["diks","hots","jocks"]}

# Перебираем решения заново после каждой правки. Сначала пробуем одну фракцию.
static func factions(cards):
	if !cards: return []
	var ids=C.Factions.NAMES.keys()
	for id in ids:
		if C.deck_matches_factions(cards,[id]): return [id]
	for i in ids.size():
		for j in range(i+1,ids.size()):
			if C.deck_matches_factions(cards,[ids[i],ids[j]]): return [ids[i],ids[j]]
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
	if !factions(cards+[id]): return "Для этих карт нужно больше двух фракций"
	return ""

func valid(cards,loading=false):
	if cards.size()>SIZE: return false
	var allowed=C.collection_ids()
	for id in cards:
		if typeof(id)!=TYPE_INT or id not in allowed or cards.count(id)>owned_count(id): return false
	if cards.is_empty() or factions(cards): return true
	# Сохранённая до смены фракции колода остаётся доступна для правки.
	if loading and C.SNOW in cards:
		var other_cards=cards.filter(func(id): return id!=C.SNOW)
		for id in C.Factions.NAMES:
			if C.deck_matches_factions(other_cards,["diks",id]): return true
	return false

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
			if !(deck is Dictionary and deck.get("name") is String and deck.get("cards") is Array and valid(deck.cards,true)):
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
