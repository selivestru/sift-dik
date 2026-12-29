extends SceneTree

const Game=preload("res://core/match/match_state.gd")
const C=Game.Catalog
const Fixture=preload("res://tests/fixture.gd")
const Rows=preload("res://ui/cards/effect_rows.gd")
var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("Квинн ",get_stack())

func fresh():
	var g=Game.new()
	Fixture.round_six(g)
	g.units=[]
	g.hand=[]
	g.enemy_hand=[]
	g.hand_grants=[[],[]]
	g.mana=[10,10]
	g.reserve=[0,0]
	return g

func advance(g):
	check(g.pass_turn(g.priority))
	check(g.pass_turn(g.priority))

func prices(g,side=0):
	return range((g.enemy_hand if side else g.hand).size()).map(func(i): return g.hand_data(i,side).energy)

func fleeting():
	var g=fresh()
	g.spawn(0,C.QUINN)
	g.spawn(1,C.QUINN)
	check(g.hand.is_empty())
	g.decks=[[C.DEREK,C.FOR_TWO,C.LILY],[C.DEREK,C.LILY,C.LILY]]
	advance(g)
	# Карта создаётся после добора у обеих сторон.
	check(g.hand==[C.DEREK,C.FOR_TWO] and g.enemy_hand==[C.DEREK,C.FOR_TWO])
	check(Rows.from_grants(g.grants_at(1))==[{"source":"Квинн","text":"Мимолётность","skills":["Мимолётность"],"count":1,"turns":0}])
	# Прежняя мимолётная исчезла, такая же карта из колоды остаётся.
	advance(g)
	check(g.hand==[C.DEREK,C.FOR_TWO,C.FOR_TWO] and g.grants_at(1).is_empty() and !g.grants_at(2).is_empty())
	check(g.enemy_hand==[C.DEREK,C.LILY,C.FOR_TWO] and g.expired==[1,1])
	# Место освобождается до добора, но при полной руке созданная карта сгорает.
	g.hand=[]
	g.hand_grants[0]=[]
	for i in 9: g.add_to_hand(0,C.DEREK,"draw")
	g.create_card(0,C.FOR_TWO,g.units[0],true)
	check(g.hand.size()==10)
	advance(g)
	check(g.hand.size()==10 and g.hand.back()==C.LILY)
	# Безмолвие отключает создание.
	g=fresh()
	var quinn=g.spawn(0,C.QUINN)
	g.Abilities.silence(g,null,quinn)
	g.decks=[[C.DEREK],[C.DEREK]]
	advance(g)
	check(g.hand==[C.DEREK])

# Одна или две Квинн бьют Репутацию соперника стороны payer.
func strike(g,payer,count=1):
	for i in count: g.damage_reputation(payer,0)
	var quinns=[]
	for i in count: quinns.append(g.spawn(1-payer,C.QUINN))
	for unit in quinns: g.Combat.impact(g,unit,null,false)

func surcharge():
	# Полный бой: удорожание получает соперник и ждёт первой его карты.
	var g=fresh()
	var quinn=g.spawn(0,C.QUINN)
	g.enemy_hand=[C.JAMIE,C.DEREK]
	check(g.enter_combat(quinn) and g.declare_attack(0) and g.confirm_blocks(1))
	for pair in g.prepare_combat(): g.hit(pair[0],pair[1])
	g.finish_combat()
	check(g.hp[1]==18 and prices(g,1)==[3,5] and g.surcharge_sum(0)==0)
	advance(g)
	check(prices(g,1).slice(0,2)==[3,5])
	g.priority=1
	var mana=g.mana[1]
	check(g.play(0,null,1) and g.mana[1]==mana-3 and prices(g,1)[0]==3 and g.surcharges[1].is_empty())
	# Заблокированный удар и Безмолвие ничего не дают.
	g=fresh()
	quinn=g.spawn(0,C.QUINN)
	var lily=g.spawn(1,C.LILY)
	check(g.enter_combat(quinn) and g.declare_attack(0) and g.enter_combat(lily,0) and g.confirm_blocks(1) and g.skip_response(0))
	for pair in g.prepare_combat(): g.hit(pair[0],pair[1])
	check(g.surcharge_sum(1)==0)
	g=fresh()
	quinn=g.spawn(1,C.QUINN)
	g.Abilities.silence(g,null,quinn)
	g.Combat.impact(g,quinn,null,false)
	check(g.surcharge_sum(0)==0)
	# Два удара складываются. Добранная карта тоже дороже.
	g=fresh()
	strike(g,0,2)
	g.decks[0]=[C.JAMIE]
	g.hand=[C.DEREK]
	g.deal(0)
	check(prices(g)==[7,5])
	check(Rows.from_grants(g.shown_grants(0))[0].text=="Стоимость +2" and Rows.from_grants(g.shown_grants(0))[0].count==2)
	g.mana=[6,10]
	check(!g.can_play(g.hand_data(0)) and g.can_play(g.hand_data(1)))

func queue():
	# Удорожание держит первая подготовленная карта, отмена передаёт его следующей.
	var g=fresh()
	var units=[g.spawn(0,C.MAYA),g.spawn(0,C.DEREK)]
	strike(g,0)
	g.hand=[C.LEMON,C.LEMON,C.WATERING]
	check(prices(g)==[4,4,3])
	check(g.play(0,units[0]) and prices(g)==[4,2,3] and g.mana[0]==6)
	check(g.play(1,units[1]) and g.mana[0]==4)
	check(g.pending.map(func(e): return e.energy)==[4,2])
	check(g.cancel_spell(0) and g.mana[0]==6 and g.pending[0].energy==4 and prices(g)[1]==4)
	# Взрывное срабатывает раньше и забирает удорожание, даже если свободна только обычная цена.
	g.mana[0]=1
	check(g.can_play(g.hand_data(2)) and g.play(2,units[0]))
	check(g.mana[0]==0 and g.pending[0].energy==2 and g.surcharges[0].is_empty() and prices(g)==[2,2])
	check(!g.pending[0].grants.any(func(grant): return grant.has("surcharge")))
	check(g.cancel_spell(0) and g.mana[0]==2)
	# Подтверждение снимает удорожание.
	g=fresh()
	units=[g.spawn(0,C.MAYA)]
	strike(g,0)
	g.hand=[C.LEMON,C.LEMON]
	check(g.play(0,units[0]) and g.confirm_spells(0) and prices(g)==[2] and g.mana[0]==6)

func for_two():
	var g=fresh()
	var maya=g.spawn(0,C.MAYA)
	var jamie=g.spawn(0,C.JAMIE)
	var triad=g.spawn(0,C.TRIAD)
	var foe=g.spawn(1,C.MAYA)
	triad.barrier=true
	g.hand=[C.FOR_TWO,C.FOR_TWO]
	check(!g.play(0,[maya]) and !g.play(0,[maya,maya]) and !g.play(0,[maya,foe]))
	check(g.play(0,[maya,jamie]) and g.play(1,[triad,maya]))
	var expected=g.forecast()
	check(g.confirm_spells(0) and g.skip_response(1))
	while g.stack: check(g.resolve_next())
	# Погибший прибавки не получает, поглощённый Щитом урон не мешает.
	check(!g.units.has(jamie) and [triad.power,triad.life]==[8,6] and expected.units[2].power==8)
	check(!g.units.has(maya) and expected.units[0].life==0)

# Цены на картах, исчезновение и создание мимолётной карты на экране.
func shown():
	var table=load("res://table.tscn").instantiate()
	table.menu.library.path="user://test_quinn_%d.cfg" % OS.get_process_id()
	table.menu.audio_path=table.menu.library.path+".audio"
	root.add_child(table)
	Fixture.start(table)
	var f=table.field
	var g=f.game
	Engine.time_scale=4
	while g.hand.size()>3: g.remove_card(0,0)
	g.units=[]
	var quinns=[g.spawn(0,C.QUINN),g.spawn(0,C.QUINN)]
	for round_number in 2:
		f.pass_side(g.priority)
		f.pass_side(g.priority)
		check(f.intro!=null and f.hand.size()==g.hand.size())
		check(f.intro.hands[0]==g.hand.size()-3)
		check(f.fading_cards.size()==(2 if round_number else 0))
		for i in 600:
			await process_frame
			if !f.intro and !f.flights.fetches and !f.busy: break
			if !f.intro and g.priority==1: g.priority=0
		check(!f.intro and !f.flights.fetches)
		check(f.hand.map(func(c): return c.card_id)==g.hand and f.hand.slice(-2).all(func(c): return c.fleeting() and c.visible))
		check(!f.hand[-3].fleeting())
		g.priority=g.round_owner
	check(f.fading_cards.is_empty())
	var card=f.hand.back()
	# Два знака в одном ряду: скорость и Мимолётность. Ряд стоит по центру карты.
	check(card.skill_tip(card.fleeting_rect().get_center())==["Мимолётность"] and card.skill_tip(card.speed_rect.get_center())==[])
	check(is_equal_approx(card.speed_rect.position.x,-card.fleeting_rect().end.x) and is_equal_approx(card.speed_rect.size.x,card.SKILL_HEIGHT))
	check(f.hand[-3].skill_keys().count("Мимолётность")==0)
	# Призраком выглядит только мимолётная карта, рубашка остаётся обычной.
	check(card.material==card.ghost and card.veil.visible and f.hand[-3].ghost==null and f.hand[-3].material==null)
	card.face_down=true
	check(card.material==null and !card.veil.visible)
	card.face_down=false
	check(card.material==card.ghost and card.veil.visible)
	check(card.price_tint()==card.WHITE and card.data.energy==2)
	# Колода той стороны, что заплатит, вспыхивает один раз.
	g.add_surcharge(0,2,quinns[0])
	check(f.deck_boost.active.size()==1 and f.deck_boost.active[0].side==0)
	await process_frame
	check(card.data.energy==4 and card.price_tint()==card.LOWERED and card.fleeting())
	for i in 200:
		if f.deck_boost.active.is_empty(): break
		await process_frame
	check(f.deck_boost.active.is_empty() and card.data.energy==4)
	g.surcharges[0]=[]
	await process_frame
	check(card.data.energy==2 and card.price_tint()==card.WHITE)
	Engine.time_scale=1
	table.queue_free()
	await process_frame

func run():
	fleeting()
	surcharge()
	queue()
	for_two()
	await shown()
	if !failed: print("PASS quinn")
	quit(int(failed))

func _initialize():
	check(C.related_ids(C.QUINN)==[C.QUINN,C.FOR_TWO] and C.related_ids(C.FOR_TWO)==[C.FOR_TWO,C.QUINN])
	run.call_deferred()
