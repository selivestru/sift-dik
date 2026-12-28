extends SceneTree

const Fixture=preload("res://tests/fixture.gd")

const Catalog=preload("res://cards/catalog.gd")
const MatchState=preload("res://core/match/match_state.gd")
const TEST_ID=97
var failed=false
var table

func check(ok):
	if !ok:
		failed=true
		push_error("Check failed ",get_stack())

func _initialize():
	call_deferred("run")

func check_combat():
	var game=MatchState.new()
	game.reset(false,0)
	game.mana[0]=2
	game.hand=[TEST_ID,1]
	check(game.play(0))
	var unit=game.units[0]
	check(unit.card_id==TEST_ID and unit.power==2 and unit.life==9 and game.mana[0]==0)
	check(game.pass_turn(1))
	game.reserve[0]=2
	var blocker=game.spawn(1)
	check(game.play(0,blocker) and blocker.life==2)
	check(game.enter_combat(unit) and game.declare_attack(0))
	check(game.enter_combat(blocker,0) and game.confirm_blocks(1))
	var prediction=game.forecast()
	check(prediction.units[0].life==7 and prediction.units[1].life==0)
	check(unit.life==9 and game.skip_response(0))
	for pair in game.prepare_combat(): game.hit(pair[0],pair[1])
	game.finish_combat()
	check(game.units.size()==1 and unit.life==7)
	check(game.pass_turn(1) and game.pass_turn(0))
	check(unit.power==2 and unit.life==7 and unit.card_id==TEST_ID)
	for i in 5: game.spawn(1)
	var old=game.spawn(1)
	game.enemy_hand=[TEST_ID]
	check(game.play(0,old,1))
	check(game.group(1)[5].card_id==TEST_ID and game.group(1)[5].life==9)

func click(point,button):
	var event=InputEventMouseButton.new()
	event.position=table.to_global(point)
	event.button_index=button
	event.pressed=true
	table._input(event)

func run():
	# Отдельный процесс теста. Используем имеющуюся иллюстрацию для проверки выбора текстуры.
	check(!Catalog.collection_ids().has(TEST_ID))
	Catalog._cards[TEST_ID]={"name":"Проверка","art":"derek","energy":2,"factions":["nerds"],
		"rarity":"Обычная","quote":"Тест","attack":2,"health":9}
	check_combat()
	table=load("res://table.tscn").instantiate()
	root.add_child(table)
	Fixture.start(table)
	table.set_process_input(false)
	var field=table.field
	var game=field.game
	field.auto_pass=false
	game.decks[0].push_front(TEST_ID)
	game.deal(0)
	check(field.hand.back().card_id==TEST_ID)
	click(Vector2(field.hand_x(field.hand.size()-1,false),field.area.end.y-15),MOUSE_BUTTON_RIGHT)
	check(table.viewing==TEST_ID and table.inspected.data.name=="Проверка")
	click(Vector2.ZERO,MOUSE_BUTTON_RIGHT)
	game.enemy_hand=[1,0,TEST_ID]
	game.mana[1]=2
	field.commit_card(field.hand.back(),null)
	while field.busy: await process_frame
	await create_timer(.3).timeout
	check(!field.busy and game.can_act(0))
	for side in 2:
		var unit=game.group(side).back()
		check(unit.card_id==TEST_ID and unit.life==9)
		click(unit.pos,MOUSE_BUTTON_RIGHT)
		check(table.viewing==TEST_ID and table.inspected.full==field.portraits[TEST_ID])
		click(Vector2.ZERO,MOUSE_BUTTON_RIGHT)
	check(field.portraits[TEST_ID]!=field.portraits[0])
	table.return_home()
	table.menu.resize_menu(Rect2(0,0,1280,800))
	table.menu.go(table.menu.Page.CARDS)
	await process_frame
	await process_frame
	var browser=table.menu.browser
	check(browser.cards.size()==Catalog.collection_ids().size() and browser.grid.columns==4)
	check(browser.grid.get_parent().get_v_scroll_bar().max_value>browser.grid.get_parent().size.y)
	var event=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_RIGHT
	event.pressed=true
	browser.cards[TEST_ID].get_parent().gui_input.emit(event)
	check(table.viewing==TEST_ID)
	click(Vector2.ZERO,MOUSE_BUTTON_RIGHT)
	Fixture.start(table)
	field=table.field
	click(Vector2(field.hand_x(3,false),field.area.end.y-15),MOUSE_BUTTON_RIGHT)
	check(table.viewing==Catalog.LOW_BLOW and table.inspected.data.speed=="Быстрое")
	Catalog._cards.erase(TEST_ID)
	if !failed: print("PASS fighters")
	quit(int(failed))
