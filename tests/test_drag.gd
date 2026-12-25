extends SceneTree

const Fixture=preload("res://tests/fixture.gd")

var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("Check failed ",get_stack())


var b
var f
func mouse(p,button=0,down=true):
	var e
	if button:
		e=InputEventMouseButton.new()
		e.pressed=down
		e.button_index=button
	else: e=InputEventMouseMotion.new()
	e.position=b.to_global(p)
	b._input(e)
func drop(p,q):
	mouse(p)
	mouse(p,1)
	mouse(q)
	mouse(q,1,false)
func _initialize(): call_deferred("run")
func run():
	b=load("res://table.tscn").instantiate()
	root.add_child(b)
	Fixture.start(b)
	b.set_process_input(false)
	f=b.field
	f.area=Rect2(0,0,1280,800)
	for i in [0,1,3,5]:
		mouse(Vector2(f.hand_x(i,false),777))
		check(f.hover==i)
		mouse(Vector2(f.hand_x(i,true),565))
		check(f.hover==i)
		mouse(Vector2(f.hand_x(i,true),563))
		check(f.hover==-1)
	var key=InputEventKey.new()
	key.pressed=true
	key.physical_keycode=KEY_A
	b._input(key)
	check(f.game.group(0,true).size()==2 and f.game.attack_available)
	key.physical_keycode=KEY_S
	b._input(key)
	check(f.game.group(0,true).is_empty() and f.game.attack_available)
	await create_timer(.35).timeout
	mouse(Vector2(f.hand_x(0,false),777),1)
	var c=f.hand[0]
	for y in [755,700,661,610,598,597,560,498,441,566,599]:
		mouse(Vector2(305,y))
		check(f.bench_slot==(2 if y<598 else -1))
		await create_timer(.28).timeout
		check(absf(c.position.y-y)<2)
		check(f.game.group(0).size()==2 and f.game.mana[0]==6)
	mouse(Vector2(305,661),1,false)
	check(f.hand.size()==8 and f.game.mana[0]==6)
	mouse(Vector2(f.hand_x(0,false),777),1)
	mouse(Vector2(305,262))
	check(f.bench_slot==2)
	await create_timer(.35).timeout
	mouse(Vector2(305,262),1,false)
	# Сначала карта выходит в центр, модель меняется только после посадки.
	check(f.busy and f.deployment.active() and f.spells.holds(0) and f.hand_count()==7)
	check(f.hand.size()==8 and f.game.mana[0]==6 and f.game.group(0).size()==2)
	await create_timer(f.deployment.RISE+f.deployment.HOLD*.5).timeout
	check(f.deployment.card.position.distance_to(f.deployment.CENTER)<1)
	var seat=f.deployment.seat()
	while f.deployment.active(): await process_frame
	check(f.game.group(0).back().pos.distance_to(seat)<1)
	check(f.hand.size()==7 and f.game.mana[0]==2)
	check(f.game.group(0).size()==3)
	while f.busy: await process_frame
	await create_timer(.35).timeout
	mouse(Vector2(523,661),1)
	var unit=f.drag
	for point in [Vector2(510,590), Vector2(440,495), Vector2(640,400), Vector2(305,240), Vector2(210,225), Vector2(1068,540)]:
		mouse(point)
		check(f.fight_slot==0 and unit.lane==-1)
		await create_timer(.33).timeout
		check(unit.pos.distance_to(point)<2)
	for point in [Vector2(1092,127), Vector2(640,132), Vector2(640,660), Vector2(1150,400)]:
		mouse(point)
		check(f.fight_slot==-1)
	mouse(Vector2(1092,127),1,false)
	check(unit.lane==-1)
	await create_timer(.4).timeout
	drop(unit.pos,Vector2(640,265))
	check(unit.lane==0 and unit.side==0)
	await create_timer(.35).timeout
	mouse(f.game.group(0)[0].pos,1)
	mouse(Vector2(264,488))
	check(f.fight_slot==1)
	await create_timer(.35).timeout
	mouse(Vector2(264,488),2)
	check(f.fight_slot==-1 and f.game.group(0,true).size()==1)
	await create_timer(.35).timeout
	drop(f.game.group(0)[0].pos,Vector2(264,488))
	for i in 3: f.game.spawn(0)
	mouse(Vector2.ZERO)
	await create_timer(.35).timeout
	mouse(Vector2(f.hand_x(1,false),780),1)
	check(f.drag==null and f.warning.modulate.a==1 and f.hand.size()==7)
	await create_timer(.35).timeout
	mouse(Vector2(0,0))
	await create_timer(.35).timeout
	for i in 4:
		drop(f.game.group(0)[0].pos,Vector2(286,475))
		await create_timer(.21).timeout
	check(f.game.group(0,true).size()==6)
	await create_timer(.35).timeout
	var first=f.game.group(0,true).filter(func(u): return u.lane==0)[0]
	mouse(first.pos)
	await create_timer(.35).timeout
	mouse(first.pos,2)
	check(b.viewing==0)
	mouse(first.pos,2)
	var last=f.game.unit_at_lane(0,5)
	mouse(first.pos,1)
	mouse(last.pos)
	check(f.fight_slot==5 and f.lane_count()==6)
	mouse(last.pos,2)
	check(first.lane==0 and last.lane==5)
	drop(first.pos,last.pos)
	check(first.lane==5 and last.lane==0)
	await create_timer(.35).timeout
	drop(first.pos,Vector2(320,650))
	check(first.lane==-1 and is_same(f.game.group(0)[0],first))
	Fixture.board(f)
	f.game.round_owner=1
	f.game.phase=f.game.Phase.BLOCK
	f.game.group(1)[0].lane=0
	await create_timer(.35).timeout
	f.game.group(1,true)[0].lane=-1
	f.game.group(0)[0].lane=0
	f.game.round_owner=0
	f.game.phase=f.game.Phase.ACTION
	await create_timer(.35).timeout
	f.game.group(0,true)[0].lane=-1
	f.game.group(1)[0].lane=0
	f.game.round_owner=1
	f.game.phase=f.game.Phase.BLOCK
	await create_timer(.35).timeout
	check(f.can_enter(f.game.group(0)[0]))
	check(!f.can_enter(f.game.group(1)[0]))
	drop(f.game.group(0)[0].pos,Vector2(640,495))
	await create_timer(.35).timeout
	mouse(f.game.group(0)[0].pos,1)
	check(!f.can_enter(f.game.group(0)[0]))
	check(f.drag==null and f.warning.modulate.a==1)
	await create_timer(.35).timeout
	# Дальше много ожиданий, ускоряем время, чтобы уложиться в лимит кадров.
	Engine.time_scale=2
	Fixture.board(f)
	for i in 4: f.game.spawn(0)
	await create_timer(.4).timeout
	var old=f.game.group(0)[3]
	var neighbor=f.game.group(0)[4]
	var card=f.hand[0]
	var kept=f.hand[1]
	mouse(Vector2(f.hand_x(0,false),777),1)
	mouse(Vector2(630,400))
	check(f.swap_ready and f.bench_slot==-1)
	mouse(Vector2(630,400),1,false)
	check(f.replacement==card and f.game.mana[0]==6 and f.game.priority==0)
	# Карта лежит в центре, а не в руке. Промах и кнопка ничего не меняют.
	check(f.swap.holds(0) and f.hand_count()==7 and f.action()=="Выбрать цель")
	mouse(Vector2(250,300),1)
	mouse(f.BUTTON,1)
	check(f.replacement==card and f.swap.active() and f.game.priority==0)
	# Щелчок по самой карте возвращает её в руку.
	await create_timer(.35).timeout
	mouse(f.swap.CENTER,1)
	check(f.replacement==null and !f.swap.active() and f.hand_count()==8)
	await create_timer(.35).timeout
	drop(Vector2(f.hand_x(0,false),777),Vector2(630,400))
	check(f.replacement==card)
	mouse(old.pos,2)
	check(f.replacement==null and f.hand.size()==8 and f.game.mana[0]==6)
	check(is_same(old,f.game.group(0)[3]))
	await create_timer(.35).timeout
	drop(Vector2(f.hand_x(0,false),777),Vector2(630,400))
	mouse(old.pos,1)
	mouse(old.pos,1,false)
	# До посадки карты модель не меняется.
	check(f.busy and f.swap.falling and is_same(f.game.group(0)[3],old) and f.game.mana[0]==6)
	while f.swap.active(): await process_frame
	check(f.swap.debris.size()==1 and is_same(f.swap.debris[0].unit,old))
	check(f.game.group(0)[3].pos.distance_to(old.pos)<1)
	check(f.hand.size()==7 and f.hand[0]==kept and f.game.hand[0]==1)
	check(f.game.mana[0]==2 and f.busy and f.game.priority==1)
	check(!is_same(f.game.group(0)[3],old) and is_same(f.game.group(0)[4],neighbor))
	check(f.game.group(0).size()==6 and f.game.history.back().event=="replace")
	while f.busy: await process_frame
	# Соперник сначала показывает карту и вытесняемого бойца.
	Fixture.board(f)
	check(f.swap.debris.is_empty())
	for i in 4: f.game.spawn(1)
	f.game.enemy_hand[0]=f.game.Catalog.DEREK
	f.game.attack_available=false
	f.game.mana[1]=6
	f.game.priority=1
	f.busy=true
	var hurt=f.game.group(1)[4]
	hurt.life-=1
	f.game.enemy_hand=f.game.enemy_hand.filter(func(kind): return kind!=f.game.Catalog.SNOW)
	f.opponent_action()
	check(f.swap.active() and f.swap.side==1 and is_same(f.swap.target,hurt) and is_same(f.game.group(1)[4],hurt))
	while f.swap.active(): await process_frame
	check(f.game.group(1)[4].card_id==f.game.Catalog.DEREK and f.game.group(1).size()==6)
	check(f.game.history.back().event=="replace" and f.game.priority==0)
	Fixture.board(f)
	f.game.round_owner=1
	f.game.priority=1
	f.game.spawn(1,f.game.Catalog.NEUTRAL)
	for enemy in f.game.group(1): f.game.enter_combat(enemy)
	check(f.game.declare_attack(1))
	await create_timer(.4).timeout
	var defenders=f.game.group(0)
	drop(defenders[0].pos,Vector2(f.lane_x(2),275))
	await create_timer(.3).timeout
	drop(defenders[1].pos,Vector2(f.lane_x(1),490))
	await create_timer(.3).timeout
	check(defenders[0].lane==2 and defenders[1].lane==1)
	drop(defenders[0].pos,defenders[1].pos)
	await create_timer(.3).timeout
	check(defenders[0].lane==1 and defenders[1].lane==2)
	drop(defenders[0].pos,Vector2(640,650))
	await create_timer(.3).timeout
	check(defenders[0].lane==-1 and defenders[1].lane==2)
	drop(defenders[0].pos,Vector2(f.lane_x(1),490))
	await create_timer(.3).timeout
	await f.confirm()
	while f.busy: await process_frame
	check(f.game.hp[0]==15 and f.game.group(0).size()==1)
	check(f.game.turn==6 and f.game.can_act(0))
	# Уязвимого врага можно перетащить к обычному атакующему и освободить.
	Fixture.board(f)
	f.game.mana[1]=0
	check(f.game.play(0) and f.game.pass_turn(1))
	var target=f.game.group(1)[0]
	var derek=f.game.group(0)[1]
	check(f.game.enter_combat(derek))
	# Сначала Лили садится на скамейку, потом летит эмблема.
	await create_timer(1.1).timeout
	check(f.skill_icons(target)==["Изворотливость","Уязвимость"])
	drop(target.pos,f.FOE_FIGHT.get_center())
	check(target.forced and target.lane==0)
	await create_timer(.4).timeout
	drop(target.pos,f.FOE_BENCH.get_center())
	check(!target.forced and target.lane==-1)
	if !failed: print("PASS drag")
	quit(int(failed))
