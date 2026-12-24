extends SceneTree

const Fixture=preload("res://tests/fixture.gd")

var failed=false
var field

func check(ok):
	if !ok:
		failed=true
		push_error("Check failed ",get_stack())

func key(code,pressed=true):
	var event=InputEventKey.new()
	event.keycode=code
	event.pressed=pressed
	field.handle(event)

func _initialize():
	call_deferred("run")

func snapshot(g):
	return [g.units,g.hand,g.enemy_hand,g.decks,g.mana,g.reserve,g.history,g.hp,g.excess_damage,
		g.priority,g.phase,g.attack_available,g.stack,g.pending,g.passed].duplicate(true)

func run():
	var table=load("res://table.tscn").instantiate()
	root.add_child(table)
	Fixture.start(table)
	table.set_process_input(false)
	field=table.field
	field.auto_pass=false
	var g=field.game
	var a=g.group(0)
	var foe=g.group(1)[0]
	check(g.play(3,foe))
	var before=snapshot(g)
	var result=g.forecast()
	check(result.units[0].power==2 and result.units[2].stunned)
	check(snapshot(g)==before and is_same(g.pending[0].targets[0],foe))
	check(g.enter_combat(a[0]) and g.enter_combat(a[1]))
	check(g.forecast().hp[1]==16 and field.token_position().y>400)
	g.hp[1]=3
	before=snapshot(g)
	check(g.forecast().displayed_hp[1]==-1 and snapshot(g)==before)
	g.hp[1]=10
	check(g.declare_attack(0) and !g.attack_available)
	check(g.enter_combat(foe,0) and g.play(3,a[0],1) and g.confirm_blocks(1))
	g.hp[1]=1
	check(g.forecast().displayed_hp[1]==0)
	g.hp[1]=1
	before=snapshot(g)
	key(KEY_TAB)
	field.update_indicators(0)
	result=field.prediction
	check(result.ending=="Победа" and result.hp[1]==0)
	check(result.displayed_hp[1]==0)
	check(result.units[0].stunned and result.units[2].stunned and result.units[2].life==1)
	check(snapshot(g)==before)
	key(KEY_TAB,false)
	field.update_indicators(0)
	check(field.prediction==null)
	field.pointer=field.EYE
	field.update_indicators(0)
	check(field.prediction!=null and snapshot(g)==before)
	field.pointer=Vector2.ZERO
	key(KEY_SPACE)
	check(g.phase==g.Phase.RESOLVING)
	before=snapshot(g)
	key(KEY_SPACE)
	check(snapshot(g)==before)
	while field.busy: await process_frame
	check(g.ending==result.ending and g.hp==result.hp and field.action()=="В меню")
	check(g.displayed_hp(1)==result.displayed_hp[1])
	field.reset()
	check(field.mulligan.visible and g.phase==g.Phase.MULLIGAN)
	Fixture.keep_hand(field)
	check(field.intro!=null and g.turn==1)
	before=snapshot(g)
	key(KEY_SPACE)
	check(snapshot(g)==before)
	Fixture.board(field)
	field.spells.select_card(3)
	check(field.action()=="Выбрать цель")
	key(KEY_SPACE)
	check(field.spells.selected==3)
	key(KEY_ESCAPE)
	check(field.action()=="Пас" and !g.passed)
	key(KEY_SPACE)
	check(field.action()=="Ход соперника" and g.passed)
	field.opponent_wait=0
	field.busy=false
	field.pass_side(1)
	check(field.intro!=null and field.token_position().y>400)
	field.intro.elapsed=1.1
	check(field.token_position().y<400 and g.attack_available and g.priority==1)
	if !failed: print("PASS forecast")
	quit(int(failed))
