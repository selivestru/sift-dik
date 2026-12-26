extends SceneTree

const Fixture=preload("res://tests/fixture.gd")
const C=preload("res://cards/catalog.gd")
var failed=false
var f
var burn

func check(ok):
	if !ok:
		failed=true
		push_error("hand burn ",burn.active if burn else null," ",get_stack())

func _initialize(): call_deferred("run")

func fill(side):
	var cards=f.game.enemy_hand if side else f.game.hand
	while cards.size()<f.game.MAX_HAND: f.game.add_to_hand(side,C.SNOW,"draw")

func until(time):
	while f.intro and f.intro.elapsed<time: await process_frame
	await process_frame

func new_round():
	f.game.pass_turn(f.game.priority)
	f.pass_side(f.game.priority)

func run():
	var table=load("res://table.tscn").instantiate()
	root.add_child(table)
	Fixture.start(table)
	table.set_process_input(false)
	f=table.field
	burn=f.hand_burn
	var draw=f.card_draw
	var Intro=f.RoundIntro
	f.auto_pass=false
	Engine.time_scale=2
	await create_timer(.6).timeout

	# Начало раунда: руки обеих сторон полны.
	for side in 2: fill(side)
	f.game.decks[0][0]=C.NICK
	f.game.decks[1][0]=C.JOSY
	var decks=f.game.decks.map(func(d): return d.size())
	new_round()
	check(f.intro!=null and f.hand.size()==10 and f.game.enemy_hand.size()==10)
	check(f.game.decks.map(func(d): return d.size())==decks.map(func(n): return n-1))
	check(burn.active.map(func(b): return b.kind)==[C.NICK,C.JOSY] and burn.active.all(func(b): return b.halves.is_empty()))
	# Карта соперника всё время лежит рубашкой вверх и не открывается по ПКМ.
	await until(Intro.DRAW_START[1]+burn.IGNITE-.08)
	var foe=burn.active[1]
	check(foe.halves.size()==1 and foe.halves[0].face_down and burn.card_at(f.to_global(draw.CENTER))==null)
	check(foe.halves[0].position.distance_to(draw.CENTER)<1 and foe.has("shadow") and !draw.foe.visible)
	await until(Intro.DRAW_START[1]+burn.IGNITE+.1)
	check(foe.halves.all(func(c): return c.face_down))
	check(foe.halves.size()==2 and foe.sparks.size()==burn.SPARKS)
	# Своя карта стоит в центре, её можно открыть по ПКМ.
	await until(Intro.DRAW_START[0]+burn.IGNITE-.08)
	var own=burn.active.filter(func(b): return b.side==0)[0]
	check(!own.halves[0].face_down and own.halves[0].card_id==C.NICK)
	check(own.halves.size()==1 and own.halves[0].position.distance_to(draw.CENTER)<1)
	check(burn.card_at(f.to_global(draw.CENTER))==own.halves[0] and f.hand.all(func(c): return c.visible))
	# К моменту приземления карт обе уже сгорели.
	await until(Intro.LAND)
	check(own.halves.is_empty() and !own.has("shadow") and foe.halves.is_empty())
	while f.intro: await process_frame
	await create_timer(.6).timeout
	check(burn.active.is_empty() and burn.get_child_count()==1)
	check(f.hand.size()==10 and f.hand.all(func(c): return c.visible))

	# Добор заклинанием: первая карта занимает последнее место, вторая сгорает усиленной.
	Fixture.board(f)
	f.game.mana[0]=10
	f.game.enemy_hand.clear()
	f.game.hand[0]=C.BEING_A_DIK
	f.hand[0].setup(C.BEING_A_DIK)
	fill(0)
	await create_timer(.4).timeout
	var left=f.game.decks[0].size()
	f.spells.select_card(0)
	f.confirm()
	for i in 600:
		await process_frame
		if burn.active: break
	check(burn.active.size()==1 and burn.active[0].wait>f.flights.fetches[0].wait)
	own=burn.active[0]
	check(own.kind==C.DEREK and f.flights.leaving_deck(0)==2 and f.game.decks[0].size()==left-2)
	while own.age<burn.IGNITE-.1:
		check(f.busy)
		await process_frame
	check(own.halves[0].current==Vector2i(3,5) and f.flights.leaving_deck(0)==0)
	while own.age<burn.GONE:
		check(f.busy)
		await process_frame
	for i in 120:
		if !f.busy: break
		await process_frame
	check(!f.busy and f.hand.size()==10 and f.game.hand.back()==C.TREMOLO)

	# Созданная и возвращённая карты появляются на месте бойца и тоже сгорают.
	for side in 2:
		for event in ["create","recall"]:
			Fixture.board(f)
			fill(side)
			await create_timer(.4).timeout
			var unit=f.game.group(side)[0]
			var spot=f.unit_center(unit)
			var deck=f.game.decks[side].size()
			if event=="create": f.game.create_card(side,C.SECRETS,unit)
			else: check(f.game.recall(unit))
			check(burn.active.size()==1 and f.flights.creating() and f.flights.leaving_deck(side)==0)
			var card=burn.active[0]
			check(card.from==spot and card.kind==(C.SECRETS if event=="create" else unit.card_id))
			while card.age<burn.FIELD_GROW: await process_frame
			check(card.halves.size()==1 and card.halves[0].face_down==(side==1) and card.halves[0].position.distance_to(spot)<1)
			while card.age<card.ignite-.1: await process_frame
			check(card.halves[0].position.distance_to(draw.CENTER)<1)
			while card.age<card.ignite+burn.BURN: await process_frame
			await process_frame
			check(!f.flights.creating() and card.halves.is_empty() and f.game.decks[side].size()==deck)
			while burn.active: await process_frame

	# Карта бойца, погибшего при смене раунда, ждёт конца перехода.
	Fixture.board(f)
	fill(0)
	var dead=f.game.group(0)[0]
	f.game.create_card(0,C.SECRETS,dead)
	f.game.decks[0]=[]
	f.game.decks[0].resize(5)
	f.game.decks[0].fill(C.SNOW)
	f.game.hand.pop_back()
	f.on_remove(f.hand.size()-1)
	new_round()
	var late=burn.active.filter(func(b): return b.has("from"))[0]
	await until(Intro.LAND)
	check(late.age==0 and late.halves.is_empty())
	while f.intro: await process_frame
	check(f.busy and late.age<late.ignite)
	for i in 600:
		if !f.busy: break
		await process_frame
	check(late.age>=late.ignite+burn.BURN-.05)

	# Сдача посреди сгорания убирает карту.
	Fixture.board(f)
	Fixture.board(f)
	fill(0)
	new_round()
	await until(Intro.DRAW_START[0]+burn.IGNITE+.1)
	check(burn.active.any(func(b): return b.halves.size()==2))
	f.surrender()
	await process_frame
	check(burn.active.is_empty() and burn.get_child_count()==1)
	if !failed: print("PASS hand_burn")
	quit(int(failed))
