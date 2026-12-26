extends SceneTree

const Fixture=preload("res://tests/fixture.gd")
const Game=preload("res://core/match/match_state.gd")
const Rows=preload("res://ui/cards/effect_rows.gd")
const C=Game.Catalog
var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("Being A DIK ",get_stack())

# Раунд 8, у обеих сторон на скамейке Лили 2/3 и Дерек 1/3.
func fresh(cards,deck=[]):
	var g=Game.new()
	Fixture.round_six(g)
	g.mana=[10,10]
	g.hand=cards.duplicate()
	g.decks[0]=deck.duplicate()
	return g

func cast(g):
	check(g.play(g.hand.find(C.BEING_A_DIK)) and g.confirm_spells(0))
	check(g.skip_response(1) and g.resolve_next())

func stats(unit): return [unit.power,unit.life]

func everywhere():
	var data=C.lookup(C.BEING_A_DIK)
	check(data.energy==8 and data.speed=="Медленное" and data.factions==["diks"] and data.rarity=="Легендарная")
	check(C.related_ids(C.BEING_A_DIK)==[C.BEING_A_DIK,C.TREMOLO,C.DEREK])

	var g=fresh([C.NICK,C.BEING_A_DIK,C.MAYA,C.TRIAD,C.JAW_PUNCH],[C.SNOW,C.DEREK,C.TOMMY,C.TREMOLO,C.LILY,C.DEREK])
	check(g.play(1))
	var expected=g.forecast()
	# Прогноз не меняет ни бойцов, ни руку, ни колоду.
	check(stats(g.group(0)[1])==[1,3] and g.hand_stats(0)==null and !g.deck_grants[0] and g.decks[0].size()==6)
	check(g.confirm_spells(0) and g.skip_response(1) and g.resolve_next())
	check(expected.units.map(stats)==g.units.map(stats))
	# Поле: только свои ДИКи.
	check(g.units.map(stats)==[[2,3],[3,5],[2,3],[1,3]])
	# Рука: Ник и Триада усилены, Майя и заклинание нет. Тремоло и Дерек пришли усиленными.
	check(g.hand==[C.NICK,C.MAYA,C.TRIAD,C.JAW_PUNCH,C.TREMOLO,C.DEREK])
	check(range(6).map(func(i): return g.hand_stats(i))==[Vector2i(5,4),null,Vector2i(8,8),null,Vector2i(5,5),Vector2i(3,5)])
	check(g.hand_stats(4,0,C.CHICK)==Vector2i(4,6))
	# Вытянут первый Дерек сверху, порядок остальных карт прежний.
	check(g.decks[0]==[C.SNOW,C.TOMMY,C.LILY,C.DEREK] and g.priority==1)
	# Соперник ничего не получил.
	check(!g.deck_grants[1] and range(g.enemy_hand.size()).all(func(i): return g.hand_stats(i,1)==null))

	# Обычный добор из колоды тоже приносит усиленные карты.
	for i in 3: g.deal(0)
	check(range(6,9).map(func(i): return g.hand_stats(i))==[null,Vector2i(5,6),null])

# Колода откликается, только когда в ней есть бойцы ДИКов.
func deck_signal():
	for deck in [[C.SNOW,C.MAYA],[C.SNOW,C.NICK]]:
		var g=fresh([C.BEING_A_DIK],deck)
		var seen=[]
		g.deck_strengthened.connect(func(source,grant): seen.append([source.side,grant.power,grant.health]))
		cast(g)
		check(seen==([[0,2,2]] if C.NICK in deck else []))

func playing():
	var g=fresh([C.MAYA,C.NICK,C.BEING_A_DIK,C.TREMOLO])
	cast(g)
	g.priority=0
	g.mana[0]=10
	# Розыгрыш соседней карты сдвигает прибавки вместе с индексами.
	check(g.play(0) and stats(g.units.back())==[2,2])
	check(g.hand==[C.NICK,C.TREMOLO] and g.hand_stats(0)==Vector2i(5,4) and g.hand_stats(1)==Vector2i(5,5))
	g.priority=0
	check(g.play(0))
	var nick=g.units.back()
	check(stats(nick)==[5,4])
	g.priority=0
	# Прибавка переходит на выбранную форму.
	g.units=g.units.filter(func(u): return u.side or is_same(u,nick))
	check(g.play(0,null,0,C.DIK))
	var tremolo=g.units.back()
	check(tremolo.card_id==C.DIK and stats(tremolo)==[6,4])
	var rows=Rows.build(tremolo)
	check(rows.size()==1 and rows[0].source=="Being A DIK" and rows[0].text=="+2|+2")

	# Прибавка постоянная: переживает смену раунда.
	g.decks[0]=[C.SNOW]
	g.priority=0
	check(g.pass_turn(0) and g.pass_turn(1))
	check(stats(nick)==[5,4] and stats(tremolo)==[6,4])
	# Безмолвие снимает её, возврат в руку тоже.
	g.Abilities.silence(g,null,nick)
	check(stats(nick)==[3,2])
	check(g.recall(tremolo) and g.hand.back()==C.TREMOLO and g.hand_stats(g.hand.size()-1)==null)

	# Второе применение складывается с первым.
	g=fresh([C.BEING_A_DIK,C.NICK,C.BEING_A_DIK],[C.TOMMY])
	for i in 2:
		g.mana[0]=10
		g.priority=0
		cast(g)
	g.deal(0)
	check(g.hand_stats(0)==Vector2i(7,6) and g.hand_stats(1)==Vector2i(7,8) and stats(g.group(0)[1])==[5,7])

	# Созданные позже бойцы не усилены: Гостей на момент применения ещё не было.
	check(stats(g.spawn(0,C.GUESTS))==[1,1])
	# Новая партия начинается без прибавок.
	g.clear_match(0)
	check(g.hand_grants==[[],[]] and g.deck_grants==[[],[]])

func limits():
	# Пустое поле и отсутствие Тремоло с Дереком розыгрышу не мешают, партия не проиграна.
	var g=fresh([C.BEING_A_DIK])
	g.units=[]
	cast(g)
	check(!g.ending and g.hand.is_empty())
	# В полной руке хватает места только для Тремоло: его освободило само заклинание.
	var full=[C.BEING_A_DIK]
	for i in 9: full.append(C.LILY)
	g=fresh(full,[C.DEREK,C.TREMOLO])
	cast(g)
	check(g.hand.size()==10 and g.hand.back()==C.TREMOLO and g.hand_stats(9)==Vector2i(5,5) and !g.decks[0])
	# Сторона соперника работает так же.
	g=fresh([])
	g.enemy_hand=[C.NICK,C.BEING_A_DIK]
	g.decks[1]=[C.TREMOLO]
	g.priority=1
	check(g.play(1,null,1) and g.confirm_spells(1) and g.skip_response(0) and g.resolve_next())
	check(g.enemy_hand==[C.NICK,C.TREMOLO] and g.hand_stats(0,1)==Vector2i(5,4) and g.hand_stats(1,1)==Vector2i(5,5))
	check(stats(g.group(1)[1])==[3,5] and stats(g.group(0)[1])==[1,3])

func interface():
	Engine.time_scale=2
	var table=load("res://table.tscn").instantiate()
	root.add_child(table)
	Fixture.start(table)
	table.set_process_input(false)
	var field=table.field
	var g=field.game
	var fx=field.flights
	field.auto_pass=false
	field.pointer=Vector2(-500,-500)
	g.mana[0]=10
	g.hand[0]=C.BEING_A_DIK
	field.hand[0].setup(C.BEING_A_DIK)
	g.hand[1]=C.NICK
	field.hand[1].setup(C.NICK)
	g.enemy_hand.clear()
	var before=g.hand.size()
	var heard=[]
	field.sounds.played.connect(func(kind): heard.append(kind))
	await create_timer(.6).timeout
	field.spells.select_card(0)
	check(g.pending.size()==1 and field.spells.selected<0)
	field.confirm()
	var waiting=0
	for i in 900:
		await process_frame
		waiting=maxi(waiting,fx.fetches.filter(func(f): return f.wait>0).size())
		# Пока карты летят, следующее действие не начинается.
		if fx.fetches: check(field.busy)
		elif waiting: break
	check(waiting==2)
	# Один звук в момент запуска искр, затем свой у каждой вытянутой карты.
	check(heard==["being_a_dik","draw_player","draw_player"])
	check(absf(field.sounds.BEING_A_DIK.get_length()-field.deck_boost.LIFE)<.05)
	for i in 60:
		if !field.busy: break
		await process_frame
	check(!field.busy and field.hand.size()==g.hand.size() and g.hand.size()==before+1)
	check(g.hand.slice(-2)==[C.TREMOLO,C.DEREK])
	for i in g.hand.size(): check(field.hand[i].current==g.hand_stats(i) and field.hand[i].visible)
	check(field.hand[0].current==Vector2i(5,4))
	# Увеличенная карта из руки показывает те же числа, связанные карты остаются обычными.
	field.inspect.emit(C.NICK,field.hand[0].current,field.hand[0].grants)
	check(table.fan.cards[0].current==Vector2i(5,4) and table.fan.cards[1].current==null)
	# Слева стоит блок с источником прибавки, на полной иллюстрации его нет.
	check(table.effects.visible and table.effects.rows.map(func(r): return [r.source,r.text,r.count])==[["Being A DIK","+2|+2",1]])
	table.show_art()
	await process_frame
	check(!table.effects.visible)
	table.close_viewer()
	await process_frame
	check(table.effects.visible)
	table.close_viewer()
	check(!table.effects.visible)
	# Майя не ДИК: ни прибавки, ни блока. Две прибавки объединяются.
	var maya=g.hand.find(C.MAYA)
	field.inspect.emit(C.MAYA,field.hand[maya].current,field.hand[maya].grants)
	check(!table.effects.visible)
	table.close_viewer()
	check(Rows.from_grants(field.hand[0].grants+field.hand[0].grants)[0].count==2)
	# Выбор пути показывает формы уже усиленными.
	var slot=g.hand.size()-2
	field.choice.open(slot,null,0,C.PATHS)
	check(field.choice.cards.map(func(c): return c.current)==[Vector2i(4,6),Vector2i(5,5),Vector2i(6,4)])
	check(field.choice.cards.all(func(c): return c.grants.size()==1))

func _initialize(): call_deferred("run")

func run():
	everywhere()
	deck_signal()
	playing()
	limits()
	await interface()
	if !failed: print("PASS being_a_dik")
	quit(int(failed))
