extends SceneTree

const Fixture=preload("res://tests/fixture.gd")

var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("Усиление ",get_stack())

func _initialize():
	call_deferred("run")

func run():
	var table=load("res://table.tscn").instantiate()
	root.add_child(table)
	Fixture.start(table)
	var field=table.field
	var g=field.game
	var fx=field.flights
	var c=g.Catalog
	for side in 2:
		Fixture.board(field)
		var josy=g.spawn(side,c.JOSY)
		var derek=g.group(side)[1]
		# Здоровья у Джози больше, поэтому самым слабым остаётся Дерек.
		josy.life=4
		check(g.pass_turn(0))
		field.pass_side(1)
		check(field.intro!=null and fx.active.size()==1)
		var flight=fx.active[0]
		check(is_same(flight.source,josy) and is_same(flight.target,derek))
		check(derek.power==2 and derek.life==4)
		fx.advance(1)
		check(flight.age==0 and fx.visible_stats(derek,Vector2i(2,4))==Vector2i(1,3))
		field.update_turn(field.RoundIntro.END+1)
		check(field.intro==null)
		fx.advance(fx.landing_age(flight)-.02)
		check(fx.visible_stats(derek,Vector2i(2,4))==Vector2i(1,3))
		fx.advance(.04)
		check(fx.visible_stats(derek,Vector2i(2,4))==Vector2i(2,4))
		var cell=field.unit_stat_cell(derek,0)
		check(cell.end.x==derek.pos.x and (cell.get_center().y>derek.pos.y)==bool(side))
		fx.advance(1)
		check(!fx.active)
		g.Abilities.trigger(g,"round_start",josy)
		check(is_same(fx.active[0].target,josy) and fx.active[0].age==fx.SPLIT)
		fx.advance(fx.RISE_HIT+.01)
		check(fx.visible_stats(josy,Vector2i(3,3))==Vector2i(3,3))
	# Конец раунда: прибавка спадает той же анимацией уже во время смены раунда.
	Fixture.board(field)
	g.enemy_hand.clear()
	var ally=g.group(0)[0]
	var base=Vector2i(ally.power,ally.life)
	g.Abilities.boost(g,{"speed":"Взрывное","side":0},ally,2,1)
	fx.active.clear()
	var heard=[]
	field.sounds.played.connect(func(kind): if kind in ["buff","debuff"]: heard.append(kind))
	g.passed=true
	field.pass_side(0)
	var fade=fx.active.filter(func(f): return f.has("fade"))
	check(field.intro!=null and fade.size()==1 and fade[0].bonus==Vector2i(-2,-1))
	check(Vector2i(ally.power,ally.life)==base and fx.visible_stats(ally,base)==base+Vector2i(2,1))
	fx.advance(fx.FADE_WAIT)
	# Число меняется на самом громком месте записи снятия.
	fx.advance(fx.FALL_HIT-.05)
	check(fx.visible_stats(ally,base)==base+Vector2i(2,1) and heard==["debuff"])
	fx.advance(.07)
	check(field.intro!=null and fx.visible_stats(ally,base)==base)
	fx.advance(1)
	check(!fx.active.any(func(f): return f.has("fade")) and heard==["debuff"])
	# Двое усиленных одновременно звучат один раз.
	Fixture.board(field)
	heard.clear()
	for u in g.group(0): g.Abilities.boost(g,{"speed":"Взрывное","side":0},u,1,1)
	for i in 8: fx.advance(.2)
	check(heard==["buff"])
	# Безмолвие снимает дарованное так же.
	Fixture.board(field)
	ally=g.group(0)[0]
	g.Abilities.boost(g,{"speed":"Взрывное","side":0},ally,1,1,true)
	fx.active.clear()
	g.Abilities.silence(g,{"card_id":c.LOW_BLOW},ally)
	check(fx.active.size()==1 and fx.active[0].bonus==Vector2i(-1,-1))
	fx.active.clear()
	Fixture.board(field)
	var allies=g.group(0)
	g.Abilities.boost(g,{"speed":"Взрывное","side":0},allies[0],1,1)
	check(fx.active[0].bonus==Vector2i(1,1) and fx.charging_spell()!=null)
	fx.advance(1.6)
	g.add_to_hand(0,c.TOGETHER,"draw")
	check(g.play(g.hand.size()-1,allies))
	check(g.forecast().units[0].power==5 and !fx.active)
	check(g.confirm_spells(0) and g.skip_response(1) and g.resolve_next())
	check(fx.active.size()==2)
	for i in 2:
		var flight=fx.active[i]
		check(flight.start==Vector2(640,400) and flight.bonus==Vector2i(2,2))
		check(is_same(flight.target,allies[i]))
		allies[i].pos+=Vector2(80,0)
		check(fx.endpoint(flight)==allies[i].pos)
	Fixture.board(field)
	check(!fx.active)
	if !failed: print("PASS boost_flight")
	quit(int(failed))
