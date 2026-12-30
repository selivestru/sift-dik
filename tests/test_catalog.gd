extends SceneTree

const C=preload("res://cards/catalog.gd")
const Decks=preload("res://cards/decks.gd")
const MatchState=preload("res://core/match/match_state.gd")
const HitStyles=preload("res://animations/hit_styles.gd")
var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("Каталог ",get_stack())

func _initialize():
	var collection=C.collection_ids()
	var spells={C.SNOW:"Взрывное",C.LOW_BLOW:"Быстрое",C.TOGETHER:"Медленное",C.LICE:"Медленное",C.SECRETS:"Медленное",C.JAW_PUNCH:"Быстрое",C.WALK:"Взрывное",C.BEING_A_DIK:"Медленное",C.WATERING:"Взрывное",C.LEMON:"Быстрое",C.DEFEND:"Взрывное",C.PLAN_B:"Быстрое",C.BREAKFAST:"Медленное",C.DRAW:"Медленное",C.HELP_BRO:"Взрывное",C.COIN:"Медленное",C.BARRAGE:"Быстрое",C.FOR_TWO:"Быстрое",C.DEAL:"Медленное",C.STANLEY_CALL:"Быстрое",C.WHO_FIRST:"Медленное"}
	var expected=[C.LILY,C.SNOW,C.TREMOLO,C.DEREK,C.MAYA,C.TOGETHER,C.JOSY,C.TRIAD,C.LOW_BLOW,C.ARIET,C.LICE,C.NICK,C.SECRETS,C.TOMMY,C.JAW_PUNCH,C.WALK,C.BEING_A_DIK,C.JAMIE,C.WATERING,C.LEMON,C.JACOB,C.DEFEND,C.RUSTY,C.PLAN_B,C.JOHN_BOY,C.ELENA,C.BREAKFAST,C.DRAW,C.LEON,C.HELP_BRO,C.COIN,C.SAGE,C.BARRAGE,C.QUINN,C.FOR_TWO,C.SARAH,C.DEAL,C.STANLEY,C.STANLEY_CALL,C.CALEB,C.WHO_FIRST]
	check(collection.size()==expected.size() and expected.all(func(id): return id in collection))
	check(collection.filter(func(id): return C.lookup(id).has("speed")).size()==spells.size())
	var snow_ids=[]
	for retired in [2,3]:
		check(!C._cards.has(retired) and !Decks.new().valid([retired]))
	for id in C._cards:
		var data=C.lookup(id)
		if data.name=="Кинуть снежком" or data.art=="snow": snow_ids.append(id)
		var guest=id in [C.GUESTS,C.GUESTS_ALT]
		check(id in collection or id in C.PATHS or id in C.COIN_SIDES or id in C.ANSWERS or guest)
		check(C.valid_factions(data))
		for related in C.related_ids(id): check(C._cards.has(related))
		# Гостей нет в списках колод, поэтому полоска им не нужна.
		for suffix in ["","_short"] if guest else ["","_short","_sidebar"]:
			check(ResourceLoader.exists("res://art/"+data.art+suffix+".webp"))
	check(snow_ids==[C.SNOW])
	# Урон и Безмолвие летят только своим снарядом, общего запасного нет.
	for id in C._cards:
		var data=C.lookup(id)
		if data.has("target_damage") or data.has("silence"): check(HitStyles.PACE.has(data.get("hit_style","")))
	for id in [C.LOW_BLOW,C.SNOW]: check(C.related_ids(id)==[id])
	for id in spells:
		check(id in collection and C.lookup(id).speed==spells[id])
	check(C.lookup(C.SNOW).energy==1 and C.lookup(C.SNOW).target_damage==1)
	check(!C.lookup(C.SNOW).has("power_bonus") and C.lookup(C.SNOW).factions==["jocks"])
	check(C.lookup(C.LOW_BLOW).energy==3 and C.lookup(C.LOW_BLOW).target_damage==2 and C.lookup(C.LOW_BLOW).stun)
	var g=MatchState.new()
	g.reset(false,0)
	for side in 2:
		var deck=Decks.starter(side)
		check(deck.cards.size()==40 and deck.cards.all(func(id): return id in collection))
		# Обе колоды собраны по обычным правилам: не больше трёх копий.
		check(Decks.within_copies(deck.cards) and Decks.new().playable(deck))
		check(C.deck_matches_factions(deck.cards,deck.factions))
		var hand=g.enemy_hand if side else g.hand
		check(hand+g.decks[side]==deck.cards)
	if !failed: print("PASS catalog")
	quit(int(failed))
