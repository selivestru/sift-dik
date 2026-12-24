extends SceneTree

const Fixture=preload("res://tests/fixture.gd")

var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("Check failed ",get_stack())


var b
var f
var hits=[]
func _initialize(): call_deferred("run")
func record(lane,side,direct):
	hits.append([lane,side,direct])
	print(hits.back()," hp ",f.game.hp)
	check(is_equal_approx(f.contact.x,f.lane_x(lane)))
	if direct:
		check(f.contact.y==(f.FOE_FIGHT.position.y if side else f.FIGHT.end.y))
	else:
		check(f.contact.y==400)
		check(f.victim.life==0)
		check(f.striker.life==(3 if lane==1 else 0))
	if side==1:
		check(f.game.group(0,true).size()==3)
		if direct: check(f.game.hp[1]==16)
		else: check(f.game.hp[1]==20)
func run():
	b=load("res://table.tscn").instantiate()
	root.add_child(b)
	Fixture.start(b)
	b.set_process_input(false)
	f=b.field
	f.struck.connect(record)
	var a=f.game.group(0)
	a[0].lane=0
	f.game.group(1)[0].power=3
	a[1].lane=1
	a[1].power=3
	a[1].life=4
	f.game.spawn(0,f.game.Catalog.NEUTRAL).lane=2
	await create_timer(.4).timeout
	var defenders=f.game.group(1)
	var second_start=defenders[1].pos
	f.confirm()
	check(f.busy and f.game.phase==f.game.Phase.BLOCK)
	await create_timer(f.FORMATION_MOVE*.5).timeout
	check(defenders[0].pos.y>132 and defenders[1].pos==second_start)
	check(f.busy and f.game.phase==f.game.Phase.BLOCK)
	while f.busy: await process_frame
	check(f.game.phase==f.game.Phase.RESPONSE and f.action()=="Начать бой")
	f.confirm()
	await create_timer(.41).timeout
	check(f.strike_offset.y>0 and f.victim!=null)
	while f.busy: await process_frame
	check(hits==[[0,1,false],[1,1,false],[2,1,true]])
	check(f.game.group(0).size()==2 and f.game.group(0,true).is_empty())
	check(a[1].life==3 and absf(a[1].pos.y-668)<2)
	check(f.game.turn==6 and !f.game.attack_available and !f.game.defending)
	check(f.game.priority==0 and f.game.group(1).size()==1)
	check(!f.can_enter(a[1]))
	f.confirm()
	check(f.busy and f.game.turn==6)
	await create_timer(.95).timeout
	check(f.intro!=null and f.game.turn==7 and !f.hand.back().visible)
	check(f.intro.energy(0,f.game.mana[0])==6 and !f.game.defending)
	await create_timer(2.0).timeout
	check(f.busy and f.hand.back().visible and !f.game.defending)
	check(f.intro.energy(0,f.game.mana[0])==7)
	while f.busy: await process_frame
	check(f.game.turn==7 and f.game.defending)
	check(f.game.group(1,true)[0].card_id==f.game.Catalog.DIK and f.game.group(1,true)[0].power==5 and f.game.history.back().event=="attack")
	check(f.hand.size()==f.game.hand.size())
	f.game.hp[0]=3
	await f.confirm()
	check(hits.back()==[0,0,true] and f.game.hp[0]==0 and f.game.ending=="Поражение")
	check(f.game.displayed_hp(0)==-2)
	# Дальше точные тайминги не проверяются, поэтому ускоряем показ заклинаний соперника.
	Engine.time_scale=4
	# Начинаем со стороны игрока, чтобы длительность сценария не зависела от жеребьёвки.
	seed(2)
	f.reset()
	Fixture.keep_hand(f)
	check(f.game.displayed_hp(0)==20)
	check(f.busy and !f.hand.back().visible)
	var click=InputEventMouseButton.new()
	click.pressed=true
	click.button_index=MOUSE_BUTTON_LEFT
	click.position=b.to_global(f.BUTTON)
	b._input(click)
	# Щелчок во время раздачи не ускоряет её и не делает ход.
	var elapsed=f.intro.elapsed
	await process_frame
	check(f.intro.elapsed-elapsed<=Engine.time_scale/60.0+.001 and f.game.turn==1 and !f.game.passed)
	while f.busy: await process_frame
	check(f.game.turn==1 and f.hand.back().visible)
	check(f.hand.size()==5 and f.game.hand.size()==5 and f.game.priority==0)
	for i in 4:
		if f.game.turn>=3: break
		f.confirm()
		while f.busy: await process_frame
	check(f.game.turn==3 and f.hand.size()==7 and f.game.hand.size()==7)
	for i in f.hand.size():
		check(f.hand[i].data==f.game.Catalog.lookup(f.game.hand[i]))
	Fixture.board(f)
	f.game.mana[1]=0
	f.pointer=Vector2(600,400)
	f.bench_slot=2
	f.play(f.hand[0])
	f.cancel()
	while f.busy: await process_frame
	check(f.hand.size()==7 and f.game.hand.size()==7)
	check(f.action()=="Завершить раунд")
	f.auto_pass=false
	seed(2)
	f.reset()
	Fixture.keep_hand(f)
	await create_timer(3.8).timeout
	check(f.game.turn==1 and !f.busy and !f.auto_wait)
	# Убираем доступную цель для автопаса первых двух раундов:
	# снежок можно применить даже на пустом столе.
	for i in f.game.hand.size():
		f.game.hand[i]=f.game.Catalog.DEREK
		f.hand[i].setup(f.game.Catalog.DEREK)
	f.game.decks[0][0]=f.game.Catalog.DEREK
	f.auto_pass=true
	f.schedule_turn()
	for i in 540:
		if f.game.turn==3 and !f.busy: break
		await process_frame
	check(f.game.turn==3 and f.game.can_act(0) and !f.auto_wait)
	check(f.hand.size()==7 and f.game.hand.size()==7)
	Fixture.board(f)
	for i in 4: f.game.spawn(1)
	var wounded=f.game.group(1)[2]
	wounded.life=1
	f.confirm()
	while f.busy: await process_frame
	check(f.game.group(1).size()==6 and !is_same(f.game.group(1)[2],wounded))
	check(f.game.history.back().event=="replace" and !f.game.passed)
	if !failed: print("PASS combat")
	quit(int(failed))
