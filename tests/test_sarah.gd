extends SceneTree

const Game=preload("res://core/match/match_state.gd")
const C=Game.Catalog
const Fixture=preload("res://tests/fixture.gd")
const Opponent=preload("res://core/match/opponent.gd")
const Rows=preload("res://ui/cards/effect_rows.gd")
var table
var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("Сара ",get_stack())

func fresh():
	var g=Game.new()
	Fixture.round_six(g)
	g.units=[]
	g.hand=[]
	g.enemy_hand=[]
	g.hand_grants=[[],[]]
	g.mana=[10,5]
	g.reserve=[0,0]
	g.hp=[10,10]
	return g

func advance(g):
	check(g.pass_turn(g.priority) and g.pass_turn(g.priority))

# Сторона side играет «Сделку» на бойца, противник отвечает.
func deal(g,unit,accepted,side=0):
	g.priority=side
	var cards=g.enemy_hand if side else g.hand
	g.add_to_hand(side,C.DEAL,"create")
	check(g.play(cards.size()-1,unit,side) and g.confirm_spells(side) and g.skip_response(1-side))
	var entry=g.stack.back()
	# Без ответа противника очередь стоит.
	check(g.awaiting_offer(entry) and !g.resolve_next() and g.stack.size()==1)
	check(g.answer_offer(entry,accepted) and !g.answer_offer(entry,accepted) and g.resolve_next())

func sarah():
	for side in 2:
		var g=fresh()
		g.mana=[10,10]
		g.priority=side
		var cards=g.enemy_hand if side else g.hand
		# Созданная карта помещается: сыгранная Сара уже освободила место в полной руке.
		for i in 10: g.add_to_hand(side,C.SARAH,"draw")
		check(g.play(0,null,side) and cards.size()==10 and cards.back()==C.DEAL)
		var unit=g.units[0]
		check([unit.power,unit.life]==[2,2] and g.Abilities.has_skill(unit,"Изворотливость"))
		cards.clear()
		g.hand_grants[side]=[]
		g.Combat.impact(g,unit,null,false)
		check(cards==[C.DEAL] and g.hp[1-side]==8)
		# Прямой призыв тоже создаёт карту, Безмолвие отключает способности.
		var second=g.spawn(side,C.SARAH)
		check(cards.size()==2)
		g.Abilities.silence(g,null,second)
		var foe=g.spawn(1-side,C.DEREK)
		deal(g,foe,true,side)
		check([unit.power,unit.life]==[3,3] and [second.power,second.life]==[2,2])
		advance(g)
		check([unit.power,unit.life]==[3,3])

func accept():
	var g=fresh()
	var foe=g.spawn(1,C.TRIAD)
	var other=g.spawn(1,C.LILY)
	foe.life=4
	g.Abilities.boost(g,null,foe,1,1,true)
	deal(g,foe,true)
	# Раны и постоянные прибавки остаются, ни призыва, ни лечения нет.
	check(foe.side==0 and foe.home==1 and foe.power==7 and foe.life==5 and !foe.stunned)
	check(g.mana==[7,8] and g.hp==[10,10] and g.can_act(1))
	check(Rows.build(foe).any(func(r): return r.source=="Сделка" and r.text=="Переманивание до конца раунда"))
	# Безмолвие не возвращает бойца раньше срока.
	g.Abilities.silence(g,null,foe)
	check(foe.side==0 and foe.effects.size()==2)
	# Переманенный атакует за новую сторону.
	check(g.pass_turn(1) and g.enter_combat(foe) and g.declare_attack(0) and g.confirm_blocks(1))
	for pair in g.prepare_combat(): g.hit(pair[0],pair[1])
	g.finish_combat()
	check(g.hp==[10,4])
	advance(g)
	check(foe.side==1 and !foe.has("home") and foe.life==5 and g.group(1)==[other,foe] and g.group(0).is_empty())
	check(!foe.effects.any(func(e): return e.get("stolen",false)))

	# Погибший у новой стороны не возвращается, его способность работает на неё.
	g=fresh()
	foe=g.spawn(1,C.NICK)
	deal(g,foe,true)
	g.Abilities.damage(foe,5,g)
	g.units=[]
	g.Abilities.on_death(g,foe)
	check(g.hand==[C.SECRETS] and g.enemy_hand.is_empty())
	# Встречная сделка возвращает бойца хозяину насовсем.
	g=fresh()
	foe=g.spawn(1,C.DEREK)
	deal(g,foe,true)
	deal(g,foe,true,1)
	check(foe.side==1 and !foe.has("home") and foe.effects.is_empty())
	advance(g)
	check(foe.side==1 and g.units==[foe])

func refuse():
	for side in 2:
		var g=fresh()
		var foe=g.spawn(1-side,C.DEREK)
		var mana=g.mana[1-side]
		deal(g,foe,false,side)
		check(foe.side==1-side and foe.stunned and g.hp[side]==13 and g.hp[1-side]==10 and g.mana[1-side]==mana)

func room():
	# У игрока шесть бойцов: переманенный исчезает без гибели, Сара всё равно растёт.
	var g=fresh()
	var unit=g.spawn(0,C.SARAH)
	for i in 5: g.spawn(0,C.DEREK)
	var foe=g.spawn(1,C.NICK)
	var gone=[]
	g.turned_away.connect(func(u): gone.append(u))
	g.enemy_hand=[]
	deal(g,foe,true)
	check(gone.size()==1 and is_same(gone[0],foe) and g.units.size()==6 and unit.power==3)
	check(g.enemy_hand.is_empty() and !g.hand.has(C.SECRETS) and g.mana[1]==8)
	# Хозяин заполнил скамейку: вернуться некуда.
	g=fresh()
	foe=g.spawn(1,C.NICK)
	deal(g,foe,true)
	for i in 6: g.spawn(1,C.DEREK)
	g.turned_away.connect(func(u): gone.append(u))
	advance(g)
	check(gone.size()==2 and is_same(gone[1],foe) and g.units.size()==6 and !g.enemy_hand.has(C.SECRETS))
	# Встречный обмен на полных скамейках никого не вытесняет.
	g=fresh()
	for side in 2:
		for i in 6: g.spawn(side,C.DEREK)
	var mine=g.group(0)[0]
	var theirs=g.group(1)[0]
	for pair in [[mine,1],[theirs,0]]:
		pair[0].home=pair[0].side
		pair[0].side=pair[1]
	advance(g)
	check(g.group(0).size()==6 and g.group(1).size()==6 and mine.side==0 and theirs.side==1)

func queue():
	# Прогноз не угадывает ответ и не трогает партию.
	var g=fresh()
	var foe=g.spawn(1,C.DEREK)
	var ally=g.spawn(0,C.DEREK)
	g.hand=[C.DEAL]
	check(!g.play(0,ally) and g.play(0,foe))
	var sim=g.forecast()
	check(sim.units[0].uncertain and sim.units[0].side==1 and sim.hp==[10,10] and !foe.has("uncertain"))
	check(g.confirm_spells(0) and g.skip_response(1))
	# Цель исчезла: не спрашиваем и не лечим.
	g.units=[ally]
	check(!g.awaiting_offer(g.stack.back()) and g.resolve_next() and g.hp==[10,10])

func opponent():
	var g=fresh()
	var foe=g.spawn(1,C.DEREK)
	var entry={"kind":C.DEAL,"side":0,"targets":[foe]}
	# Энергия открывает бойца за 6.
	g.enemy_hand=[C.RUSTY]
	check(Opponent.accepts(g,entry,false) and !Opponent.accepts(g,entry,true))
	g.enemy_hand=[C.DEREK]
	check(!Opponent.accepts(g,entry,false))
	g.enemy_hand=[]
	check(!Opponent.accepts(g,entry,false))
	# Переманенный боец добивает соперника. Защитник или потраченная атака снимают угрозу.
	g.enemy_hand=[C.RUSTY]
	g.hp[1]=1
	check(!Opponent.accepts(g,entry,false))
	g.spawn(1,C.MAYA)
	check(Opponent.accepts(g,entry,false))
	g.spawn(0,C.LILY)
	check(!Opponent.accepts(g,entry,false))
	g.attack_available=false
	check(Opponent.accepts(g,entry,false) and Opponent.deal_target(g)==null)
	g.attack_available=true
	check(Opponent.deal_target(g).card_id==C.LILY)

func click(p):
	for down in [true,false]:
		var e=InputEventMouseButton.new()
		e.position=table.to_global(p)
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=down
		table._input(e)

func settled(f):
	for i in 900:
		await process_frame
		if !f.busy or f.choice.visible or f.game.phase==Game.Phase.RESPONSE and !f.busy: return

func ui():
	table=load("res://table.tscn").instantiate()
	table.menu.library.path="user://test_sarah_%d.cfg" % OS.get_process_id()
	table.menu.audio_path=table.menu.library.path+".audio"
	root.add_child(table)
	Fixture.start(table)
	table.set_process_input(false)
	var f=table.field
	var g=f.game
	# Ответ соперника на сделку игрока.
	for accepted in [true,false]:
		Fixture.board(f)
		g.enemy_hand=[C.RUSTY] if accepted else []
		g.hp=[10,10]
		var foe=g.group(1)[1]
		g.stack=[{"kind":C.DEAL,"index":0,"side":0,"speed":"Медленное","targets":[foe]}]
		g.phase=g.Phase.RESOLVING
		g.initiator=0
		f.continue_exchange()
		var early=false
		var seen=false
		var hidden=false
		for i in 900:
			await process_frame
			# Карты ответа соперника ни разу не показываются лицом.
			if f.choice.visible:
				hidden=true
				if f.choice.cards.any(func(c): return !c.face_down) or f.choice.card_at(f.choice.center(0))!=null: seen=true
			if f.choice.visible and (foe.side==0 or foe.stunned): early=true
			if g.stack.is_empty() and f.spells.resolving_spell==null: break
		check(hidden and !seen and !early and !f.choice.visible and f.choice.cards.is_empty() and foe.side==(0 if accepted else 1) and foe.stunned!=accepted)
		check(g.hp[0]==(10 if accepted else 13) and g.mana[1]==(7 if accepted else 4))
		if accepted: check(foe.pos.distance_to(f.destination(foe))<30)

	# Соперник сам предлагает сделку, игрок отвечает картой.
	for answer in [0,1]:
		Fixture.board(f)
		g.hp=[10,10]
		g.enemy_hand=[C.DEAL]
		g.priority=1
		g.round_owner=1
		var best=g.Abilities.strongest_enemy(g,1)
		f.opponent_action()
		check(g.phase==g.Phase.RESPONSE and g.enemy_hand.is_empty() and is_same(g.stack[0].targets[0],best))
		await settled(f)
		check(!f.busy and g.priority==0 and !f.choice.visible)
		f.confirm()
		await settled(f)
		check(f.choice.visible and f.busy and f.choice.side==0 and f.choice.cards.map(func(c): return c.card_id)==C.ANSWERS)
		while f.choice.stage!=f.choice.Stage.CHOOSE: await process_frame
		# Промах и Esc ничего не решают.
		click(f.choice.CANCEL.get_center())
		var esc=InputEventKey.new()
		esc.keycode=KEY_ESCAPE
		esc.pressed=true
		f.handle(esc)
		check(!f.can_cancel() and f.choice.stage==f.choice.Stage.CHOOSE and best.side==0)
		click(f.choice.center(answer))
		check(f.choice.stage==f.choice.Stage.LEAVE)
		for i in 900:
			await process_frame
			if f.spells.resolving_spell==null: break
		check(best.side==(1 if answer==0 else 0) and best.stunned==(answer==1) and g.mana[0]==(9 if answer==0 else 6) and g.hp[1]==(10 if answer==0 else 13))

	# Полная скамейка: боец сгорает на месте, партия идёт дальше.
	Fixture.board(f)
	g.enemy_hand=[C.RUSTY]
	while g.group(0).size()<6: g.spawn(0,C.DEREK)
	var foe=g.group(1)[1]
	g.stack=[{"kind":C.DEAL,"index":0,"side":0,"speed":"Медленное","targets":[foe]}]
	g.phase=g.Phase.RESOLVING
	g.initiator=0
	f.continue_exchange()
	var cut=false
	for i in 900:
		await process_frame
		cut=cut or f.unit_cut.blocking()
		if g.stack.is_empty() and f.spells.resolving_spell==null: break
	check(cut and !f.unit_cut.blocking() and !g.units.has(foe) and g.group(0).size()==6)

	# В конце раунда боец сам возвращается на скамейку хозяина.
	Fixture.board(f)
	foe=g.group(1)[1]
	g.steal({"kind":C.DEAL},foe,0)
	f.busy=false
	f.pass_side(g.priority)
	f.pass_side(g.priority)
	check(f.intro!=null and foe.side==1)
	for i in 900:
		await process_frame
		if !f.intro: break
	check(!f.intro and foe.pos.distance_to(f.destination(foe))<2)

	# Сдача закрывает окно.
	Fixture.board(f)
	f.choice.open_offer({"kind":C.DEAL,"index":0,"side":1,"targets":[g.group(0)[0]]})
	f.surrender()
	check(!f.choice.visible)
	table.queue_free()
	await process_frame

func run():
	sarah()
	accept()
	refuse()
	room()
	queue()
	opponent()
	Engine.time_scale=5
	await ui()
	Engine.time_scale=1
	if !failed: print("PASS sarah")
	quit(int(failed))

func _initialize():
	check(C.related_ids(C.SARAH)==[C.SARAH,C.DEAL] and C.related_ids(C.DEAL)==[C.DEAL,C.SARAH])
	for id in C.ANSWERS: check(C.related_ids(id)==[id] and !C.collectible(id))
	run.call_deferred()
