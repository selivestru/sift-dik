extends SceneTree

const Game=preload("res://core/match/match_state.gd")
const C=Game.Catalog
const Fixture=preload("res://tests/fixture.gd")
const Rows=preload("res://ui/cards/effect_rows.gd")
var table
var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("Стэнли ",get_stack())

# Раунд 6, сторона side атакует всеми бойцами foes, у другой стороны на скамейке ids. Атака уже подтверждена.
func siege(foes,ids,side=1,g=Game.new()):
	Fixture.round_six(g)
	g.units=[]
	g.hand=[]
	g.enemy_hand=[]
	g.hand_grants=[[],[]]
	g.hp=[20,20]
	g.mana=[6,6]
	g.round_owner=side
	g.priority=side
	var row=[]
	for id in foes: row.append(g.spawn(side,id))
	for unit in row: check(g.enter_combat(unit))
	var wall=[]
	for id in ids: wall.append(g.spawn(1-side,id))
	return [g,row,wall]

func hand_of(g,side): return g.enemy_hand if side else g.hand

func has(g,unit): return g.units.any(func(u): return is_same(u,unit))

func same(expected,g,shown):
	check(expected.hp==g.hp)
	for i in shown.size():
		check(expected.units[i].get("recalled",false)==!has(g,shown[i]) or shown[i].life<=0)
		check(expected.units[i].life==shown[i].life and expected.units[i].power==shown[i].power)

func fight(g):
	for pair in g.prepare_combat(): g.hit(pair[0],pair[1])
	g.finish_combat()

func block():
	for side in 2:
		var made=siege([C.TOMMY,C.DEREK],[C.STANLEY],side)
		var g=made[0]
		var foe=made[1][0]
		var stanley=made[2][0]
		foe.life=1
		check(g.declare_attack(side) and g.enter_combat(stanley,0))
		# До подтверждения блок можно снять, поэтому враг ещё на месте. Прогноз уже знает о возврате.
		check(has(g,foe) and hand_of(g,side).is_empty())
		var shown=g.units.duplicate()
		var expected=g.forecast()
		# Блоки подтверждены, но до боя враг стоит на месте: атакующий ещё может ответить.
		check(g.confirm_blocks(1-side) and has(g,foe) and g.phase==g.Phase.RESPONSE and g.priority==side)
		check(g.skip_response(side) and has(g,foe) and hand_of(g,side).is_empty())
		fight(g)
		check(!has(g,foe) and hand_of(g,side)==[C.TOMMY])
		check(g.hand_data(0,side).energy==7 and Rows.from_grants(g.grants_at(0,side))==[{"source":"Стэнли","text":"Стоимость +2","skills":[],"count":1,"turns":0}])
		# Стэнли никого не ударил, его позиция закрыта. Дерек и два гостя, один с его Поддержкой, бьют как обычно.
		check(stanley.life==6 and g.hp[1-side]==16 and g.hp[side]==20)
		same(expected,g,shown)
		# Удорожание держится до розыгрыша. Боец выходит здоровым.
		g.priority=side
		g.mana[side]=6
		check(!g.play(0,null,side))
		check(g.pass_turn(side) and g.pass_turn(1-side) and g.hand_data(0,side).energy==7)
		g.priority=side
		g.mana[side]=7
		check(g.play(0,null,side) and g.mana[side]==0 and g.units.back().life==4 and g.units.back().power==3)

# Пары идут слева направо: Стэнли ждёт своей очереди.
func order():
	var made=siege([C.NICK,C.DEREK,C.NICK],[C.JOSY,C.STANLEY])
	var g=made[0]
	var foe=made[1][1]
	check(g.declare_attack(1) and g.enter_combat(made[2][0],0) and g.enter_combat(made[2][1],1))
	var shown=g.units.duplicate()
	var expected=g.forecast()
	check(g.confirm_blocks(0) and g.skip_response(1))
	var pairs=g.prepare_combat()
	check(pairs.size()==3)
	g.hit(pairs[0][0],pairs[0][1])
	# Первая пара уже ударила, враг Стэнли ещё на месте, третий атакующий не бил.
	check(made[2][0].life==0 and has(g,foe) and g.enemy_hand.is_empty() and g.hp[0]==20)
	g.hit(pairs[1][0],pairs[1][1])
	check(!has(g,foe) and g.enemy_hand==[C.DEREK] and made[2][1].life==6 and g.hp[0]==20)
	g.hit(pairs[2][0],pairs[2][1])
	check(g.hp[0]==16)
	g.finish_combat()
	same(expected,g,shown)

	# Проверяется атака в свою очередь: ответ атакующего спасает бойца.
	made=siege([C.NICK],[C.STANLEY])
	g=made[0]
	g.enemy_hand=[C.LEMON]
	check(g.declare_attack(1) and g.enter_combat(made[2][0],0) and g.confirm_blocks(0))
	check(g.play(0,made[1][0],1) and g.confirm_spells(1) and g.skip_response(0) and g.resolve_next())
	fight(g)
	check(made[2][0].life==2 and C.NICK not in g.enemy_hand and made[1][0].life==0)

	# Стэнли погиб до своей очереди: врага никто не вышвыривает.
	made=siege([C.NICK],[C.STANLEY])
	g=made[0]
	made[2][0].life=1
	g.enemy_hand=[C.LOW_BLOW]
	check(g.declare_attack(1) and g.enter_combat(made[2][0],0) and g.confirm_blocks(0))
	check(g.play(0,made[2][0],1) and g.confirm_spells(1) and g.skip_response(0) and g.resolve_next())
	fight(g)
	check(has(g,made[1][0]) and !has(g,made[2][0]) and g.enemy_hand.is_empty())

func limits():
	# Граница — текущая атака 4.
	for power in [4,5]:
		var made=siege([C.NICK],[C.STANLEY])
		var g=made[0]
		made[1][0].power=power
		check(g.declare_attack(1) and g.enter_combat(made[2][0],0) and g.confirm_blocks(0) and g.skip_response(1))
		fight(g)
		check((C.NICK in g.enemy_hand)==(power==4))
	# Безмолвие отключает способность.
	var made=siege([C.NICK],[C.STANLEY])
	var g=made[0]
	g.Abilities.silence(g,null,made[2][0])
	check(g.declare_attack(1) and g.enter_combat(made[2][0],0) and g.confirm_blocks(0) and g.skip_response(1))
	fight(g)
	check(C.NICK not in g.enemy_hand and made[2][0].life==3)
	# Принудительный блок тоже считается, но ответа атакующему не даёт.
	made=siege([C.NEUTRAL],[C.STANLEY])
	g=made[0]
	check(g.challenge(made[1][0],made[2][0]))
	var expected=g.forecast()
	check(expected.units[0].recalled and expected.units[1].life==6)
	check(g.declare_attack(1) and g.confirm_blocks(0) and g.phase==g.Phase.LOCKED)
	fight(g)
	check(g.enemy_hand==[C.TREMOLO] and g.hand_data(0,1).energy==5 and g.phase==g.Phase.ACTION and g.priority==0)
	# Второй раз за раунд не срабатывает, слишком сильный враг попытку не тратит.
	made=siege([C.TRIAD,C.NICK,C.DEREK],[C.STANLEY])
	g=made[0]
	var stanley=made[2][0]
	check(g.declare_attack(1) and g.enter_combat(stanley,0) and g.confirm_blocks(0) and g.skip_response(1) and g.prepare_combat().size()==3)
	for i in 3:
		stanley.lane=i
		check(g.engage(made[1][i],stanley)==(i!=1) and has(g,made[1][i])==(i!=1))
	g.finish_combat()
	check(g.pass_turn(0) and g.pass_turn(1) and !stanley.has("block_spent"))
	# Полная рука: карта сгорает. Переманенный боец уходит к хозяину.
	made=siege([C.NICK],[C.STANLEY])
	g=made[0]
	for i in 10: g.enemy_hand.append(C.SNOW)
	var burned=[]
	g.card_burned.connect(func(side,kind,grants,_source,from_field): burned.append([side,kind,grants[0].discount,from_field]))
	check(g.declare_attack(1) and g.enter_combat(made[2][0],0) and g.confirm_blocks(0) and g.skip_response(1))
	fight(g)
	check(burned==[[1,C.NICK,-2,true]] and g.enemy_hand.size()==10 and !has(g,made[1][0]))
	made=siege([],[C.STANLEY,C.NICK])
	g=made[0]
	var nick=made[2][1]
	g.steal({"kind":C.DEAL},nick,1)
	check(g.enter_combat(nick) and g.declare_attack(1) and g.enter_combat(made[2][0],0) and g.confirm_blocks(0) and g.skip_response(1))
	fight(g)
	check(g.hand==[C.NICK] and g.enemy_hand.is_empty() and g.hand_data(0).energy==5)

func call_him():
	# Обмен после подтверждения: Стэнли блокирует и в свою очередь возвращает врага.
	var made=siege([C.NICK],[C.MAYA,C.STANLEY])
	var g=made[0]
	var foe=made[1][0]
	var maya=made[2][0]
	var stanley=made[2][1]
	g.hand=[C.STANLEY_CALL]
	check(g.declare_attack(1))
	# Нужен именно блокирующий союзник.
	check(!g.can_play(g.hand_data(0)) and !g.play(0,maya) and g.enter_combat(maya,0))
	check(g.can_play(g.hand_data(0)) and !g.play(0,stanley) and !g.play(0,foe) and g.play(0,maya))
	# Снятый блок возвращает заклинание в руку вместе с Энергией.
	check(g.return_to_bench(maya) and g.pending.is_empty() and g.mana[0]+g.reserve[0]==8)
	check(g.enter_combat(maya,0) and g.play(0,maya))
	var shown=g.units.duplicate()
	var expected=g.forecast()
	check(g.confirm_blocks(0) and has(g,foe) and g.skip_response(1) and g.resolve_next())
	check(stanley.lane==0 and maya.lane==-1 and has(g,foe))
	fight(g)
	check(!has(g,foe) and g.enemy_hand==[C.NICK] and g.hand_data(0,1).energy==5)
	same(expected,g,shown)
	check(maya.life==2 and stanley.life==6 and g.hp==[20,20])

	# Сильного врага Стэнли просто блокирует. Обмен берёт первого слева, раненый и с эффектами тоже подходит.
	made=siege([C.TRIAD],[C.MAYA,C.STANLEY,C.STANLEY])
	g=made[0]
	g.hand=[C.STANLEY_CALL]
	check(g.declare_attack(1) and g.enter_combat(made[2][0],0) and g.play(0,made[2][0]) and g.confirm_blocks(0) and g.skip_response(1) and g.resolve_next())
	check(made[2][1].lane==0 and made[2][2].lane==-1 and has(g,made[1][0]))
	fight(g)
	check(made[2][1].life==1)

	# Стэнли нет, он оглушён, сам в блоке или на поле соперника — прибавка до конца раунда.
	for ids in [[C.MAYA],[C.MAYA,C.STANLEY],[C.STANLEY]]:
		made=siege([C.TRIAD,C.STANLEY],ids)
		g=made[0]
		var target=made[2][0]
		g.hand=[C.STANLEY_CALL]
		if ids.size()==2: made[2][1].stunned=true
		var before=target.life
		check(g.declare_attack(1) and g.enter_combat(target,0) and g.play(0,target) and g.confirm_blocks(0) and g.skip_response(1) and g.resolve_next())
		check(target.lane==0 and target.life==before+3 and target.round_health==3 and made[1][1].lane==1)

	# Цель потеряла блок до срабатывания: заклинание срывается.
	made=siege([C.TRIAD],[C.MAYA,C.STANLEY])
	g=made[0]
	g.hand=[C.STANLEY_CALL]
	check(g.declare_attack(1) and g.enter_combat(made[2][0],0) and g.play(0,made[2][0]) and g.confirm_blocks(0))
	g.Abilities.stun(g,null,made[2][0])
	check(g.fizzles(g.stack[0]) and g.skip_response(1) and g.resolve_next() and made[2][1].lane==-1 and made[2][0].life==2)

# «Встать на защиту» тоже ставит Стэнли в блок.
func defend():
	var made=siege([C.NICK],[C.MAYA,C.STANLEY])
	var g=made[0]
	g.hand=[C.DEFEND,C.DEFEND]
	g.reserve[0]=3
	g.mana[0]=10
	check(g.declare_attack(1) and g.enter_combat(made[2][0],0))
	check(g.play(0,made[2]) and made[2][1].lane==0 and has(g,made[1][0]))
	check(g.confirm_blocks(0) and g.skip_response(1))
	fight(g)
	check(!has(g,made[1][0]) and g.enemy_hand==[C.NICK])

# Каждый кадр ждём, пока поле не освободится.
func settled(f,limit=900):
	for i in limit:
		await process_frame
		if !f.busy: return

# Та же осада на поле. round_six раздаёт карты, их узлы тоже убираем.
func stage(f,foes,ids,side):
	f.clear_board()
	var made=siege(foes,ids,side,f.game)
	for c in f.hand: c.queue_free()
	f.hand.clear()
	return made

# Атака игрока: соперник ставит блоки, игрок не отвечает и начинает бой.
func charge(f):
	f.confirm()
	await settled(f)
	check(f.game.phase==Game.Phase.RESPONSE and f.departing.is_empty() and !f.recalls.blocking())
	f.confirm()

func ui():
	table=load("res://table.tscn").instantiate()
	table.menu.library.path="user://test_stanley_%d.cfg" % OS.get_process_id()
	table.menu.audio_path=table.menu.library.path+".audio"
	root.add_child(table)
	Fixture.start(table)
	table.set_process_input(false)
	var f=table.field
	# Игрок защищается: Стэнли входит обменом во вторую пару. Сначала бьёт первая, затем его враг уходит в руку соперника.
	var made=stage(f,[C.DEREK,C.NICK],[C.MAYA,C.STANLEY],1)
	var g=made[0]
	var foe=made[1][1]
	g.add_to_hand(0,C.STANLEY_CALL,"create")
	check(g.declare_attack(1) and g.enter_combat(made[2][0],1))
	f.spells.select_card(0)
	check(f.spells.selected==0 and f.spells.accepts(made[2][0]) and !f.spells.accepts(made[2][1]) and !f.spells.accepts(foe))
	f.spells.clear_selection()
	check(g.play(0,made[2][0]))
	for i in 20: await process_frame
	f.confirm()
	var waited=false
	for i in 900:
		await process_frame
		if f.departing or f.recalls.blocking():
			waited=true
			# Дерек из первой пары уже ударил по Репутации, обмен давно закончен.
			check(f.busy and g.phase==g.Phase.STRIKES and g.hp[0]==19 and !f.places.blocking() and f.striker==null)
			check(f.flights.undrawn_count(1)==1)
		if !f.busy: break
	check(waited and !f.recalls.active.any(func(e): return !e.home) and f.departing.is_empty() and !f.flights.creating() and g.enemy_hand==[C.NICK] and g.hp[0]==19)
	check(made[2][1].pos.distance_to(f.destination(made[2][1]))<30)

	# Соперник блокирует Стэнли: карта игрока прилетает в руку и стоит дороже.
	made=stage(f,[C.NICK],[C.STANLEY],0)
	g=made[0]
	await charge(f)
	var struck=false
	var flown=false
	var pushed=0.0
	for i in 900:
		await process_frame
		if !f.busy: break
		for e in f.recalls.active:
			if e.age<0 or e.home: continue
			# Бьёт именно Стэнли. Карта в руке скрыта до посадки, летящую можно открыть.
			check(is_same(e.keeper,made[2][0]) and !f.hand[0].visible and f.recalls.blocking())
			pushed=maxf(pushed,f.recalls.offset(e.keeper).y)
			struck=struck or e.struck
			if is_same(f.recalls.unit_at(f.recalls.pose(e).pos),made[1][0]): flown=true
	check(struck and flown and pushed>30 and f.recalls.offset(made[2][0]).length()<1)
	check(g.hand==[C.NICK] and f.hand.size()==1 and f.hand[0].visible and f.hand[0].data.energy==5 and f.departing.is_empty())
	check(g.enemy_hand.is_empty() and made[2][0].life==6 and g.hp[1]==20)

	# Два Стэнли: враги улетают по одному и садятся в разные места руки.
	made=stage(f,[C.NICK,C.MAYA],[C.STANLEY,C.STANLEY],0)
	await charge(f)
	var places=[]
	for i in 900:
		await process_frame
		check(f.recalls.waiting(0)<=1)
		for e in f.recalls.active:
			if e.has("dest") and e.dest not in places: places.append(e.dest)
		if !f.busy: break
	check(places.size()==2 and places[1].x-places[0].x>50 and f.hand.size()==2 and f.hand.all(func(c): return c.visible))

	# Рука соперника полна: карта сгорает, партия идёт дальше.
	made=stage(f,[C.NICK],[C.STANLEY],0)
	for i in 10: f.game.add_to_hand(0,C.SNOW,"create")
	await charge(f)
	var burning=false
	for i in 900:
		await process_frame
		burning=burning or f.hand_burn.creating()
		if !f.busy: break
	check(burning and !f.hand_burn.creating() and f.hand.size()==10 and f.departing.is_empty())

	# Прогноз не путает бойцов после обмена, сдача убирает уходящего.
	made=stage(f,[C.NICK],[C.MAYA,C.STANLEY],1)
	g=made[0]
	g.add_to_hand(0,C.STANLEY_CALL,"create")
	check(g.declare_attack(1) and g.enter_combat(made[2][0],0) and g.play(0,made[2][0]))
	f.busy=false
	f.tab_held=true
	for i in 3: await process_frame
	check(f.prediction!=null and f.prediction.units.map(func(u): return u.card_id)==g.units.map(func(u): return u.card_id) and f.prediction.units[0].recalled)
	f.tab_held=false
	g.recall(made[1][0],made[2][1],2)
	check(f.departing.size()==1)
	f.surrender()
	check(f.departing.is_empty() and f.recalls.active.is_empty())
	table.queue_free()
	await process_frame

func run():
	block()
	order()
	limits()
	call_him()
	defend()
	Engine.time_scale=4
	await ui()
	Engine.time_scale=1
	if !failed: print("PASS stanley")
	quit(int(failed))

func _initialize():
	check(C.related_ids(C.STANLEY)==[C.STANLEY,C.STANLEY_CALL] and C.related_ids(C.STANLEY_CALL)==[C.STANLEY_CALL,C.STANLEY])
	run.call_deferred()
