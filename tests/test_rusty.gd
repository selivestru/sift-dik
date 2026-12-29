extends SceneTree

const Fixture=preload("res://tests/fixture.gd")
const Game=preload("res://core/match/match_state.gd")
const Rows=preload("res://ui/cards/effect_rows.gd")
const C=Game.Catalog
var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("Расти ",get_stack())

# Раунд 6, на поле только перечисленные бойцы стороны side.
func fresh(ids,side=0):
	var g=Game.new()
	Fixture.round_six(g)
	g.units=[]
	g.hand=[]
	g.enemy_hand=[]
	g.hand_grants=[[],[]]
	g.mana=[10,10]
	g.reserve=[0,0]
	g.round_owner=side
	g.priority=side
	return [g,ids.map(func(id): return g.spawn(side,id))]

func costs(g,side=0):
	return range((g.enemy_hand if side else g.hand).size()).map(func(i): return g.hand_data(i,side).energy)

func powers(row): return row.map(func(u): return u.power)

func discount():
	# Бойцы и заклинания ДИКов дешевле на 1, двойная фракция подходит, минимум — 0.
	var made=fresh([C.RUSTY])
	var g=made[0]
	g.decks[0]=[C.TRIAD,C.DEFEND,C.LEMON,C.JAMIE,C.MAYA,C.LOW_BLOW]
	for i in 6: g.deal(0)
	check(costs(g)==[5,4,1,0,2,3])
	check(C.lookup(C.TRIAD).energy==6 and g.hand_stats(0)==null and g.grants_at(4).is_empty())
	# Гибель Расти скидку не отменяет, но новые карты приходят по полной цене.
	g.units=[]
	g.decks[0]=[C.TOMMY]
	g.deal(0)
	check(costs(g)==[5,4,1,0,2,3,5])
	# Оплата, проверка доступности и сдвиг индексов.
	g.mana[0]=5
	check(g.can_play(g.hand_data(0),0) and !g.can_play(C.lookup(C.TRIAD),0))
	check(g.play(0) and g.mana[0]==0 and costs(g)==[4,1,0,2,3,5])
	var triad=g.units.back()
	check([triad.power,triad.life]==[6,6] and triad.effects.is_empty())
	# Вернувшаяся в руку карта снова стоит как в каталоге.
	check(g.recall(triad) and costs(g).back()==6)

	# Двое складываются, созданные карты и карты соперника не дешевеют.
	g=fresh([C.RUSTY,C.RUSTY])[0]
	g.decks=[[C.TRIAD,C.TREMOLO],[C.TRIAD]]
	g.deal(0)
	g.draw_card(0,C.TREMOLO)
	g.deal(1)
	g.create_card(0,C.SECRETS)
	check(costs(g)==[4,1,4] and costs(g,1)==[6])
	check(Rows.from_grants(g.grants_at(0)).map(func(r): return [r.source,r.text,r.count])==[["Расти","Стоимость −1",2]])
	# Форма Тремоло оплачивается по той же цене.
	check(g.play(1,null,0,C.DIK) and g.mana[0]==9)

	# Безмолвие отключает скидку. Сторона соперника работает так же.
	made=fresh([C.RUSTY],1)
	g=made[0]
	g.decks[1]=[C.TOMMY,C.TOMMY]
	g.deal(1)
	g.Abilities.silence(g,null,made[1][0])
	g.deal(1)
	check(costs(g,1)==[4,5] and g.play(0,null,1) and g.mana[1]==6)

	# Добор в начале раунда. Прибавка и скидка живут на карте вместе.
	g=fresh([C.RUSTY])[0]
	g.decks=[[C.NICK],[C.SNOW]]
	g.deck_grants[0]=[{"kind":C.BEING_A_DIK,"faction":"diks","power":2,"health":2}]
	check(g.pass_turn(0) and g.pass_turn(1))
	check(costs(g)==[2] and g.hand_stats(0)==Vector2i(5,4))

# Заклинание со скидкой: резерв, отмена и подтверждение.
func paying():
	var g=fresh([C.RUSTY,C.NICK])[0]
	g.decks[0]=[C.JAW_PUNCH]
	g.deal(0)
	g.reserve[0]=3
	var foe=g.spawn(1,C.DEREK)
	check(g.play(0,foe) and g.reserve[0]==1 and g.mana[0]==10)
	check(g.cancel_spell(0) and g.reserve[0]==3 and costs(g)==[2])
	check(g.play(0,foe) and g.confirm_spells(0) and g.reserve[0]==1 and g.hand.is_empty())
	check(g.skip_response(1) and g.resolve_next() and foe.life==0)

func attack():
	for side in 2:
		# ДИКи по обе стороны от Расти получают +1, Майя, скамейка и сам Расти — нет.
		var made=fresh([C.NICK,C.RUSTY,C.MAYA,C.TRIAD,C.JACOB],side)
		var g=made[0]
		var row=made[1]
		for i in 4: check(g.enter_combat(row[i]))
		var expected=g.forecast()
		check(powers(row)==[3,2,2,6,3])
		check(g.declare_attack(side) and powers(row)==[4,2,2,7,3])
		check(row[0].effects[0].source==C.RUSTY and row[0].effects[0].temporary)
		check(g.confirm_blocks(1-side))
		for pair in g.prepare_combat(): g.hit(pair[0],pair[1])
		check(g.hp==expected.hp)
		g.finish_combat()
		g.decks=[[C.SNOW],[C.SNOW]]
		check(g.pass_turn(1-side) and g.pass_turn(side) and powers(row)==[3,2,2,6,3])
	# Двое усиливают друг друга.
	var made=fresh([C.RUSTY,C.RUSTY,C.NICK])
	for unit in made[1]: check(made[0].enter_combat(unit))
	check(made[0].declare_attack(0) and powers(made[1])==[3,3,5])
	# Гости усилены, только если Томми стоит левее: эффекты идут слева направо.
	for order in [[C.TOMMY,C.RUSTY],[C.RUSTY,C.TOMMY]]:
		made=fresh(order)
		for unit in made[1]: check(made[0].enter_combat(unit))
		check(made[0].declare_attack(0) and powers(made[0].units.slice(2))==([2,2] if order[0]==C.TOMMY else [1,1]))

func plan_b():
	for side in 2:
		var made=fresh([C.NICK,C.MAYA,C.TRIAD],side)
		var g=made[0]
		var row=made[1]
		g.hp=[10,10]
		var foe=g.spawn(1-side,C.NICK)
		(g.enemy_hand if side else g.hand).append(C.PLAN_B)
		check(g.play(0,null,side) and g.mana[side]==8)
		var expected=g.forecast()
		check(g.confirm_spells(side) and g.hp==[10,10])
		check(g.skip_response(1-side) and g.resolve_next())
		check(powers(row)==[5,2,8] and foe.power==3 and g.hp[side]==7 and g.hp[1-side]==10)
		check(expected.hp==g.hp and expected.units.map(func(u): return u.power)==powers(g.units))
		g.decks=[[C.SNOW],[C.SNOW]]
		check(g.pass_turn(1-side) and g.pass_turn(side) and powers(row)==[3,2,6])
	# Без ДИКов карта играется, урон остаётся.
	var g=fresh([])[0]
	g.hp=[10,10]
	g.hand=[C.PLAN_B]
	check(g.play(0) and g.confirm_spells(0) and g.skip_response(1) and g.resolve_next() and g.hp==[7,10])
	# При 3 Репутации это поражение.
	g=fresh([C.NICK])[0]
	g.hp=[3,10]
	g.hand=[C.PLAN_B]
	check(g.play(0) and g.forecast().ending=="Поражение" and !g.ending)
	check(g.confirm_spells(0) and g.skip_response(1) and g.resolve_next() and g.ending=="Поражение")

func shown():
	Engine.time_scale=2
	var table=load("res://table.tscn").instantiate()
	table.menu.library.path="user://test_rusty_%d.cfg" % OS.get_process_id()
	table.menu.audio_path=table.menu.library.path+".audio"
	root.add_child(table)
	Fixture.start(table)
	table.set_process_input(false)
	var f=table.field
	var g=f.game
	f.pointer=Vector2(-500,-500)
	g.units=[]
	g.enemy_hand.clear()
	var rusty=g.spawn(0,C.RUSTY)
	var nick=g.spawn(0,C.NICK)
	g.decks[0]=[C.TRIAD,C.PLAN_B]
	var from=g.hand.size()
	for i in 2: g.deal(0)
	check(f.hand[from].data.energy==5 and f.hand[from+1].data.energy==1 and f.hand[from].current==null)
	# Просмотр показывает ту же цену и её источник, связанные карты остаются обычными.
	f.inspect.emit(C.PLAN_B,f.hand[from+1].current,f.hand[from+1].grants)
	check(table.fan.cards[0].data.energy==1 and table.fan.cards[1].data.energy==6)
	check(table.effects.visible and table.effects.rows.map(func(r): return [r.source,r.text])==[["Расти","Стоимость −1"]])
	table.close_viewer()
	# Карта сгорает с той же ценой.
	var half=f.hand_burn.make_half({"kind":C.PLAN_B,"side":0,"grants":g.grants_at(from+1),"halves":[]},0)
	check(half.data.energy==1 and half.current==null)
	half.queue_free()
	for i in 60: await process_frame
	g.mana[0]=1
	g.reserve[0]=0
	var hp=g.hp[0]
	f.spells.select_card(from+1)
	check(g.pending.size()==1 and g.mana[0]==0 and f.spells.selected<0)
	f.confirm()
	for i in 900:
		await process_frame
		if nick.power==5 and !f.flights.active and !f.busy: break
	check(nick.power==5 and rusty.power==4 and g.hp[0]==hp-3 and !f.busy)
	table.queue_free()
	await process_frame

func _initialize(): call_deferred("run")

func run():
	check(C.related_ids(C.RUSTY)==[C.RUSTY,C.PLAN_B] and C.related_ids(C.PLAN_B)==[C.PLAN_B,C.RUSTY])
	discount()
	paying()
	attack()
	plan_b()
	await shown()
	if !failed: print("PASS rusty")
	quit(int(failed))
