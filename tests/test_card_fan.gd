extends SceneTree

const Fixture=preload("res://tests/fixture.gd")

const Catalog=preload("res://cards/catalog.gd")
var failed=false
var table

func check(ok):
	if !ok:
		failed=true
		push_error("Check failed ",get_stack())

func mouse(point,button=0,down=true):
	var e
	if button:
		e=InputEventMouseButton.new()
		e.button_index=button
		e.pressed=down
	else:
		e=InputEventMouseMotion.new()
	e.position=table.to_global(point)
	table._input(e)

func click(point):
	mouse(point,MOUSE_BUTTON_LEFT)
	mouse(point,MOUSE_BUTTON_LEFT,false)

func key(code):
	var e=InputEventKey.new()
	e.keycode=code
	e.pressed=true
	table._input(e)

func _initialize():
	call_deferred("run")

func check_tips(card,central):
	table.update_tips(card.to_global(card.badge_center(0)))
	check(table.tooltip.visible==central)
	if central: check(table.tooltip.keys==[card.data.factions[0]])
	if DisplayServer.get_name()=="headless": return
	var point=card.skill_slot(0).get_center() if card.data.keywords.size()>1 else card.skill_rect.get_center()
	table.update_tips(card.to_global(point))
	check(table.tooltip.visible==central)
	if central: check(table.tooltip.keys==[card.data.keywords[0]])

func check_hidden_tips(cards):
	check(table.full_art and !table.tooltip.visible)
	for card in cards:
		for i in card.data.factions.size():
			table.update_tips(card.to_global(card.badge_center(i)))
			check(!table.tooltip.visible)
		if card.spell:
			table.update_tips(card.to_global(card.speed_rect.get_center()))
			check(!table.tooltip.visible)
		elif card.skill_rect.has_area():
			for i in card.data.keywords.size():
				var slot=card.skill_rect if card.data.keywords.size()==1 else card.skill_slot(i)
				table.update_tips(card.to_global(slot.get_center()))
				check(!table.tooltip.visible)
		for term in card.term_rects:
			table.update_tips(card.to_global(term.rect.get_center()))
			check(!table.tooltip.visible)

func run():
	table=load("res://table.tscn").instantiate()
	root.add_child(table)
	Fixture.start(table)
	table.set_process_input(false)
	var field=table.field
	var fan=table.fan
	var game=field.game
	var hand=game.hand.duplicate()
	var history=game.history.duplicate(true)
	var decks=game.decks.duplicate(true)
	var center=Vector2(640,365)
	mouse(Vector2(field.hand_x(3,false),field.area.end.y-20),MOUSE_BUTTON_RIGHT)
	check(table.viewing==13 and fan.cards.size()==1)
	table.close_viewer()
	table.open_viewer(8)
	check(table.viewing==8 and fan.cards.size()==4 and field.paused and !table.full_art)
	# Жесты проверяем на веере из трёх карт, чтобы новые связи Дерека их не сдвигали.
	fan.open(Catalog.related_ids(8,[[8,9,10]]))
	check(fan.selected.scale.is_equal_approx(Vector2.ONE*.928))
	check(fan.cards[1].scale.is_equal_approx(Vector2.ONE*.728))
	key(KEY_R)
	key(KEY_SPACE)
	key(KEY_A)
	# Фон, панель и кнопки не перехватывают жест и не срабатывают на отпускании.
	var footer=Vector2(400,fan.eye.y)
	var cross=table.close_rect.get_center()
	for start in [fan.eye,Vector2(80,160),cross,footer]:
		var next=0 if fan.index==2 else 2
		var end=start+Vector2(-300 if next==2 else 300,0)
		mouse(start,MOUSE_BUTTON_LEFT)
		check(fan.visible and !table.full_art)
		mouse(end)
		check(fan.index==next and fan.dragging)
		mouse(end,MOUSE_BUTTON_LEFT,false)
		check(fan.visible and !table.full_art and field.paused and !fan.dragging)
	mouse(Vector2(500,240))
	check(fan.index==0)
	click(footer)
	check(fan.visible)
	mouse(center,MOUSE_BUTTON_LEFT)
	mouse(center-Vector2(95,0))
	check(fan.offset>0 and fan.offset<1 and table.viewing==9)
	check(fan.cards[0].position.x<center.x)
	# Один жест проходит через все карты. На краях движение не отражается.
	mouse(center-Vector2(320,0))
	check(fan.offset==2 and table.viewing==10)
	mouse(center-Vector2(440,0))
	check(fan.offset==2 and table.viewing==10)
	mouse(center-Vector2(345,0))
	check(fan.offset<2 and table.viewing==9)
	check(fan.cards[2].position.x>center.x)
	mouse(center)
	check(fan.offset==0 and table.viewing==8)
	mouse(center+Vector2(30,0))
	check(fan.offset==0 and table.viewing==8)
	mouse(center-Vector2(65,0))
	check(table.viewing==9)
	mouse(center-Vector2(65,0),MOUSE_BUTTON_LEFT,false)
	await create_timer(.3).timeout
	check(table.viewing==9 and table.inspected.position==center)
	mouse(center+Vector2(280,80),MOUSE_BUTTON_LEFT)
	mouse(center+Vector2(110,80))
	check(table.viewing==10)
	mouse(center+Vector2(280,80))
	check(table.viewing==9)
	mouse(center+Vector2(280,80),MOUSE_BUTTON_LEFT,false)
	await create_timer(.3).timeout
	click(center+Vector2(224,64))
	check(table.viewing==10)
	click(fan.eye)
	check(table.full_art and !fan.visible and table.inspected.data.speed=="Медленное")
	key(KEY_LEFT)
	check(table.viewing==10)
	click(table.close_rect.get_center())
	check(!table.full_art and fan.visible and table.viewing==10 and field.paused)
	key(KEY_LEFT)
	check(table.viewing==9)
	mouse(center,MOUSE_BUTTON_WHEEL_UP)
	check(table.viewing==8)
	click(cross)
	check(!field.paused and table.viewing==-1)
	table.open_viewer(Catalog.LOW_BLOW)
	check(fan.cards.size()==1)
	key(KEY_ESCAPE)
	check(!field.paused and table.viewing==-1)
	check(game.hand==hand and game.history==history and game.decks==decks)
	mouse(Vector2(field.hand_x(6,false),field.area.end.y-20),MOUSE_BUTTON_RIGHT)
	await create_timer(.1).timeout
	var josy=fan.cards[0]
	var triad=fan.cards[1]
	check_tips(josy,true)
	check_tips(triad,false)
	mouse(center,MOUSE_BUTTON_WHEEL_DOWN)
	check_tips(triad,false)
	await create_timer(.3).timeout
	check_tips(triad,true)
	check_tips(josy,false)
	key(KEY_LEFT)
	check_tips(josy,false)
	await create_timer(.3).timeout
	check_tips(josy,true)
	mouse(center,MOUSE_BUTTON_LEFT)
	var release=center-Vector2(100,0)
	mouse(release)
	check_tips(triad,false)
	mouse(release,MOUSE_BUTTON_LEFT,false)
	check_tips(triad,false)
	await create_timer(.3).timeout
	check_tips(triad,true)
	click(fan.eye)
	check_hidden_tips(fan.cards+field.hand)
	key(KEY_ESCAPE)
	check_tips(triad,true)
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	check(table.pause.opened and paused)
	key(KEY_ESCAPE)
	check(!paused)
	table.return_home()
	table.menu.go(table.menu.Page.CARDS)
	await process_frame
	table.open_viewer(0)
	check(fan.cards.size()==1 and table.viewing==0)
	await create_timer(.1).timeout
	check_tips(fan.selected,true)
	click(fan.eye)
	check_hidden_tips(fan.cards+table.menu.browser.cards.values())
	mouse(center,MOUSE_BUTTON_RIGHT)
	check(table.viewing==0 and !table.full_art)
	check_tips(fan.selected,true)
	click(Vector2(160,240))
	check(table.viewing==-1 and table.menu.page==table.menu.Page.CARDS and !table.field)
	# У трёх форм общий рендер, но разные ID, названия и навыки.
	var group=Catalog.PATHS
	for id in group:
		var ids=Catalog.related_ids(id,[group])
		check(ids[0]==id and ids.size()==3)
		fan.open(ids)
		for i in 3:
			fan.select(i)
			check(table.inspected.card_id==ids[i] and table.inspected.data.name==Catalog.lookup(ids[i]).name)
		table.close_viewer()
	if !failed: print("PASS card_fan")
	quit(int(failed))
