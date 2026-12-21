extends SceneTree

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

func run():
	table=load("res://table.tscn").instantiate()
	root.add_child(table)
	table.set_process_input(false)
	var field=table.field
	var fan=table.fan
	var game=field.game
	var hand=game.hand.duplicate()
	var history=game.history.duplicate(true)
	var decks=game.decks.duplicate(true)
	var center=Vector2(640,365)
	mouse(Vector2(field.hand_x(3,false),field.area.end.y-20),MOUSE_BUTTON_RIGHT)
	check(table.viewing==2 and fan.cards.size()==3 and field.paused and !table.full_art)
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
	check(fan.offset>0 and fan.offset<1 and table.viewing==1)
	check(fan.cards[0].position.x<center.x)
	# Один жест проходит через все карты. На краях движение не отражается.
	mouse(center-Vector2(320,0))
	check(fan.offset==2 and table.viewing==3)
	mouse(center-Vector2(440,0))
	check(fan.offset==2 and table.viewing==3)
	mouse(center-Vector2(345,0))
	check(fan.offset<2 and table.viewing==1)
	check(fan.cards[2].position.x>center.x)
	mouse(center)
	check(fan.offset==0 and table.viewing==2)
	mouse(center+Vector2(30,0))
	check(fan.offset==0 and table.viewing==2)
	mouse(center-Vector2(65,0))
	check(table.viewing==1)
	mouse(center-Vector2(65,0),MOUSE_BUTTON_LEFT,false)
	await create_timer(.3).timeout
	check(table.viewing==1 and table.inspected.position==center)
	mouse(center+Vector2(280,80),MOUSE_BUTTON_LEFT)
	mouse(center+Vector2(110,80))
	check(table.viewing==3)
	mouse(center+Vector2(280,80))
	check(table.viewing==1)
	mouse(center+Vector2(280,80),MOUSE_BUTTON_LEFT,false)
	await create_timer(.3).timeout
	click(center+Vector2(224,64))
	check(table.viewing==3)
	click(fan.eye)
	check(table.full_art and !fan.visible and table.inspected.data.speed=="Медленное")
	key(KEY_LEFT)
	check(table.viewing==3)
	click(table.close_rect.get_center())
	check(!table.full_art and fan.visible and table.viewing==3 and field.paused)
	key(KEY_LEFT)
	check(table.viewing==1)
	mouse(center,MOUSE_BUTTON_WHEEL_UP)
	check(table.viewing==2)
	click(cross)
	check(!field.paused and table.viewing==-1)
	table.open_viewer(2)
	key(KEY_ESCAPE)
	check(!field.paused and table.viewing==-1)
	check(game.hand==hand and game.history==history and game.decks==decks and game.demo)
	click(table.MENU.get_center())
	mouse(table.cards[0].position,MOUSE_BUTTON_RIGHT)
	check(fan.cards.size()==1 and table.viewing==0)
	click(fan.eye)
	mouse(center,MOUSE_BUTTON_RIGHT)
	check(table.viewing==0 and !table.full_art)
	click(Vector2(160,240))
	check(table.viewing==-1 and table.gallery and field.paused)
	# Три версии существуют только в этом процессе и используют исходный рендер.
	var names=["Лили, первокурсница","Лили, королева вечеринки","Лили, звезда сцены"]
	var group=[90,91,92]
	for i in 3:
		var data=Catalog.lookup(0).duplicate(true)
		data.name=names[i]
		Catalog._cards[group[i]]=data
	for id in group:
		var ids=Catalog.related_ids(id,[group])
		check(ids[0]==id and ids.size()==3)
		fan.open(ids)
		for i in 3:
			fan.select(i)
			check(table.inspected.data.name==names[ids[i]-90])
		table.close_viewer()
	for id in group: Catalog._cards.erase(id)
	if !failed: print("PASS card_fan")
	quit(int(failed))
