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
		# Эмблема без разрыва уходит с портрета на место значка в плашке.
		fx.advance(fx.SPLIT+.001-shields[0].age)
		check(fx.docking(shields[0]) and fx.dock_point(shields[0]).distance_to(field.unit_center(target))<1)
		fx.advance(fx.landing_age(shields[0])-.002-shields[0].age)
		check(fx.docking(shields[0]) and !fx.visible_barrier(target))
		var spot=fx.dock_point(shields[0])
		fx.advance(.01)
		check(!fx.docking(shields[0]) and fx.visible_barrier(target))
		var icons=field.skill_icons(target)
		check(spot.distance_to(field.icon_rect(target,field.unit_center(target),icons.find("Щит"),icons.size()).get_center())<1)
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
	# Эмблема садится вместе с числом, на ударе записи.
	var seat=fx.active[0]
	fx.advance((fx.landing_age(seat)-seat.age)*seat.duration_scale-.05)
	check(field.status_layer(allies[0])==field.mist)
	fx.advance(.10)
	check(field.status_layer(allies[0])==field.shield)
	Fixture.board(field)
	check(!fx.active)
	var brackets=field.shield
	var lily=g.group(0)[0]
	var chick=g.spawn(1,c.CHICK)
	lily.barrier=true
	chick.barrier=true
	check(g.enter_combat(lily) and g.declare_attack(0))
	chick.granted.append("Изворотливость")
	check(g.enter_combat(chick,0))
	g.forecast()
	check(!brackets.breaking() and lily.barrier and chick.barrier)
	check(g.Combat.impact(g,lily,chick,true)==[0,0])
	check(brackets.breaking().size()==2 and brackets.blocking() and brackets.flashing(lily) and brackets.flashing(chick))
	check(!field.parts.blocks and !lily.barrier and !chick.barrier)
	check(field.status_layer(lily)==field.mist and lily.life==3 and chick.life==4)
	brackets.advance(.6)
	# Улетевшие скобы целиком помещаются в свой прямоугольник.
	brackets.refresh()
	for i in 2:
		var e=brackets.effects[i]
		for j in 4:
			var place=brackets.corners(e)[j]
			var spot=e.center+e.half*Vector2(-1 if j%2==0 else 1,-1 if j<2 else 1)+Vector2(place.x,place.y)
			check(brackets.views[i].get_rect().grow(-60).has_point(spot))
	# Скобы ещё горят, но следующее действие уже не ждёт.
	check(brackets.breaking().size()==2 and !brackets.blocking())
	brackets.advance(.7)
	check(!brackets.effects)
	chick.barrier=true
	lily.power=0
	check(g.Combat.impact(g,lily,chick,false)==[0] and chick.barrier and !brackets.breaking())
	lily.power=1
	check(g.Combat.impact(g,lily,chick,false)==[0] and brackets.breaking().size()==1)
	Fixture.board(field)
	check(!brackets.effects)
	# Посадка не сдвигает карту вбок, левые и правые скобы движутся зеркально.
	for row in [0,1]:
		var unit=g.group(0)[row]
		if row: check(g.enter_combat(unit))
		unit.barrier=true
		for i in 50:
			brackets.advance(1/60.0)
			var set_of=brackets.corners(brackets.find(unit))
			for j in [0,2]: check(is_equal_approx(set_of[j].x,-set_of[j+1].x) and is_equal_approx(set_of[j].y,set_of[j+1].y))
			check(brackets.push(unit).x==0)
		check(brackets.squash(unit)>.999 and brackets.corners(brackets.find(unit)).all(func(v): return v==Vector4(0,0,0,1)))
	Fixture.board(field)
	# В конце раунда и при Безмолвии скобы опадают, а не разлетаются.
	var held=g.group(0)[0]
	held.barrier=true
	g.group(0)[1].barrier=true
	brackets.advance(1)
	check(brackets.effects.size()==2)
	# В прогнозе скобы видны сразу и только у тех, кто сохранит Щит.
	field.prediction=g.forecast()
	field.prediction.units[0].barrier=false
	field.prediction.units[2].barrier=true
	check(brackets.shown().size()==2 and brackets.effects.size()==2)
	field.prediction=null
	g.Abilities.silence(g,held,held)
	brackets.advance(.01)
	check(brackets.effects[0].expire and !brackets.effects[1].expire and !brackets.blocking())
	check(g.pass_turn(0) and g.pass_turn(1))
	brackets.advance(.01)
	check(!g.group(0)[1].barrier and !brackets.breaking() and brackets.effects.all(func(e): return e.expire))
	brackets.advance(.8)
	check(!brackets.effects)
	if !failed: print("PASS shield_flight")
	quit(int(failed))
