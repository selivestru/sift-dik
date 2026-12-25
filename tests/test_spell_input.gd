extends SceneTree

const Fixture=preload("res://tests/fixture.gd")

var failed=false
var board
var field
var g
var redraws=0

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

func move(p):
	var e=InputEventMouseMotion.new()
	e.position=field.to_global(p)
	board._input(e)

func press(p,down):
	var e=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.position=field.to_global(p)
	e.pressed=down
	board._input(e)

# Заклинание перетаскивают на поле и отпускают.
func card(i,p=Vector2(430,480)):
	var start=Vector2(field.hand_x(i,false),field.area.end.y-18)
	move(Vector2.ZERO)
	move(start)
	press(start,true)
	move(p)
	press(p,false)

func _initialize(): call_deferred("run")

func run():
	board=load("res://table.tscn").instantiate()
	root.add_child(board)
	Fixture.start(board)
	board.set_process_input(false)
	field=board.field
	g=field.game
	var spells=field.spells
	await create_timer(.5).timeout
	for index in [1,3,5]:
		var view=field.hand[index]
		check(view.spell and view.data.factions.size()==1)
	var allies=g.group(0)
	# Щелчок без перетаскивания и отпускание над скамейкой оставляют карту в руке.
	click(Vector2(field.hand_x(1,false),field.area.end.y-18))
	check(spells.selected<0 and field.drag==null and spells.queue().is_empty())
	card(1,Vector2(430,690))
	check(spells.selected<0 and spells.queue().is_empty())
	var start=Vector2(field.hand_x(1,false),field.area.end.y-18)
	move(start)
	press(start,true)
	move(Vector2(430,480))
	check(field.drag==field.hand[1] and spells.over_board() and field.action()=="Играть")
	# Значок следует за мышью внутри зоны без перерисовки всего поля.
	await create_timer(.2).timeout
	field.draw.connect(func(): redraws+=1)
	for i in 8:
		move(Vector2(430+i*10,480))
		await process_frame
	check(redraws==0)
	move(Vector2(500,690))
	await process_frame
	check(redraws==1 and !spells.over_board())
	press(Vector2(430,480),false)
	check(spells.selected==1 and field.drag==null)
	# Карта уже в стеке, но оплата и ход остаются до выбора цели.
	check(spells.queue().size()==1 and spells.holds(1) and field.hand_count()==7 and !g.pending)
	check(field.action()=="Выбрать цель")
	click(field.BUTTON)
	click(Vector2(900,300))
	check(spells.selected==1)
	click(spells.icon_pos(0))
	check(spells.selected<0 and spells.queue().is_empty() and field.hand_count()==8)
	card(1)
	check(spells.accepts(g.group(1)[0]) and spells.accepts(0) and spells.accepts(1))
	check(spells.selected==1 and g.reserve[0]==2)
	click(Vector2.ZERO,MOUSE_BUTTON_RIGHT)
	check(spells.selected<0 and g.hand.size()==8)
	card(5)
	click(allies[0].pos)
	click(allies[1].pos)
	check(g.pending.size()==1 and g.pending[0].speed=="Медленное")
	click(spells.icon_pos(0))
	click(allies[1].pos)
	click(allies[0].pos)
	check(is_same(g.pending[0].targets[0],allies[1]))
	click(spells.icon_pos(0),MOUSE_BUTTON_RIGHT)
	check(!g.pending and g.reserve[0]==2 and g.hand.size()==8)
	card(5)
	click(allies[0].pos)
	click(allies[1].pos)
	card(3)
	click(g.group(1)[0].pos)
	check(g.pending.size()==2 and g.mana[0]==1)
	var esc=InputEventKey.new()
	esc.keycode=KEY_ESCAPE
	esc.pressed=true
	board._input(esc)
	check(!g.pending and g.mana[0]==6 and g.reserve[0]==2)
	card(5)
	click(allies[0].pos)
	click(allies[1].pos)
	card(3)
	click(g.group(1)[0].pos)
	click(field.BUTTON)
	check(field.busy and g.hand.size()==6 and field.hand.size()==6)
	await create_timer(.8).timeout
	check(g.stack.size()==3 and field.action()=="Пропустить" and !field.busy)
	card(1)
	click(field.reputation_pos(1))
	# Взрывное сначала показано в очереди вместе с целью.
	check(field.busy and g.hp[1]==20 and spells.queue().size()==4)
	check(spells.casting!=null and spells.casting.targets==[1] and !field.flights.active)
	await create_timer(spells.PLAYER_HOLD*.7).timeout
	check(g.hp[1]==20 and spells.casting!=null)
	while field.busy: await process_frame
	check(spells.casting==null and spells.queue().size()==3)
	check(g.hp[1]==19 and field.hand.size()==5 and g.priority==0)
	check(field.action()=="Подтвердить" and g.burst_response)
	var entries=g.stack.duplicate()
	click(field.BUTTON)
	check(field.busy)
	for i in range(entries.size()-1,-1,-1):
		while g.stack.size()>i: await process_frame
		var entry=entries[i]
		check(is_same(spells.resolving_spell,entry) and (field.flights.has_effects_from(entry) or field.stun_fx.pending(entry)))
		while field.flights.has_effects_from(entry) or field.stun_fx.pending(entry):
			check(field.busy and g.stack.size()==i and is_same(spells.resolving_spell,entry))
			await process_frame
	check(g.group(1)[0].stunned and allies[0].stunned and allies[0].power==4 and allies[1].power==3)
	check(g.stack.is_empty() and g.priority==1 and g.turn==6)
	while field.busy: await process_frame
	check(g.hand.size()==field.hand.size())
	for i in g.hand.size(): check(field.hand[i].data==g.Catalog.lookup(g.hand[i]))
	Fixture.board(field)
	await create_timer(.4).timeout
	allies=g.group(0)
	g.enter_combat(allies[0])
	card(3)
	click(g.group(1)[0].pos)
	check(field.action()=="Атаковать")
	click(field.BUTTON)
	while field.busy: await process_frame
	check(g.stack.size()==2 and field.action()=="Пропустить")
	g.mana[1]=0
	g.reserve[1]=0
	click(field.BUTTON)
	while field.busy: await process_frame
	check(g.group(0).size()==2 and allies[0].stunned and g.turn==6)
	Fixture.board(field)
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
	Fixture.board(field)
	g.units.clear()
	await create_timer(.4).timeout
	card(1)
	click(field.reputation_pos(0))
	check(field.busy and g.hp[0]==18)
	while field.busy: await process_frame
	check(g.hp[0]==17 and g.priority==0 and g.reserve[0]==1)
	await opponent_formation()
	await full_queue()
	if !failed: print("PASS spell_input")
	quit(int(failed))

func full_queue():
	Fixture.board(field)
	var spells=field.spells
	var foe=g.group(1)[0]
	check(g.play(3,foe))
	# Для разметки важны число записей и одна зарезервированная карта руки.
	for i in g.MAX_STACK-1: g.stack.append(g.pending[0].duplicate())
	await create_timer(.6).timeout
	check(field.hand_count()==7 and !field.hand[3].visible)
	check(absf(field.hand[4].position.x-640)<1)
	check(!g.can_play(g.card_data(g.Catalog.LOW_BLOW)))
	card(1)
	await create_timer(.6).timeout
	# Взрывное временно занимает десятое место. Попасть можно по каждому значку.
	check(spells.selected==1 and spells.slot_count()==10)
	check(field.hand_count()==6 and !field.hand[1].visible and !field.hand[3].visible)
	check(absf(field.hand[4].position.x-field.hand_x(4,false))<1)
	var radius=spells.icon_radius()+3
	for i in spells.slot_count():
		var point=spells.icon_pos(i)
		check(spells.icon_at(point)==i)
		check(point.x-radius>field.EYE.x+33 and point.x+radius<field.BUTTON.x-69)
		if i>0: check(point.distance_to(spells.icon_pos(i-1))>2*radius)

func opponent_formation():
	Fixture.board(field)
	g.round_owner=1
	g.priority=1
	g.mana[1]=0
	g.reserve[1]=0
	await create_timer(.4).timeout
	field.opponent_action()
	var first=g.unit_at_lane(1,0)
	var second=g.unit_at_lane(1,1)
	var second_start=second.pos
	await create_timer(field.FORMATION_MOVE*.5).timeout
	check(field.busy and !g.defending)
	check(first.pos.y>132 and second.pos==second_start)
	while field.busy: await process_frame
	check(g.defending and second.pos.is_equal_approx(field.destination(second)))
