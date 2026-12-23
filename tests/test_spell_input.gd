extends SceneTree

var failed=false
var board
var field
var g

func check(ok):
	if !ok:
		failed=true
		push_error("Check failed ",get_stack())

func click(p,button=MOUSE_BUTTON_LEFT):
	var e=InputEventMouseButton.new()
	e.button_index=button
	e.position=field.to_global(p)
	e.pressed=true
	board._input(e)
	e.pressed=false
	board._input(e)

func card(i):
	click(Vector2(field.hand_x(i,false),field.area.end.y-18))

func _initialize(): call_deferred("run")

func run():
	board=load("res://table.tscn").instantiate()
	root.add_child(board)
	board.set_process_input(false)
	field=board.field
	g=field.game
	var spells=field.spells
	await create_timer(.5).timeout
	for index in [1,3,5]:
		var view=field.hand[index]
		check(view.spell and view.data.factions.size()==1)
	var allies=g.group(0)
	card(1)
	check(spells.selected==1 and field.drag==null)
	click(g.group(1)[0].pos)
	check(spells.selected==1 and g.reserve[0]==2)
	click(Vector2.ZERO,MOUSE_BUTTON_RIGHT)
	check(spells.selected<0 and g.hand.size()==8)
	card(5)
	click(allies[0].pos)
	check(g.pending.size()==1 and g.pending[0].speed=="Медленное")
	click(spells.icon_pos(0))
	click(allies[1].pos)
	check(is_same(g.pending[0].targets[0],allies[1]))
	click(spells.icon_pos(0),MOUSE_BUTTON_RIGHT)
	check(!g.pending and g.reserve[0]==2 and g.hand.size()==8)
	card(5)
	click(allies[0].pos)
	card(3)
	click(allies[1].pos)
	check(g.pending.size()==2 and g.mana[0]==4)
	var esc=InputEventKey.new()
	esc.keycode=KEY_ESCAPE
	esc.pressed=true
	board._input(esc)
	check(!g.pending and g.mana[0]==6 and g.reserve[0]==2)
	card(5)
	click(allies[0].pos)
	card(3)
	click(allies[1].pos)
	click(field.BUTTON)
	check(field.busy and g.hand.size()==6 and field.hand.size()==6)
	await create_timer(.8).timeout
	check(g.stack.size()==3 and field.action()=="Пропустить" and !field.busy)
	card(1)
	click(allies[0].pos)
	check(allies[0].power==5 and field.hand.size()==5 and g.priority==0)
	click(field.BUTTON)
	check(field.busy)
	await create_timer(1.65).timeout
	check(g.group(1)[0].power==5 and allies[0].power==8 and allies[1].power==4)
	check(g.stack.is_empty() and g.priority==1 and g.turn==6)
	while field.busy: await process_frame
	check(g.hand.size()==field.hand.size())
	for i in g.hand.size(): check(field.hand[i].data==g.Catalog.lookup(g.hand[i]))
	field.reset(true)
	await create_timer(.4).timeout
	allies=g.group(0)
	g.enter_combat(allies[0])
	card(3)
	click(allies[1].pos)
	check(field.action()=="Атаковать")
	click(field.BUTTON)
	check(g.stack.size()==2 and field.action()=="Пропустить")
	click(field.BUTTON)
	while field.busy: await process_frame
	check(g.group(0).size()==1 and allies[1].power==4 and g.turn==6)
	field.reset(true)
	check(field.hand[-2].card_id==g.Catalog.JOSY and g.can_play(field.hand[-2].data))
	check(field.hand.back().card_id==g.Catalog.MAYA)
	check(g.play(g.hand.size()-1))
	check(field.hand.back().card_id==g.Catalog.DEREK and g.hp[0]==20)
	check(g.pass_turn(1))
	g.deal(0)
	await create_timer(.5).timeout
	check(field.hand.back().card_id==g.Catalog.TOGETHER)
	allies=g.group(0)
	card(field.hand.size()-1)
	click(allies[0].pos)
	click(allies[0].pos)
	check(!g.pending and spells.targets.size()==1)
	click(allies[1].pos)
	check(g.pending.size()==1 and g.pending[0].targets.size()==2)
	check(g.forecast().units[0].barrier and !allies[0].barrier)
	if !failed: print("PASS spell_input")
	quit(int(failed))
