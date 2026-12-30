extends SceneTree

const Game=preload("res://core/match/match_state.gd")
const C=Game.Catalog
const Fixture=preload("res://tests/fixture.gd")
const Rows=preload("res://ui/cards/effect_rows.gd")
const Opponent=preload("res://core/match/opponent.gd")
var table
var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("Калеб ",get_stack())

# Раунд 6, пустые руки, ход и атака у стороны side. ours — её бойцы, theirs — бойцы соперника.
func stage(ours,theirs,side=0,g=Game.new()):
	Fixture.round_six(g)
	g.units=[]
	g.hand=[]
	g.enemy_hand=[]
	g.hand_grants=[[],[]]
	g.hp=[20,20]
	g.mana=[6,6]
	g.round_owner=side
	g.priority=side
	return [g,ours.map(func(id): return g.spawn(side,id)),theirs.map(func(id): return g.spawn(1-side,id))]

func has(g,unit): return g.units.any(func(u): return is_same(u,unit))

func same(expected,g,shown):
	check(expected.hp==g.hp)
	for i in shown.size(): check(expected.units[i].life==shown[i].life and expected.units[i].power==shown[i].power)

func fight(g):
	for pair in g.prepare_combat(): g.hit(pair[0],pair[1])
	g.finish_combat()

func fearsome():
	for power in [2,3]:
		var made=stage([C.CALEB],[C.DEREK])
		var g=made[0]
		var wall=made[2][0]
		wall.power=power
		check(g.enter_combat(made[1][0]) and g.declare_attack(0))
		check(g.can_block(wall,0)==(power==3) and g.enter_combat(wall,0)==(power==3))
		# Атака проверяется при назначении: после подтверждения блок сохраняется.
		if power==3:
			wall.power=1
			check(g.confirm_blocks(1) and wall.lane==0)
	# Принудительный блок атаку не проверяет, Безмолвие снимает навык.
	var made=stage([C.CALEB],[C.DEREK])
	var g=made[0]
	g.Abilities.grant_skill(g,null,made[2][0],"Уязвимость")
	check(g.enter_combat(made[1][0]) and g.challenge(made[1][0],made[2][0]))
	made=stage([C.CALEB],[C.DEREK])
	g=made[0]
	g.Abilities.silence(g,null,made[1][0])
	check(g.enter_combat(made[1][0]) and g.declare_attack(0) and g.can_block(made[2][0],0))
	# Соперник слабым бойцом не блокирует.
	made=stage([C.CALEB],[C.DEREK,C.NICK])
	g=made[0]
	check(g.enter_combat(made[1][0]) and g.declare_attack(0))
	Opponent.block(g)
	check(made[2][0].lane==-1 and made[2][1].lane==0)

func ram():
	for side in 2:
		# Без блока 6+1, с блоком и даже через Щит — 1.
		for shield in [null,false,true]:
			var made=stage([C.CALEB],[C.STANLEY],side)
			var g=made[0]
			var wall=made[2][0]
			wall.silenced=true
			check(g.enter_combat(made[1][0]) and g.declare_attack(side))
			if shield!=null:
				check(g.enter_combat(wall,0))
				wall.barrier=shield
			var shown=g.units.duplicate()
			var expected=g.forecast()
			check(g.confirm_blocks(1-side))
			if g.phase==g.Phase.RESPONSE: check(g.skip_response(side))
			fight(g)
			same(expected,g,shown)
			check(g.hp[1-side]==(13 if shield==null else 19) and g.hp[side]==20)
			if shield: check(wall.life==6)
	# В защите Таран молчит, без атаки удара нет. Заряды складываются.
	var made=stage([C.NICK],[C.CALEB])
	var g=made[0]
	check(g.enter_combat(made[1][0]) and g.declare_attack(0) and g.enter_combat(made[2][0],0) and g.confirm_blocks(1) and g.skip_response(0))
	fight(g)
	check(g.hp==[20,20])
	for extra in [0,2]:
		made=stage([C.CALEB],[C.NICK])
		g=made[0]
		var caleb=made[1][0]
		if extra==0: caleb.power=0
		for i in extra: g.Abilities.grant_skill(g,null,caleb,"Таран")
		check(g.enter_combat(caleb) and g.declare_attack(0) and g.enter_combat(made[2][0],0) and g.confirm_blocks(1) and g.skip_response(0))
		fight(g)
		check(g.hp[1]==(17 if extra else 20))
	# Обычный навык по-прежнему не удваивается.
	g.Abilities.grant_skill(g,null,made[1][0],"Стойкость")
	g.Abilities.grant_skill(g,null,made[1][0],"Стойкость")
	check(made[1][0].granted.count("Стойкость")==1)

func survival():
	# Бой: первый раз остаётся 1, второй смертельный удар убивает.
	var made=stage([C.TRIAD],[C.CALEB])
	var g=made[0]
	var caleb=made[2][0]
	caleb.life=3
	check(g.enter_combat(made[1][0]) and g.declare_attack(0) and g.enter_combat(caleb,0))
	var shown=g.units.duplicate()
	var expected=g.forecast()
	check(!caleb.has("endured") and g.confirm_blocks(1) and g.skip_response(0))
	fight(g)
	same(expected,g,shown)
	check(caleb.life==1 and caleb.endured and has(g,caleb))
	check(Rows.build(caleb)==[{"source":"Калеб","text":"Уже пережил смертельный урон","skills":[],"count":1,"turns":0}])
	# Новый раунд и потраченный Щит попытку не возвращают и отметку не снимают.
	check(g.pass_turn(1) and g.pass_turn(0) and caleb.endured)
	caleb.barrier=true
	check(g.Abilities.damage(caleb,5,g)==0 and caleb.life==1 and Rows.build(caleb).size()==1)
	check(g.Abilities.damage(caleb,1,g)==1 and caleb.life==0)

	# Урон заклинания тоже считается. Щит и Стойкость срабатывают раньше.
	made=stage([],[C.CALEB])
	g=made[0]
	caleb=made[2][0]
	caleb.life=2
	g.hand=[C.JAW_PUNCH,C.JAW_PUNCH]
	for i in 2:
		g.priority=0
		check(g.play(0,caleb) and g.confirm_spells(0) and g.skip_response(1) and g.resolve_next())
		check(has(g,caleb)==(i==0) and caleb.life==1-i)
	# Отложенный урон.
	made=stage([],[C.CALEB])
	g=made[0]
	caleb=made[2][0]
	caleb.life=1
	g.Abilities.delay(g,null,caleb,C.LICE)
	for i in 2:
		g.pass_turn(g.priority)
		g.pass_turn(g.priority)
	check(has(g,caleb) and caleb.life==1 and caleb.endured)
	# Безмолвие отключает, новая копия после возврата в руку снова готова.
	made=stage([C.CALEB,C.CALEB],[])
	g=made[0]
	g.Abilities.silence(g,null,made[1][0])
	check(g.Abilities.damage(made[1][0],9,g)==9 and made[1][0].life==0)
	g.Abilities.damage(made[1][1],9,g)
	check(g.recall(made[1][1]) and g.Abilities.endures(g.spawn(0,C.CALEB)))

# Играет «Кто хочет первым?» и сверяет прогноз с результатом.
func duel(ours,theirs,setup=null,side=0):
	var made=stage(ours,theirs,side)
	var g=made[0]
	var hand=g.enemy_hand if side else g.hand
	hand.append(C.WHO_FIRST)
	if setup!=null: setup.call(made[1][0],made[2][0])
	check(g.play(0,[made[1][0],made[2][0]],side))
	var shown=g.units.duplicate()
	var expected=g.forecast()
	check(g.confirm_spells(side) and g.skip_response(1-side) and g.resolve_next())
	same(expected,g,shown)
	check(g.phase==g.Phase.ACTION and g.priority==1-side)
	return made

func spell():
	for side in 2:
		# Враг погиб, союзник выжил: +2|+0 до конца раунда. Таран вне атаки молчит.
		var made=duel([C.CALEB],[C.NICK],null,side)
		var g=made[0]
		var caleb=made[1][0]
		check(!has(g,made[2][0]) and caleb.power==8 and caleb.life==4 and g.hp==[20,20])
		# Когда Ник погибает, хозяин получает карту как обычно.
		check((g.hand if side else g.enemy_hand)==[C.SECRETS])
		g.pass_turn(g.priority)
		g.pass_turn(g.priority)
		check(caleb.power==6 and caleb.life==4)
	# Выжили оба, погиб союзник, погибли оба.
	var made=duel([C.DEREK],[C.STANLEY])
	check(made[1][0].life==0 and !has(made[0],made[1][0]) and made[2][0].life==6 and made[2][0].power==4)
	made=duel([C.STANLEY],[C.JACOB],func(_a,b): b.barrier=true)
	check(made[1][0].power==4 and made[1][0].life==4 and made[2][0].life==4)
	made=duel([C.NICK],[C.NICK])
	check(made[0].units.is_empty())
	# Калеб в поединке переживает смертельный удар: прибавка врагу не положена, а союзный Калеб её получает.
	made=duel([C.TRIAD],[C.CALEB],func(_a,b): b.life=2)
	check(made[2][0].life==1 and made[1][0].power==6)
	made=duel([C.CALEB],[C.NICK],func(a,_b): a.life=2)
	check(made[1][0].life==1 and made[1][0].power==8)
	# Быстрая атака и Пробивание не действуют, Ярость засчитывается.
	made=duel([C.TRIAD],[C.NICK])
	check(made[1][0].life==3 and made[0].hp[1]==20)
	made=duel([C.SAGE],[C.NICK])
	check(made[1][0].power==9 and made[1][0].life==3)

	# Нужны союзник и враг именно в этом порядке.
	made=stage([C.CALEB,C.NICK],[C.NICK])
	var g=made[0]
	g.hand=[C.WHO_FIRST]
	var caleb=made[1][0]
	var foe=made[2][0]
	check(!g.play(0,[foe,caleb]) and !g.play(0,[caleb,made[1][1]]) and !g.play(0,[caleb]))
	check(g.play(0,[caleb,foe]) and g.confirm_spells(0))
	# Одна из целей исчезла: заклинание срывается целиком.
	g.units.erase(foe)
	check(g.fizzles(g.stack[0]) and g.skip_response(1) and g.resolve_next() and caleb.power==6 and caleb.life==7)
	for sides in [[[C.CALEB],[]],[[],[C.CALEB]]]:
		made=stage(sides[0],sides[1])
		made[0].hand=[C.WHO_FIRST]
		check(!made[0].can_play(made[0].hand_data(0)))

# Та же расстановка на поле. round_six раздаёт карты, их узлы убираем.
func place(f,ours,theirs):
	f.clear_board()
	var made=stage(ours,theirs,0,f.game)
	for c in f.hand: c.queue_free()
	f.hand.clear()
	return made

func ui():
	table=load("res://table.tscn").instantiate()
	table.menu.library.path="user://test_caleb_%d.cfg" % OS.get_process_id()
	table.menu.audio_path=table.menu.library.path+".audio"
	root.add_child(table)
	Fixture.start(table)
	table.set_process_input(false)
	var f=table.field
	var made=place(f,[C.DEREK,C.CALEB],[C.NICK,C.DEREK])
	var g=made[0]
	var caleb=made[1][1]
	var foe=made[2][0]
	g.add_to_hand(0,C.WHO_FIRST,"create")
	for i in 40: await process_frame
	# Сначала можно выбрать только союзника, затем только врага.
	f.spells.select_card(0)
	check(f.spells.accepts(caleb) and !f.spells.accepts(foe))
	f.spells.targets.append(caleb)
	check(!f.spells.accepts(caleb) and !f.spells.accepts(made[1][0]) and f.spells.accepts(foe))
	f.spells.targets.append(foe)
	f.spells.complete()
	check(g.pending.size()==1)
	var sounds=[]
	f.sounds.played.connect(func(kind): sounds.append(kind))
	f.confirm()
	# В момент урона оба стоят в центральной позиции боевых рядов и касаются друг друга.
	var met=[]
	var measure=func(_u,_n): met.append([f.destination(caleb),f.destination(foe),caleb.wide,foe.wide,f.unit_center(foe).y-f.unit_center(caleb).y])
	g.damage_dealt.connect(measure)
	for i in 900:
		await process_frame
		if f.striker!=null:
			check(f.in_duel(caleb) and is_same(f.striker,caleb) and is_same(f.victim,foe) and caleb.lane==-1)
			# Оставшиеся на скамейке смыкаются.
			check(f.destination(made[1][0])==Vector2(640,f.BENCH.get_center().y))
		if !f.busy: break
	g.damage_dealt.disconnect(measure)
	check(met.size()==2 and f.duelists.is_empty() and f.striker==null)
	for m in met:
		check(m[0]==Vector2(640,f.FIGHT.get_center().y) and m[1]==Vector2(640,f.FOE_FIGHT.get_center().y))
		check(m[2]>.99 and m[3]>.99 and absf(m[4])<f.BATTLE_HEIGHT+20)
	for i in 30: await process_frame
	check(caleb.pos.distance_to(f.destination(caleb))<1 and caleb.wide<.01 and caleb.pos.y>f.BENCH.position.y)
	check(!has(g,foe) and caleb.power==8 and made[1][0].life==3 and made[2][1].life==3)
	check(sounds.count("unit")==1 and !f.spells.queue() and f.spells.resolving_spell==null)

	# Сдача посреди поединка ничего не оставляет.
	made=place(f,[C.CALEB],[C.NICK])
	g=made[0]
	g.add_to_hand(0,C.WHO_FIRST,"create")
	check(g.play(0,[made[1][0],made[2][0]]))
	f.confirm()
	for i in 600:
		await process_frame
		if f.striker!=null: break
	check(f.striker!=null)
	f.surrender()
	for i in 60: await process_frame
	check(f.striker==null and f.duelists.is_empty() and made[2][0].life==2)

	# Атака Калеба на поле: удар по бойцу и Таран по Репутации, числа без блока не накладываются.
	for wall in [[],[C.NICK]]:
		made=place(f,[C.CALEB],wall)
		g=made[0]
		check(g.enter_combat(made[1][0]))
		f.confirm()
		var rows=[]
		var again=false
		var waited=false
		var heard=[]
		var listen=func(kind): heard.append(kind)
		f.sounds.played.connect(listen)
		for i in 900:
			await process_frame
			# Пока трещина бежит, число Тарана ещё не вычтено.
			if f.ram.pending(1):
				waited=true
				check(f.reputation_look(1).value==g.hp[1]+1 and f.overflow_hit==0)
			for h in f.flights.impacts:
				if h.target is int and h.row not in rows: rows.append(h.row)
			if !f.busy:
				if again or g.phase!=Game.Phase.RESPONSE: break
				again=true
				f.confirm()
		check(g.hp[1]==(19 if wall else 13) and rows==([0] if wall else [0,1]))
		check(waited and f.ram.pending(1)==0 and f.reputation_look(1).value==g.hp[1])
		check(heard.count("ram")==1 and heard.count("nexus")==(0 if wall else 1) and !heard.has("overwhelm"))
		f.sounds.played.disconnect(listen)
	table.queue_free()
	await process_frame

func run():
	fearsome()
	ram()
	survival()
	spell()
	Engine.time_scale=4
	await ui()
	Engine.time_scale=1
	if !failed: print("PASS caleb")
	quit(int(failed))

func _initialize():
	check(C.related_ids(C.CALEB)==[C.CALEB,C.WHO_FIRST] and C.related_ids(C.WHO_FIRST)==[C.WHO_FIRST,C.CALEB])
	run.call_deferred()
