extends SceneTree

const Fixture=preload("res://tests/fixture.gd")

const C=preload("res://cards/catalog.gd")
const TEST_ID=97
var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("Восстановление Репутации ",get_stack())

func _initialize():
	call_deferred("run")

func run():
	var table=load("res://table.tscn").instantiate()
	root.add_child(table)
	Fixture.start(table)
	var field=table.field
	var g=field.game
	var fx=field.flights
	var data=Fixture.spell_fixture("Восстановление Репутации",0)
	C._cards[TEST_ID]=data
	data.heal=3
	for side in 2:
		for before in [18,19,20]:
			Fixture.board(field)
			g.priority=side
			g.hp[side]=before
			g.add_to_hand(side,C.MAYA,"draw")
			check(g.play((g.enemy_hand if side else g.hand).size()-1,null,side))
			check(g.hp[side]==20 and fx.visible_reputation(side,20)==before)
			if before==20:
				check(!fx.active)
				continue
			var flight=fx.active[0]
			check(flight.amount==20-before and is_same(flight.source,g.units.back()))
			# Лечение ждёт посадку Майи и карту Дерека.
			check(flight.wait>=fx.LANDING)
			fx.advance(flight.wait)
			fx.advance(.15)
			check(flight.start==g.units.back().pos)
			check(fx.path_point(flight,1)==field.reputation_pos(side))
			fx.advance(.41)
			check(fx.visible_reputation(side,20)==20)
			fx.advance(.7)
			check(!fx.active)
		for speed in ["Быстрое","Медленное","Взрывное"]:
			Fixture.board(field)
			data.speed=speed
			g.priority=side
			g.hp[side]=13
			var cards=g.enemy_hand if side else g.hand
			for i in 2: g.add_to_hand(side,TEST_ID,"draw")
			check(g.play(cards.size()-1,null,side))
			if speed!="Взрывное":
				check(g.forecast().hp[side]==16 and !fx.active and g.hp[side]==13)
				check(g.cancel_spell(0) and !fx.active)
				check(g.play(cards.size()-1,null,side))
				check(g.confirm_spells(side) and g.skip_response(1-side) and g.resolve_next())
			else:
				check(fx.charging_spell()!=null)
			check(fx.active[0].start==Vector2(640,400) and fx.endpoint(fx.active[0])==field.reputation_pos(side))
			check(g.hp[side]==16 and fx.visible_reputation(side,16)==13)
			fx.advance(.31)
			if speed=="Взрывное":
				check(g.play(cards.size()-1,null,side))
				fx.advance(.26)
				check(g.hp[side]==19 and fx.visible_reputation(side,19)==16)
			fx.advance(.4)
			check(fx.visible_reputation(side,g.hp[side])==g.hp[side])
	Fixture.board(field)
	check(!fx.active)
	C._cards.erase(TEST_ID)
	if !failed: print("PASS healing_flight")
	quit(int(failed))
