extends SceneTree

const Fixture=preload("res://tests/fixture.gd")
const Game=preload("res://core/match/match_state.gd")
const Opponent=preload("res://core/match/opponent.gd")
const C=Game.Catalog
var failed=false
var table
var field
var g

func check(ok):
	if !ok:
		failed=true
		push_error("Джон Бой ",get_stack())

# Раунд 6, на поле только перечисленные бойцы стороны side, в руке одна карта.
func fresh(ids,card=-1,side=0):
	var game=Game.new()
	Fixture.round_six(game)
	game.units=[]
	game.hand=[]
	game.enemy_hand=[]
	game.hand_grants=[[],[]]
	game.mana=[10,10]
	game.reserve=[0,0]
	game.round_owner=side
	game.priority=side
	if card>=0: (game.enemy_hand if side else game.hand).append(card)
	return [game,ids.map(func(id): return game.spawn(side,id))]

func lives(row): return row.map(func(u): return u.life)
func stats(unit): return [unit.power,unit.life]

func next_round(game):
	check(game.pass_turn(game.priority) and game.pass_turn(game.priority))

func john_boy():
	for side in 2:
		var made=fresh([C.TRIAD,C.DEREK,C.LILY],C.JOHN_BOY,side)
		var game=made[0]
		var row=made[1]
		var foe=game.spawn(1-side,C.TRIAD)
		foe.life=1
		row[0].life=1
		row[1].life=2
		# Постоянная и временная прибавки входят в максимум.
		game.Abilities.boost(game,null,row[1],1,2,true)
		game.Abilities.boost(game,null,row[2],0,3)
		row[2].life=1
		var healed=[]
		game.unit_restored.connect(func(_source,target,amount): healed.append([target.card_id,amount]))
		check(game.play(0,null,side))
		check(lives(row)==[6,5,6] and foe.life==1)
		check(healed==[[C.TRIAD,5],[C.DEREK,1],[C.LILY,5]])
		check(stats(game.units.back())==[1,4] and game.priority==1-side)

	# Елена любым способом усиливает обоих, каждый Джон Бой отдельно.
	var made=fresh([C.JOHN_BOY,C.JOHN_BOY])
	var game=made[0]
	var elena=game.spawn(0,C.ELENA)
	check(stats(elena)==[4,5] and made[1].all(func(u): return stats(u)==[2,5]))
	check(elena.granted_power==2 and elena.effects.size()==2 and elena.effects[0].source==C.JOHN_BOY)
	# Чужая Елена, другие бойцы и Безмолвие прибавок не дают.
	game.spawn(1,C.ELENA)
	game.spawn(0,C.MAYA)
	check(stats(made[1][0])==[2,5] and stats(game.units.back())==[2,2])
	made=fresh([C.JOHN_BOY])
	made[0].Abilities.silence(made[0],null,made[1][0])
	check(stats(made[0].spawn(0,C.ELENA))==[2,3] and stats(made[1][0])==[1,4])
	# Если Елена уже на поле, выход Джона Боя ничего не меняет.
	made=fresh([C.ELENA,C.JOHN_BOY])
	check(stats(made[1][0])==[2,3] and stats(made[1][1])==[1,4])

func regeneration():
	var made=fresh([C.JOHN_BOY,C.JOHN_BOY,C.DEREK])
	var game=made[0]
	var row=made[1]
	row[0].life=1
	row[1].life=1
	row[2].life=1
	game.Abilities.silence(game,null,row[1])
	next_round(game)
	check(lives(row)==[4,1,1])
	# Здоровый Джон Бой эффекта не показывает.
	var healed=[]
	game.unit_restored.connect(func(_source,_target,amount): healed.append(amount))
	next_round(game)
	check(!healed)
	# Временное здоровье снимается раньше, постоянное входит в максимум.
	game.Abilities.boost(game,null,row[0],0,1,true)
	game.Abilities.boost(game,null,row[0],0,3)
	row[0].life=2
	next_round(game)
	check(row[0].life==5 and healed==[3])
	# Лечение идёт в конце раунда, отложенный урон — уже в начале следующего.
	row[0].life=1
	row[0].delayed=[{"turns":1,"damage":2,"card":C.LICE}]
	next_round(game)
	check(row[0].life==3)

func elena():
	for side in 2:
		var made=fresh([C.TRIAD,C.JOHN_BOY],C.ELENA,side)
		var game=made[0]
		var row=made[1]
		var foe=game.spawn(1-side,C.DEREK)
		# Выбор обязателен, враг, двое сразу и сторона не подходят.
		for bad in [[],[foe],row,[side],[row[0].duplicate(true)]]: check(!game.play(0,null,side,-1,bad))
		row[0].life=1
		check(game.play(0,null,side,-1,[row[0]]))
		check(row[0].life==3 and !row[0].barrier and game.units.back().card_id==C.ELENA)
		# Джон Бой уже получил свою прибавку от выхода Елены.
		check(stats(row[1])==[2,5] and stats(game.units.back())==[3,4])

	# Джон Бой: лечение не выше максимума и Щит до конца раунда.
	var made=fresh([C.JOHN_BOY],C.ELENA)
	var game=made[0]
	var john=made[1][0]
	check(game.play(0,null,0,-1,[john]) and john.life==5 and john.barrier)
	next_round(game)
	check(!john.barrier)
	# Без союзников Елена просто выходит. Прямой призыв никого не лечит.
	game=fresh([],C.ELENA)[0]
	check(game.play(0) and stats(game.units.back())==[2,3])
	made=fresh([C.TRIAD])
	made[1][0].life=1
	made[0].spawn(0,C.ELENA)
	check(made[1][0].life==1)
	# Полная скамейка: заменяемого лечить нельзя.
	made=fresh([C.TRIAD,C.DEREK,C.DEREK,C.DEREK,C.DEREK,C.JOHN_BOY],C.ELENA)
	game=made[0]
	check(!game.play(0,made[1][5],0,-1,[made[1][5]]) and game.play(0,made[1][5],0,-1,[made[1][0]]))
	check(stats(game.units[5])==[2,3])

	# Бот выбирает Джона Боя, если на нём нет Щита, иначе самого раненого.
	made=fresh([C.DEREK,C.TRIAD,C.JOHN_BOY],C.ELENA,1)
	game=made[0]
	var row=made[1]
	row[1].life=2
	var data=C.lookup(C.ELENA)
	check(is_same(Opponent.choose_allies(game,data)[0],row[2]))
	check(is_same(Opponent.choose_allies(game,data,row[2])[0],row[1]))
	row[2].barrier=true
	check(is_same(Opponent.choose_allies(game,data)[0],row[1]))
	check(Opponent.choose_allies(game,C.lookup(C.ARIET)).is_empty())

func breakfast():
	for side in 2:
		var made=fresh([C.TRIAD,C.LILY,C.MAYA],C.BREAKFAST,side)
		var game=made[0]
		var row=made[1]
		var foe=game.spawn(1-side,C.TRIAD)
		foe.life=2
		row[0].life=1
		row[1].life=1
		check(game.play(0,null,side) and lives(row)==[1,1,2])
		var expected=game.forecast()
		check(lives(row)==[1,1,2] and lives(expected.units)==[6,3,2,2])
		check(game.confirm_spells(side) and game.skip_response(1-side) and game.resolve_next())
		check(lives(row)==[6,3,2] and foe.life==2 and lives(game.units)==lives(expected.units))
	# Без бойцов карту тоже можно сыграть.
	check(fresh([],C.BREAKFAST)[0].play(0))

func click(p,button=MOUSE_BUTTON_LEFT):
	var e=InputEventMouseButton.new()
	e.button_index=button
	e.position=field.to_global(p)
	e.pressed=true
	table._input(e)
	e.pressed=false
	table._input(e)

func arrange(ids,card):
	Fixture.board(field)
	g.units=[]
	g.enemy_hand=[]
	g.mana=[10,10]
	for id in ids: g.spawn(0,id)
	g.hand[0]=card
	field.hand[0].setup(card)
	field.pointer=Vector2(-500,-500)
	await create_timer(.6).timeout
	return g.group(0)

func interface():
	table=load("res://table.tscn").instantiate()
	root.add_child(table)
	Fixture.start(table)
	table.set_process_input(false)
	field=table.field
	g=field.game
	var heals=field.heals
	var picker=field.picker
	var rang=[]
	field.sounds.played.connect(func(kind):
		if kind=="heal": rang.append(kind))

	# Елена: выбор союзника обязателен, но карту можно вернуть.
	var row=await arrange([C.JOHN_BOY,C.TRIAD],C.ELENA)
	g.spawn(1,C.DEREK)
	row[0].life=1
	await create_timer(.6).timeout
	field.commit_card(field.hand[0],null)
	check(picker.active() and picker.ally and field.action()=="Выбрать цель")
	click(field.BUTTON)
	click(g.group(1)[0].pos)
	check(picker.active() and !picker.targets)
	click(Vector2.ZERO,MOUSE_BUTTON_RIGHT)
	check(!picker.active() and g.group(0).size()==2 and g.mana[0]==10)
	field.commit_card(field.hand[0],null)
	click(row[0].pos)
	var elena=g.units.back()
	check(!picker.active() and elena.card_id==C.ELENA and row[0].life==4 and row[0].barrier)
	# Сначала видна общая прибавка, затем лечение и Щит. До попадания числа прежние.
	var fx=field.flights
	var shown=func(u): return fx.visible_stats(u,Vector2i(u.power,u.life))
	check(shown.call(row[0])==Vector2i(1,1) and shown.call(elena)==Vector2i(2,3))
	field.set_process(false)
	var seen=[]
	var last=null
	while fx.active or heals.active:
		field._process(1.0/60)
		var now=[shown.call(row[0]),shown.call(elena),fx.visible_barrier(row[0])]
		if now!=last: seen.append(now)
		last=now
	check(seen.front()==[Vector2i(1,1),Vector2i(2,3),false])
	check(seen.any(func(s): return s==[Vector2i(2,2),Vector2i(3,4),false]))
	check(seen.any(func(s): return s==[Vector2i(2,4),Vector2i(3,4),false]))
	check(seen.back()==[Vector2i(2,4),Vector2i(3,4),true])
	field.set_process(true)

	# Завтрак: очередь ждёт конца лечения.
	row=await arrange([C.TRIAD,C.DEREK,C.MAYA],C.BREAKFAST)
	row[0].life=1
	row[1].life=2
	field.spells.select_card(0)
	check(g.pending.size()==1)
	rang.clear()
	field.confirm()
	while !heals.active: await process_frame
	check(heals.active.size()==3 and heals.active.all(func(e): return e.wait==0) and field.busy)
	check(shown.call(row[0]).y==1 and row[0].life==6)
	while heals.active: await process_frame
	check(shown.call(row[0]).y==6)
	# Три сердца одного заклинания звучат один раз.
	check(rang.size()==1)
	while field.busy: await process_frame

	# Восстановление видно в начале смены раунда, до отложенного урона.
	row=await arrange([C.JOHN_BOY,C.JOHN_BOY],C.ELENA)
	row[0].life=1
	row[0].delayed=[{"turns":1,"damage":2,"card":C.LICE}]
	g.passed=true
	field.set_process(false)
	field.pass_side(0)
	var total=func(u): return shown.call(u).y+(0 if field.intro.landed else field.intro.lost(u))
	check(heals.active.size()==1 and row[0].life==2 and total.call(row[0])==1)
	while heals.active: field._process(1.0/60)
	check(field.intro!=null and !field.intro.landed and total.call(row[0])==4)
	while field.intro!=null and !field.intro.landed: field._process(1.0/60)
	check(total.call(row[0])==2)
	while field.intro!=null: field._process(1.0/60)
	field.set_process(true)
	check(field.skill_icons(row[0])==["Восстановление"])
	g.Abilities.restore(g,row[0],row[1],1)
	check(heals.active.size()==1)
	field.clear_board()
	check(!heals.active)
	g.clear_match(0)

func run():
	john_boy()
	regeneration()
	elena()
	breakfast()
	await interface()
	if !failed: print("PASS john_boy")
	quit(int(failed))

func _initialize(): call_deferred("run")
