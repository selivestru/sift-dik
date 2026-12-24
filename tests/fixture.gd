extends RefCounted

const C=preload("res://cards/catalog.gd")

# Для эффектов, которых ещё нет у коллекционных заклинаний.
# Данные живут только в процессе соответствующего теста.
static func spell_fixture(title,targets):
	return {"name":title,"art":"low_blow","energy":0,"factions":["hots"],"rarity":"Редкая",
		"speed":"Быстрое","targets":targets,"description":title,"quote":""}

# Закрыть стартовую замену, оставив обеим сторонам все карты, и начать первый раунд.
static func keep_hand(field):
	field.mulligan.close()
	for side in 2: field.game.mulligan(side,[])
	field.start_first_round()

static func start(table):
	table.start_match(null,false)
	board(table.field)

static func board(field):
	field.clear_board()
	round_six(field.game)
	# В проверках расстановки бот должен первым сыграть Тремоло.
	field.game.enemy_hand[0]=C.TREMOLO
	field.game.enemy_hand[4]=C.LILY
	if field.pointer.x<0:
		for u in field.game.units: u.pos=Vector2(640,132 if u.side else 668)

static func round_six(g):
	g.clear_match(0)
	g.turn=6
	g.history[0].round=6
	g.hp=[18,20]
	g.mana=[6,4]
	g.reserve=[2,1]
	var pattern=[C.DEREK,C.SNOW,C.DEREK,C.LOW_BLOW,C.DEREK,C.TOGETHER]
	for side in 2:
		var cards=[]
		for i in 40: cards.append(pattern[i%6])
		for i in [0,2,6]: cards[i]=C.LILY
		for i in [4,16,28]: cards[i]=C.TREMOLO
		if !side:
			cards[2]=C.TRIAD
			cards[20]=C.LILY
			for i in [7,14,26]: cards[i]=C.MAYA
			cards[9]=C.TOGETHER
			cards[10]=C.JOSY
			cards[11]=C.DEREK
		g.decks[side]=cards
		for i in 6: g.deal(side)
		for id in [C.LILY,C.DEREK]:
			cards.erase(id)
			g.spawn(side,id)
	g.draw_card(0,C.JOSY)
	g.draw_card(0,C.MAYA)
