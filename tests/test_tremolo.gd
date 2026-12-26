extends SceneTree

const Fixture=preload("res://tests/fixture.gd")

const MatchState=preload("res://core/match/match_state.gd")
const AI=preload("res://core/match/opponent.gd")
const C=MatchState.Catalog
var failed=false
var table

func check(ok):
	if !ok:
		failed=true
		push_error("Тремоло ",get_stack())

func fresh():
	var g=MatchState.new()
	g.reset(false,0)
	g.mana=[10,10]
	return g

func paths():
	check(C.related_ids(4)==[4,5,6,7,C.TRIAD,C.BEING_A_DIK] and C.collection_ids().has(4))
	check(C.deck_matches_factions([4],["diks"]))
	for id in C.PATHS:
		check(!C.collection_ids().has(id) and !C.deck_matches_factions([id],["diks"]))
		check(C.related_ids(id)==[id,4])
		var g=fresh()
		check(g.hand[4]==4 and !g.play(4) and !g.play(4,null,0,0))
		check(g.play(4,null,0,id) and g.priority==1 and g.mana[0]==7)
		var unit=g.units[0]
		check(unit.card_id==id and unit.life==C.lookup(id).health)
		check(g.recall(unit) and g.hand.back()==4 and !g.units)
		check(g.spawn(0,4).card_id==4)
	var g=fresh()
	for i in 6: g.spawn(0)
	var old=g.units[2]
	check(!g.play(4,old) and is_same(g.units[2],old) and g.mana[0]==10)
	check(g.play(4,old,0,5) and g.units[2].card_id==5 and g.units.size()==6)

func support():
	var g=fresh()
	var a=g.spawn(0,5)
	var b=g.spawn(0,5)
	var d=g.spawn(0,7)
	for u in [a,b,d]: check(g.enter_combat(u))
	var sim=g.forecast()
	check(!a.barrier and !b.barrier and !d.barrier and d.power==4)
	check(!sim.units[0].barrier and sim.units[1].barrier and sim.units[2].barrier and sim.units[2].power==5)
	check(g.declare_attack(0) and b.barrier and d.barrier and d.power==5)
	check(g.forecast().hp==sim.hp and g.forecast().units[2].power==5)
	check(g.Abilities.damage(b,0)==0 and b.barrier)
	g.Abilities.trigger(g,"attack",a)
	check(g.Abilities.damage(b,1)==0 and !b.barrier)
	check(g.Abilities.damage(b,3)==2 and b.life==2)
	check(g.confirm_blocks(1))
	for pair in g.prepare_combat(): g.hit(pair[0],pair[1])
	g.finish_combat()
	check(g.hp==sim.hp and d.power==5)
	check(g.pass_turn(1) and g.pass_turn(0))
	check(!d.barrier and d.power==4 and d.card_id==7 and b.life==2)

func challenge():
	var g=fresh()
	var a=g.spawn(0,6)
	var b=g.spawn(0,6)
	var ally=g.spawn(0)
	var x=g.spawn(1)
	var y=g.spawn(1)
	y.life=5
	for u in [a,b,ally]: check(g.enter_combat(u))
	check(!g.challenge(ally,x) and !g.challenge(a,x.duplicate()))
	check(g.challenge(a,x) and !g.challenge(b,x))
	check(g.challenge(a,y) and x.lane==-1 and !x.forced)
	check(g.challenge(b,x) and g.enter_combat(a,1))
	check(x.lane==0 and y.lane==1)
	check(g.return_to_bench(b) and x.lane==-1 and y.lane==0)
	check(g.declare_attack(0) and !g.return_to_bench(y))
	check(!g.enter_combat(x,0) and g.enter_combat(x,1) and !g.enter_combat(x,0))
	check(g.confirm_blocks(1) and g.skip_response(0))
	for pair in g.prepare_combat(): g.hit(pair[0],pair[1])
	g.finish_combat()
	check(!y.forced and y.lane==-1)

func strikes():
	for life in [4,6,9]:
		var g=fresh()
		var d=g.spawn(0,7)
		var enemy=g.spawn(1)
		enemy.life=life
		enemy.barrier=life==9
		check(g.enter_combat(d) and g.declare_attack(0))
		check(g.enter_combat(enemy,0) and g.confirm_blocks(1))
		var sim=g.forecast()
		check(g.skip_response(0))
		for pair in g.prepare_combat(): g.hit(pair[0],pair[1])
		check(sim.units==g.units and !enemy.barrier)
		check(d.life==(2 if life==4 else 0) and enemy.life==[0,1,9][[4,6,9].find(life)])
	var g=fresh()
	var lily=g.spawn(0)
	var defender=g.spawn(1,7)
	g.hit(lily,defender)
	check(!lily.life and !defender.life)

func mouse(point,pressed):
	var e=InputEventMouseButton.new()
	e.position=table.to_global(point)
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=pressed
	table._input(e)

func ui():
	table=load("res://table.tscn").instantiate()
	root.add_child(table)
	Fixture.start(table)
	table.set_process_input(false)
	var f=table.field
	var g=f.game
	f.auto_pass=false
	mouse(Vector2(f.hand_x(4,false),f.area.end.y-20),true)
	mouse(Vector2(620,350),false)
	check(f.choice.visible and f.choice.cards.size()==3 and f.busy)
	var key=InputEventKey.new()
	key.keycode=KEY_ESCAPE
	key.pressed=true
	table._input(key)
	# Отмена складывает веер, карта возвращается в руку.
	check(f.choice.stage==f.choice.Stage.LEAVE and g.mana[0]==6)
	f.choice.advance(f.choice.CANCEL_TIME)
	check(!f.busy and !f.choice.visible and g.mana[0]==6 and g.hand.size()==8 and !f.spells.holds(4))
	var start=f.hand[4].position
	f.commit_card(f.hand[4],null)
	# Формы выходят из самой карты, а не из колоды.
	check(f.choice.played.position==start and !f.choice.cards.any(func(c): return c.visible))
	check(f.spells.holds(4) and f.hand_count()==7)
	mouse(f.choice.center(1),true)
	check(f.choice.visible and g.mana[0]==6)
	f.choice.advance(f.choice.arrival())
	check(f.choice.cards[1].position.is_equal_approx(f.choice.center(1)))
	var motion=InputEventMouseMotion.new()
	motion.position=table.to_global(f.choice.center(1))
	table._input(motion)
	check(is_equal_approx(f.choice.cards[1].scale.x,.90))
	f.choice.advance(.05)
	check(f.choice.cards[1].scale.x>.90 and f.choice.cards[1].scale.x<.97)
	mouse(f.choice.center(1),true)
	check(f.choice.stage==f.choice.Stage.LEAVE and g.mana[0]==6)
	var landing=f.choice.landing
	f.choice.advance(f.choice.LEAVE_TIME)
	check(g.group(0).back().card_id==6 and g.mana[0]==3)
	check(g.group(0).back().pos==landing and landing.is_equal_approx(f.destination(g.group(0).back())))
	f.update_turn(1)
	check(f.choice.visible and f.choice.side and f.choice.cards.all(func(c): return c.face_down) and g.mana[1]==4)
	f.choice.advance(f.choice.MERGE+f.choice.STAGGER*.5)
	# Первой раскрывается средняя карта, крайние расходятся следом.
	check(f.choice.flight_progress(1)>0.0 and f.choice.flight_progress(0)==0.0 and f.choice.flight_progress(2)==0.0)
	f.choice.advance(f.choice.arrival())
	# Выбранная карта приподнимается, но все остаются рубашкой вверх.
	f.choice.advance(f.choice.AI_THINK+f.choice.AI_PICK)
	var hidden=func(): return f.choice.cards.all(func(c): return c.face_down)
	check(hidden.call() and f.choice.cards[1].scale.x>f.choice.cards[0].scale.x)
	check(f.choice.card_at(table.to_global(f.choice.center(1)))==null)
	f.choice.advance(f.choice.AI_HOLD)
	check(f.choice.stage==f.choice.Stage.LEAVE and hidden.call())
	# Форма раскрывается только на пути к скамейке.
	f.choice.advance(f.choice.AI_LEAVE*.25)
	check(hidden.call() and f.choice.cards[1].position.y<f.choice.center(1).y)
	f.choice.advance(f.choice.AI_LEAVE*.38)
	check(f.choice.cards.filter(func(c): return !c.face_down).map(func(c): return c.card_id)==[6])
	check(f.choice.whiten_progress()<.1 and is_zero_approx(f.choice.cards[1].skew))
	f.choice.advance(f.choice.AI_LEAVE*.4)
	check(!f.choice.visible and g.group(1).back().card_id==6 and g.mana[1]==1)
	var neutral=g.group(0).back()
	check(f.parts.attack_strength(neutral,0)>0 and f.parts.attack_strength(neutral,0)<1)
	check(g.enter_combat(neutral))
	check(f.parts.attack_strength(neutral,0)==1 and f.parts.attack_strength(neutral,1)==0)
	await create_timer(.4).timeout
	var foe=g.group(1)[0]
	mouse(foe.pos,true)
	mouse(f.FOE_FIGHT.get_center(),false)
	check(foe.forced and foe.lane==0)
	check(f.parts.catch_progress(foe)==0)
	await create_timer(.4).timeout
	mouse(foe.pos,true)
	mouse(f.FOE_BENCH.get_center(),false)
	check(!foe.forced and foe.lane==-1)
	await create_timer(.06).timeout
	check(f.parts.catches.is_empty())

	# Замена через Тремоло: сначала вытесняемый боец, затем форма.
	Fixture.board(f)
	for i in 4: g.spawn(0)
	var old=g.group(0)[3]
	var count=g.hand.size()
	f.pointer=Vector2(640,400)
	f.play(f.hand[4])
	check(f.swap.active() and f.replacement==f.hand[4])
	f.commit_card(f.hand[4],old)
	check(!f.swap.active() and f.choice.visible and f.choice.played.position==f.choice.origin)
	f.choice.advance(f.choice.arrival())
	f.choice.leave(-1)
	f.choice.advance(f.choice.CANCEL_TIME)
	check(is_same(g.group(0)[3],old) and g.hand.size()==count and f.swap.debris.is_empty() and !f.busy)
	f.commit_card(f.hand[4],old)
	f.choice.advance(f.choice.arrival())
	f.choice.leave(C.CHICK)
	check(f.choice.landing==old.pos)
	f.choice.advance(f.choice.LEAVE_TIME)
	check(g.group(0)[3].card_id==C.CHICK and g.group(0).size()==6 and f.swap.debris.size()==1)

	# Соседи расступаются до посадки, подмену карты бойцом скрывает вспышка, герб Стойкости ждёт её.
	Fixture.board(f)
	g.mana=[10,10]
	var neighbour=g.spawn(0)
	f.commit_card(f.hand[g.hand.find(C.TREMOLO)],null)
	f.choice.advance(f.choice.arrival())
	f.choice.leave(C.CHICK)
	var room=f.destination(neighbour)
	var seated=f.choice.cards[f.choice.picked]
	f.choice.advance(f.choice.LEAVE_TIME)
	check(room.is_equal_approx(f.destination(neighbour)) and seated.is_queued_for_deletion())
	check(f.deployment.flash_age==0 and f.deployment.flash_rect.get_center().is_equal_approx(g.group(0).back().pos))
	check(f.parts.armor_progress(g.group(0).back())<0)
	await create_timer(f.deployment.FLASH+.1).timeout
	check(f.deployment.flash_age>=f.deployment.FLASH and f.parts.armor_progress(g.group(0).back())>0)

	# Два отдельных контакта только при выжившем защитнике.
	var impacts=[]
	f.struck.connect(func(_lane,side,_direct): impacts.append(side))
	for shield in [false,true]:
		Fixture.board(f)
		g.mana[1]=0
		var d=g.spawn(0,7)
		check(f.parts.attack_strength(d,0)<1)
		g.group(1)[0].barrier=shield
		check(g.enter_combat(d))
		await f.confirm()
		check(g.phase==g.Phase.RESPONSE and f.parts.attack_strength(d,0)==1)
		f.confirm()
		while f.busy: await process_frame
		check(impacts==([1,0] if shield else [1]))
		impacts.clear()
	Fixture.board(f)
	var armor=g.spawn(0,C.CHICK)
	var foe_dik=g.spawn(1,C.DIK)
	check(g.Combat.impact(g,foe_dik,armor,false)==[foe_dik.power-1] and f.parts.blocks.size()==1)
	armor.barrier=true
	check(g.Combat.impact(g,foe_dik,armor,false)==[0] and f.parts.blocks.size()==1)
	armor.barrier=true
	armor.granted.append("Уязвимость")
	check(f.skill_icons(armor)==["Стойкость","Уязвимость","Щит"])
	check(f.status_layer(armor)==f.shield)

func _initialize(): call_deferred("run")

func run():
	paths()
	support()
	challenge()
	strikes()
	var g=fresh()
	check(AI.choose(g,C.PATHS)==7)
	g.spawn(0,5).life=2
	check(AI.choose(g,C.PATHS)==6)
	Engine.time_scale=3
	await ui()
	if !failed: print("PASS tremolo")
	quit(int(failed))
