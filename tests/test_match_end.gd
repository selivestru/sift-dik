extends SceneTree

const Fixture=preload("res://tests/fixture.gd")
var table
var field
var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("match_end ",get_stack())

func click(point):
	var event=InputEventMouseButton.new()
	event.position=field.to_global(point)
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=true
	table._input(event)

func space():
	var event=InputEventKey.new()
	event.keycode=KEY_SPACE
	event.pressed=true
	table._input(event)

func frames(n):
	for i in n: await process_frame

func start(result):
	Fixture.board(field)
	field.game.finish(result)
	await frames(3)

func run():
	table=load("res://table.tscn").instantiate()
	root.add_child(table)
	table.set_process_input(false)
	table.start_match(null,false)
	field=table.field
	var screen=field.end_screen
	for result in ["Победа","Поражение","Ничья"]:
		await start(result)
		check(screen.visible and screen.result==result and !screen.finished())
		# Пока крылья раскрываются, нажатия не ускоряют анимацию и не уводят с экрана.
		var age=screen.age
		click(screen.MENU.get_center())
		space()
		check(screen.age==age and !screen.finished() and table.field==field and field.game.ending==result)
		screen.advance(screen.DONE)
		click(field.BUTTON)
		check(field.game.ending==result)
	await start("Победа")
	screen.advance(screen.DONE)
	space()
	check(!table.field and !table.menu.modal and table.menu.body.visible)
	table.start_match(null,false)
	field=table.field
	screen=field.end_screen
	# Анимация доигрывает сама, затем «В меню» уходит без подтверждения.
	await start("Поражение")
	await frames(200)
	check(screen.finished())
	click(screen.MENU.get_center())
	check(!table.field and !table.menu.modal)
	if !failed: print("PASS match_end")
	quit(int(failed))

func _initialize(): call_deferred("run")
