extends SceneTree

const Fixture=preload("res://tests/fixture.gd")

var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("Порядок розыгрыша ",get_stack())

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
	field.auto_pass=false
	for side in 2:
		Fixture.board(field)
		g.priority=side
		g.hp[side]=15
		if side: g.enemy_hand.append(c.MAYA)
		g.decks[side].append(c.DEREK)
		var cards=g.enemy_hand if side else g.hand
		var deck=g.decks[side].size()
		check(g.play(cards.rfind(c.MAYA),null,side))
		# Модель закончила сразу, на экране Майя ещё садится на скамейку.
		check(cards.back()==c.DEREK and g.hp[side]==17 and g.decks[side].size()==deck-1)
		check(fx.undrawn_count(side)==1 and fx.visible_reputation(side,17)==15)
		if !side: check(field.away(field.hand.size()-1) and field.hand_count()==field.hand.size()-1)
		field.schedule_turn()
		check(field.busy and field.settling and field.opponent_wait==0)
		# Затем Дерек летит из колоды, лечение ещё не началось.
		fx.advance(fx.LANDING+.01)
		fx.advance(.2)
		check(fx.undrawn_count(side)==0 and fx.active[0].age==0 and fx.active[0].wait>0)
		var progress=fx.fetch_progress(side,null if side else field.hand.back())
		check(progress>0 and progress<1)
		field.update_turn(.01)
		check(field.settling)
		# Репутация меняется последней, только потом продолжается ход.
		fx.advance(fx.FETCH-.2)
		fx.advance(.01)
		check(fx.fetches.is_empty() and fx.visible_reputation(side,17)==15)
		fx.advance(fx.HIT)
		check(fx.visible_reputation(side,17)==17)
		fx.advance(.2)
		field.update_turn(.01)
		check(!field.settling and field.busy==(side==0))
	# Без способностей розыгрыш не задерживает ход.
	Fixture.board(field)
	check(g.play(g.hand.find(c.TRIAD)) and fx.queue_time==0)
	# Начало раунда сбрасывает очередь и открывает все карты.
	Fixture.board(field)
	g.decks[0].append(c.DEREK)
	check(g.play(g.hand.rfind(c.MAYA)) and fx.undrawn_count(0)==1)
	fx.begin_round()
	check(fx.undrawn_count(0)==0 and fx.queue_time==0)
	if !failed: print("PASS play_order")
	quit(int(failed))
