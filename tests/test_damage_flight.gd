extends SceneTree

const Fixture=preload("res://tests/fixture.gd")
const C=Fixture.C
var failed=false
var f
var g
var fx

func check(ok):
	if !ok:
		failed=true
		push_error("Полёт урона ",get_stack())

func _initialize():
	call_deferred("run")

func run():
	var table=load("res://table.tscn").instantiate()
	root.add_child(table)
	Fixture.start(table)
	table.set_process_input(false)
	f=table.field
	f.auto_pass=false
	g=f.game
	fx=f.flights
	await create_timer(.4).timeout
	var target=g.group(1)[0]
	f.spells.select_card(1)
	f.spells.targets.append(target)
	f.spells.complete()
	check(f.busy and target.life==3 and fx.active.size()==1)
	var flight=fx.active[0]
	check(flight.kind==fx.Kind.DAMAGE and flight.start==f.spells.damage_origin(flight.source))
	check(fx.endpoint(flight)==target.pos)
	f.paused=true
	var age=flight.age
	await create_timer(.2).timeout
	check(flight.age==age and target.life==3)
	f.paused=false
	await fx.damage_arrived
	await process_frame
	check(target.life==2 and fx.impacts.size()==1 and fx.impacts[0].amount==1)
	while f.busy: await process_frame
	check(!fx.impacts and !fx.active and !g.pending and g.priority==0)
	for defense in ["Щит","Стойкость","Гибель"]:
		Fixture.board(f)
		g.enemy_hand=[]
		var a=g.group(0)[0]
		target=g.group(1)[0]
		if defense=="Щит": target.barrier=true
		if defense=="Стойкость": target.granted.append(defense)
		if defense=="Гибель": target.life=2
		check(g.enter_combat(a) and g.play(3,target) and g.declare_attack(0))
		check(g.enter_combat(target,0) and g.confirm_blocks(1) and g.skip_response(0))
		var entry=g.stack.back()
		var before=target.life
		f.continue_exchange()
		await create_timer(f.SPELL_HIGHLIGHT+.12).timeout
		check(fx.has_effects_from(entry) and fx.active.back().start==f.spells.icon_pos(0))
		check(target.life==before and !target.stunned and !fx.impacts)
		await fx.damage_arrived
		await process_frame
		check(f.busy and g.stack.is_empty())
		if defense=="Гибель":
			check(!target.stunned and target.life==0 and !f.stun_fx.hits)
		else:
			check(target.stunned and f.stun_fx.holding(target))
			check("Оглушение" not in f.skill_icons(target))
			if defense=="Щит": check(!fx.impacts and !target.barrier and target.life==before)
			else: check(fx.impacts.size()==1 and fx.impacts[0].amount==1 and target.life==before-1)
			await create_timer(.27).timeout
			check(target.pos.distance_to(Vector2(f.lane_x(0),f.FOE_FIGHT.get_center().y))<2)
			await create_timer(.51).timeout
			check("Оглушение" in f.skill_icons(target) and !f.stun_fx.holding(target))
		while f.busy: await process_frame
		check(g.hp[1]==20)
	Fixture.board(f)
	target=g.group(1)[1]
	g.Abilities.stun(g,g.group(0)[0],target)
	await create_timer(.9).timeout
	check("Оглушение" in f.skill_icons(target))
	check(g.pass_turn(0))
	f.pass_side(1)
	check(f.intro.stunned.size()==1 and !target.stunned)
	Fixture.board(f)
	g.hp[0]=1
	g.priority=1
	f.opponent_action()
	check(f.busy and !g.ending and fx.endpoint(fx.active[0])==f.reputation_pos(0))
	while f.busy: await process_frame
	check(g.ending=="Поражение" and !fx.active and !fx.impacts)
	if !failed: print("PASS damage_flight")
	quit(int(failed))
