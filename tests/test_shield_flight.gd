extends SceneTree

const Fixture=preload("res://tests/fixture.gd")

var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("Наложение Щита ",get_stack())

func _initialize():
	call_deferred("run")

func run():
	var table=load("res://table.tscn").instantiate()
	root.add_child(table)
	Fixture.start(table)
	var field=table.field
	var fx=field.flights
	var g=field.game
	var c=g.Catalog
	for side in 2:
		Fixture.board(field)
		g.round_owner=side
		g.priority=side
		var source=g.group(side)[1] if !side else g.spawn(side,c.CHICK)
		var target=g.spawn(side,c.MAYA) if !side else g.group(side)[0]
		fx.clear_queue()
		check(g.enter_combat(source) and g.enter_combat(target))
		var sim=g.forecast()
		check(sim.units.any(func(u): return u.barrier) and !fx.active and !target.barrier)
		check(g.declare_attack(side) and target.barrier)
		var shields=fx.active.filter(func(f): return f.barrier)
		check(shields.size()==1 and is_same(shields[0].source,source))
		check(!fx.visible_barrier(target) and "Щит" not in field.skill_icons(target))
		fx.advance(.3)
		target.pos+=Vector2(15,0)
		check(fx.endpoint(shields[0])==target.pos)
		fx.advance(.26)
		check(field.status_layer(target)==field.shield and "Щит" in field.skill_icons(target))
		g.Abilities.trigger(g,"attack",source)
		check(fx.visible_barrier(target) and field.skill_icons(target).count("Щит")==1)
		check(g.Abilities.damage(target,1)==0 and !target.barrier)
		check(field.status_layer(target)!=field.shield)
	Fixture.board(field)
	g.deal(0)
	var allies=g.group(0)
	check(g.play(g.hand.find(c.TOGETHER),allies) and !fx.active)
	check(g.confirm_spells(0) and g.skip_response(1) and g.resolve_next())
	check(fx.active.size()==2 and field.status_layer(allies[0])==field.mist)
	for i in 2:
		var flight=fx.active[i]
		check(flight.barrier and flight.bonus==Vector2i(2,2))
		check(is_same(flight.target,allies[i]) and flight.start==Vector2(640,400))
	fx.advance(.45)
	check(field.status_layer(allies[0])==field.mist)
	fx.advance(.10)
	check(field.status_layer(allies[0])==field.shield)
	Fixture.board(field)
	check(!fx.active)
	var fx_break=field.shatter
	var lily=g.group(0)[0]
	var chick=g.spawn(1,c.CHICK)
	lily.barrier=true
	chick.barrier=true
	check(g.enter_combat(lily) and g.declare_attack(0))
	chick.granted.append("Изворотливость")
	check(g.enter_combat(chick,0))
	g.forecast()
	check(!fx_break.effects and lily.barrier and chick.barrier)
	check(g.Combat.impact(g,lily,chick,true)==[0,0])
	check(fx_break.effects.size()==2 and fx_break.flashing(lily) and fx_break.flashing(chick))
	check(!field.parts.blocks and !lily.barrier and !chick.barrier)
	check(field.status_layer(lily)==field.mist and lily.life==3 and chick.life==4)
	field.paused=true
	fx_break._process(1)
	check(fx_break.effects.size()==2)
	field.paused=false
	fx_break._process(.6)
	check(!fx_break.effects)
	chick.barrier=true
	lily.power=0
	check(g.Combat.impact(g,lily,chick,false)==[0] and chick.barrier and !fx_break.effects)
	lily.power=1
	check(g.Combat.impact(g,lily,chick,false)==[0] and fx_break.effects.size()==1)
	Fixture.board(field)
	check(!fx_break.effects)
	g.group(0)[0].barrier=true
	check(g.pass_turn(0) and g.pass_turn(1))
	check(!g.group(0)[0].barrier and !fx_break.effects)
	if !failed: print("PASS shield_flight")
	quit(int(failed))
