extends SceneTree

const MatchState=preload("res://core/match/match_state.gd")
const Opponent=preload("res://core/match/opponent.gd")
const C=preload("res://cards/catalog.gd")
const Fixture=preload("res://tests/fixture.gd")

var table
var field
var game
var screen
var controls_path="user://test_mulligan_controls_%s.cfg" % OS.get_process_id()
var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("Замена ",get_stack())

func _initialize(): call_deferred("run")

func snapshot(g):
	return [g.hand,g.enemy_hand,g.decks,g.history,g.mulligan_done,g.phase,g.turn,g.mana,g.reserve].duplicate(true)

func sorted(cards):
	var copy=cards.duplicate()
	copy.sort()
	return copy

func model():
	var g=MatchState.new()
	g.prepare(false,0)
	check(g.phase==g.Phase.MULLIGAN and g.mulligan_done==[false,false])
	check(g.hand.size()==4 and g.enemy_hand.size()==4)
	check(g.decks[0].size()==36 and g.decks[1].size()==36)
	var before=snapshot(g)
	for side in 2:
		check(!g.can_act(side) and !g.pass_turn(side) and !g.can_attack(side))
	check(!g.play(0) and !g.play(1) and !g.begin())
	for bad in [[4],[-1],[0,0],[1,2,1],[0,9],[0,1,2,3,0]]:
		for side in 2: check(!g.mulligan(side,bad))
	check(snapshot(g)==before)

	# Различимые карты: замены берутся сверху колоды до возврата старых.
	for side in 2:
		g.prepare(false,0)
		var hand=g.enemy_hand if side else g.hand
		hand.assign([100,101,102,103])
		g.decks[side]=range(200,236)
		check(g.mulligan(side,[1,3]))
		hand=g.enemy_hand if side else g.hand
		check(hand[0]==100 and hand[2]==102 and sorted([hand[1],hand[3]])==[200,201])
		check(g.decks[side].size()==36)
		check(sorted(hand+g.decks[side])==[100,101,102,103]+range(200,236))
		check(101 in g.decks[side] and 103 in g.decks[side])
		check(g.history.back().event=="mulligan" and g.history.back().side==side and g.history.back().count==2)
		var after=snapshot(g)
		check(!g.mulligan(side,[]) and !g.mulligan(side,[0]) and !g.begin())
		check(snapshot(g)==after and g.phase==g.Phase.MULLIGAN and !g.can_act(side))
	# Вся рука и случайные места для отложенных карт.
	var places={}
	for attempt in 20:
		g.prepare(false,0)
		g.hand.assign([100,101,102,103])
		g.decks[0]=range(200,236)
		check(g.mulligan(0,[0,1,2,3]) and sorted(g.hand)==range(200,204))
		check(g.decks[0].size()==36)
		places[g.decks[0].find(100)]=true
	check(places.size()>1)

	g.prepare(false,1)
	check(g.mulligan(1,[0]) and !g.begin() and g.mulligan(0,[]))
	check(g.history.back().count==0 and g.begin())
	check(g.phase==g.Phase.ACTION and g.turn==1 and g.priority==1 and g.can_act(1))
	check(g.hand.size()==5 and g.enemy_hand.size()==5)
	check(g.decks[0].size()==35 and g.decks[1].size()==35 and g.mana==[1,1])
	check(!g.begin() and !g.mulligan(0,[]) and g.hand.size()==5)

	var quick=MatchState.new()
	quick.reset(false,0)
	g.prepare(false,0)
	for side in 2: g.mulligan(side,[])
	g.begin()
	check(snapshot(g)==snapshot(quick))

func bot():
	var g=MatchState.new()
	g.prepare(false,0)
	var cases=[
		[[C.LILY,C.TRIAD,C.TOGETHER,C.SNOW],[0,1,2,3]],
		[[C.LILY,C.LILY,C.LOW_BLOW,C.SNOW],[0,1,2,3]],
		[[C.JOSY,C.LILY,C.LILY,C.TRIAD],[2,3]],
		[[C.DEREK,C.SNOW,C.TOGETHER,C.LILY],[2]],
		[[C.LOW_BLOW,C.LILY,C.MAYA,C.TOGETHER],[3]],
		[[C.MAYA,C.SNOW,C.LOW_BLOW,C.JOSY],[]]]
	for case in cases:
		g.enemy_hand.assign(case[0])
		var before=snapshot(g)
		check(Opponent.mulligan(g)==case[1])
		check(snapshot(g)==before)
		# Рука игрока и колоды на решение не влияют.
		var hand=g.hand.duplicate()
		var decks=g.decks.duplicate(true)
		g.hand.assign([C.JOSY,C.JOSY,C.JOSY,C.JOSY])
		g.decks=[[],[]]
		check(Opponent.mulligan(g)==case[1])
		g.hand.assign(hand)
		g.decks=decks

func key(code):
	var e=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=true
	table._input(e)
	e.pressed=false
	table._input(e)

func click(point,button=MOUSE_BUTTON_LEFT):
	var e=InputEventMouseButton.new()
	e.position=field.to_global(point)
	e.button_index=button
	for down in [true,false]:
		e.pressed=down
		table._input(e)

# Кнопки диалога — настоящие элементы Godot, ввод идёт через окно.
func press(caption):
	await process_frame
	await process_frame
	var buttons=table.pause.content.find_children("*","Button",true,false).filter(func(b): return b.text==caption)
	check(buttons.size()==1)
	if !buttons: return
	for down in [true,false]:
		var e=InputEventMouseButton.new()
		e.position=buttons[0].get_global_rect().get_center()
		e.global_position=e.position
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=down
		root.push_input(e,true)
	await process_frame

func frames(count):
	for i in count: await process_frame

func wait_stage(stage):
	for i in 600:
		if screen.visible and screen.stage==stage: return
		await process_frame
	check(false)

func begin_match():
	table.start_match(null,false)
	field=table.field
	field.controls_path=controls_path
	game=field.game
	screen=field.mulligan

func check_nodes():
	check(field.hand.size()==game.hand.size())
	for i in mini(field.hand.size(),game.hand.size()):
		check(field.hand[i].card_id==game.hand[i] and field.hand[i].data==game.card_data(game.hand[i]))

func check_open():
	check(screen.visible and screen.stage==screen.Stage.DEAL and game.phase==game.Phase.MULLIGAN)
	check(field.busy and !field.intro and screen.marked==[false,false,false,false])
	check(game.hand.size()==4 and game.enemy_hand.size()==4)
	check(game.decks[0].size()==36 and game.decks[1].size()==36)
	check(field.hand.all(func(c): return c.modulate==Color.WHITE))
	check_nodes()

# Во время полётов ни клавиши, ни щелчки ничего не меняют.
func ignored_input():
	var before=[snapshot(game),screen.marked.duplicate(),screen.stage,table.viewing,field.auto_pass]
	key(KEY_SPACE)
	for i in 4:
		click(screen.center(i))
		click(screen.center(i),MOUSE_BUTTON_RIGHT)
		click(screen.button_rect(i).get_center())
	click(screen.CONFIRM.get_center())
	check([snapshot(game),screen.marked,screen.stage,table.viewing,field.auto_pass]==before)
	check(!table.menu.modal and !paused)

func frozen():
	var state=[screen.stage,screen.elapsed,field.hand.map(func(c): return [c.position,c.scale,c.visible]),snapshot(game)]
	await frames(30)
	check([screen.stage,screen.elapsed,field.hand.map(func(c): return [c.position,c.scale,c.visible]),snapshot(game)]==state)

func finish_screen():
	var seen=[]
	for i in 600:
		if !screen.visible: break
		if screen.stage not in seen: seen.append(screen.stage)
		check(!field.intro and game.turn==1)
		if screen.stage==screen.Stage.HOLD: check_nodes()
		await process_frame
	check(!screen.visible and field.intro!=null and field.busy)
	check(game.phase==game.Phase.ACTION and game.hand.size()==5 and game.enemy_hand.size()==5)
	check(game.decks[0].size()==35 and game.decks[1].size()==35)
	check(field.hand.all(func(c): return c.modulate==Color.WHITE))
	check(!field.hand.back().visible and field.hand.slice(0,4).all(func(c): return c.visible))
	check_nodes()
	return seen

func interface():
	begin_match()
	check_open()
	ignored_input()
	# Меню паузы замораживает раздачу.
	await frames(3)
	key(KEY_ESCAPE)
	check(paused and table.pause.opened)
	await frozen()
	await press("Продолжить")
	check(!paused and !table.pause.opened)
	await wait_stage(screen.Stage.CHOOSE)
	check(field.hand.all(func(c): return c.visible))
	check(table.hovered_card(field.to_global(screen.center(1)))==field.hand[1])

	# Карта и её кнопка переключают одну и ту же отметку.
	click(screen.center(0))
	check(screen.marked==[true,false,false,false] and field.hand[0].modulate!=Color.WHITE)
	click(screen.center(0))
	check(screen.marked==[false,false,false,false] and field.hand[0].modulate==Color.WHITE)
	click(screen.button_rect(2).get_center())
	check(screen.marked==[false,false,true,false])
	click(screen.center(2))
	check(screen.marked==[false,false,false,false])

	# Переключатель автопаса не действует, Esc открывает и закрывает паузу.
	var auto=field.auto_pass
	var before=snapshot(game)
	click(field.AUTO_BUTTON.end-Vector2(3,3))
	check(field.auto_pass==auto and screen.marked==[false,false,false,false])
	check(!FileAccess.file_exists(controls_path))
	key(KEY_ESCAPE)
	check(paused and table.pause.opened)
	key(KEY_ESCAPE)
	check(screen.visible and screen.stage==screen.Stage.CHOOSE and !table.pause.opened and !paused)
	check(snapshot(game)==before)

	click(screen.center(1),MOUSE_BUTTON_RIGHT)
	check(table.viewing==game.hand[1] and field.paused and screen.marked==[false,false,false,false])
	await frozen()
	key(KEY_SPACE)
	check(screen.stage==screen.Stage.CHOOSE and snapshot(game)==before)
	click(screen.center(1),MOUSE_BUTTON_RIGHT)
	check(table.viewing==-1 and !field.paused)

	# Замена двух карт кнопкой подтверждения.
	click(screen.center(1))
	click(screen.center(3))
	var kept=[game.hand[0],game.hand[2]]
	var top=game.decks[0].slice(0,2)
	var expected=Opponent.mulligan(game).size()
	var nodes=field.hand.duplicate()
	click(screen.CONFIRM.get_center())
	check(screen.stage==screen.Stage.RETURN)
	ignored_input()
	key(KEY_ESCAPE)
	check(paused and table.pause.opened)
	await frozen()
	await press("Продолжить")
	await wait_stage(screen.Stage.DRAW)
	check([game.hand[0],game.hand[2]]==kept and sorted([game.hand[1],game.hand[3]])==sorted(top))
	check_nodes()
	check(nodes.all(func(c): return c in field.hand))
	ignored_input()
	var seen=await finish_screen()
	check(seen==[screen.Stage.DRAW,screen.Stage.HOLD])
	var swaps=game.history.filter(func(e): return e.event=="mulligan")
	check(swaps.size()==2 and swaps[0].side==0 and swaps[0].count==2)
	check(swaps[1].side==1 and swaps[1].count==expected)
	for i in 600:
		if !field.busy: break
		await process_frame

	# Повторный reset снова открывает замену; Пробел оставляет всё.
	game.finish("Победа")
	field.reset()
	check_open()
	await wait_stage(screen.Stage.CHOOSE)
	var hand=game.hand.duplicate()
	key(KEY_SPACE)
	check(screen.stage==screen.Stage.HOLD and game.hand==hand)
	ignored_input()
	await finish_screen()
	check(game.hand.slice(0,4)==hand)

	# Замена всех четырёх и полный порядок этапов.
	game.finish("Поражение")
	field.busy=false
	field.intro=null
	field.reset()
	check_open()
	await wait_stage(screen.Stage.CHOOSE)
	for i in 4: click(screen.center(i))
	top=game.decks[0].slice(0,4)
	key(KEY_SPACE)
	seen=await finish_screen()
	check(seen==[screen.Stage.RETURN,screen.Stage.DRAW,screen.Stage.HOLD])
	check(sorted(game.hand.slice(0,4))==sorted(top))
	table.return_home()

	# Сдача посреди раздачи, выбора и полётов.
	for stage in ["DEAL","CHOOSE","RETURN","DRAW","HOLD"]:
		begin_match()
		if stage=="DEAL": await frames(3)
		else:
			await wait_stage(screen.Stage.CHOOSE)
			if stage!="CHOOSE":
				click(screen.center(0))
				key(KEY_SPACE)
				if stage=="DRAW": await wait_stage(screen.Stage.DRAW)
				if stage=="HOLD": await wait_stage(screen.Stage.HOLD)
		check(screen.stage==screen.Stage[stage])
		key(KEY_ESCAPE)
		check(paused and table.pause.opened)
		# Сдаться можно на любом этапе замены.
		await press("Сдаться")
		await press("Сдаться")
		check(!paused and !screen.visible and field.game.ending=="Поражение" and field.end_screen.visible)
		field.end_screen.advance(field.end_screen.DONE)
		check(field.end_screen.finished())
		click(field.end_screen.MENU.get_center())
		await frames(3)
		check(!paused and !table.field and table.menu.page==table.menu.Page.HOME)

	# clear_board закрывает экран: на этом держится расстановка в тестах.
	begin_match()
	await frames(3)
	Fixture.board(field)
	check(!screen.visible and !field.busy)
	await frames(60)
	check(!screen.visible and game.turn==6 and game.phase==game.Phase.ACTION)
	# После раздачи переключатель работает и записывает настройку.
	click(field.AUTO_BUTTON.get_center())
	var saved=ConfigFile.new()
	check(saved.load(controls_path)==OK and saved.get_value("controls","auto_pass")==field.auto_pass)
	table.return_home()

func run():
	seed(3)
	model()
	bot()
	table=load("res://table.tscn").instantiate()
	root.add_child(table)
	table.set_process_input(false)
	await interface()
	if FileAccess.file_exists(controls_path): DirAccess.remove_absolute(controls_path)
	if !failed: print("PASS mulligan")
	quit(int(failed))
