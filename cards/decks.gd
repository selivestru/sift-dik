extends RefCounted

const C=preload("res://cards/catalog.gd")
const Lang=C.Lang
const STARTER="Тестовая колода"
const SIZE=40
const COPIES=3
const PATH="user://siftdik_decks.cfg"
var path=PATH
var items=[]
# Пока все основные карты открыты. Значение 0 означает закрытую карту.
var inventory={}
var load_failed=false

# Составы колод меняет автор, новые карты сюда добавлять не нужно. Первые карты без перемешивания используют тесты, их порядок не меняйте.
static func player_starter():
	return [
		C.LILY,C.SNOW,C.DEREK,C.LOW_BLOW,C.TREMOLO,C.TOGETHER,C.DEREK,C.JOSY,
		C.JAMIE,C.TRIAD,C.ARIET,C.MAYA,C.LILY,C.SNOW,C.MAYA,C.LOW_BLOW,
		C.TREMOLO,C.TOGETHER,C.NICK,C.WATERING,C.TOMMY,C.JAW_PUNCH,C.JOSY,C.LICE,
		C.LEMON,C.ARIET,C.JAMIE,C.SECRETS,C.WATERING,C.NICK,C.TOMMY,C.JAW_PUNCH,
		C.BEING_A_DIK,C.LEMON,C.BEING_A_DIK,C.SECRETS,C.WALK,C.WALK,C.LICE,C.TRIAD]

# Из заклинаний соперник применяет только «Кинуть снежком» и «Удар в пах»,
# остальные добирают колоду до 40 карт. Порядок первых карт используют тесты.
static func opponent_starter():
	return [
		C.LILY,C.SNOW,C.DEREK,C.LOW_BLOW,C.TREMOLO,C.TOGETHER,C.DEREK,C.SNOW,
		C.DEREK,C.LOW_BLOW,C.NICK,C.JOSY,C.LILY,C.MAYA,C.TOMMY,C.ARIET,
		C.TREMOLO,C.JAW_PUNCH,C.NICK,C.SNOW,C.TRIAD,C.LOW_BLOW,C.JOSY,C.TOGETHER,
		C.LILY,C.MAYA,C.TOMMY,C.ARIET,C.TREMOLO,C.JAMIE,C.NICK,C.TRIAD,
		C.JOSY,C.JAMIE,C.MAYA,C.TOMMY,C.ARIET,C.JAMIE,C.TRIAD,C.SECRETS]

static func starter(side=0):
	return {"name":STARTER,"cards":opponent_starter() if side else player_starter(),
		"factions":["diks","hots","jocks"]}

# Переводим только название готовой колоды. Названия игрока остаются как есть.
static func title(deck):
	return Lang.t(deck.name) if deck.name==STARTER else deck.name

# Лимит копий одинаков для игрока и соперника.
static func within_copies(cards):
	return cards.all(func(id): return cards.count(id)<=COPIES)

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
	if !owned or id not in C.collection_ids(): return Lang.t("Эта карта пока недоступна")
	if cards.count(id)>=owned:
		if owned==COPIES: return Lang.t("Больше трёх копий одной карты добавить нельзя")
		return Lang.t("Все доступные копии этой карты уже в колоде")
	if cards.size()>=SIZE: return Lang.t("В колоде уже 40 карт")
	if !factions(cards+[id]): return Lang.t("Для этих карт нужно больше трёх фракций")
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
	if !FileAccess.file_exists(path):
		give_starter()
		return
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
		if !cfg.get_value("collection","starter_given",false): give_starter()
	else:
		load_failed=true

# Готовая колода выдаётся один раз. Дальше это обычная колода: её можно изменить или удалить.
# Отметка о выдаче записывается вместе с первым сохранением.
func give_starter():
	var deck=starter()
	items.append({"name":deck.name,"cards":deck.cards})

func commit(next):
	if load_failed: return false
	var cfg=ConfigFile.new()
	cfg.set_value("collection","decks",next)
	cfg.set_value("collection","starter_given",true)
	if cfg.save(path+".tmp")!=OK: return false
	if DirAccess.rename_absolute(path+".tmp",path)!=OK: return false
	items=next
	return true

func store_deck(index,title,cards):
	if !valid(cards): return false
	var next=items.duplicate()
	var deck={"name":title.strip_edges() if title.strip_edges() else Lang.t("Новая колода"),"cards":cards.duplicate()}
	if index<0: next.append(deck)
	else: next[index]=deck
	return commit(next)

func remove(index):
	var next=items.duplicate()
	next.remove_at(index)
	return commit(next)
