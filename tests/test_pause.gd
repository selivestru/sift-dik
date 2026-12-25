extends SceneTree

const Fixture=preload("res://tests/fixture.gd")
const Catalog=preload("res://cards/catalog.gd")
var table
var field
var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("pause ",get_stack())

func escape():
	var e=InputEventKey.new()
	e.keycode=KEY_ESCAPE
	e.pressed=true
	table._input(e)

func press(caption):
	var found=table.pause.content.find_children("*","Button",true,false).filter(func(b): return b.text==caption)
	check(found.size()==1)
	if found: found[0].pressed.emit()

func frames(n):
	for i in n: await process_frame

func start():
	table.start_match(null,false)
	field=table.field
	Fixture.board(field)
	field.auto_pass=false
	await frames(3)

# Итог появляется сразу и не меняется, когда просыпаются прерванные анимации.
func give_up():
	escape()
	check(paused and table.pause.opened)
	press("Сдаться")
	check(!field.game.ending)
	press("Сдаться")
	var screen=field.end_screen
	check(!paused and !table.pause.opened and field.game.ending=="Поражение" and screen.visible)
	var hp=field.game.hp.duplicate()
	var lives=field.game.units.map(func(u): return u.life)
	escape()
	check(!table.pause.opened)
	screen.advance(screen.DONE)
	await frames(90)
	check(screen.finished() and screen.result=="Поражение" and field.game.ending=="Поражение")
	check(field.game.history.filter(func(e): return e.event=="Поражение").size()==1)
	check(field.game.hp==hp and field.game.units.map(func(u): return u.life)==lives)
	table.return_home()
	check(!paused and !table.field and table.menu.body.visible)
	await frames(3)

func pages():
	await start()
	escape()
	check(paused and table.pause.opened and table.pause.page==table.pause.Page.MAIN)
	await frames(20)
	check(is_equal_approx(table.pause.openness,1.0))
	press("Настройки")
	var slider=table.pause.content.find_child("Volume",true,false)
	slider.change(64)
	check(table.menu.music_percent==64 and is_equal_approx(table.playlist.volume,.64) and table.player.slider.value==64)
	slider.released.emit()
	check(!table.menu.volume_unsaved)
	var effects=table.pause.content.find_child("EffectsVolume",true,false)
	effects.change(30)
	check(table.menu.effects_percent==30 and is_equal_approx(field.sounds.volume,.3))
	check(table.menu.music_percent==64)
	effects.released.emit()
	check(!table.menu.volume_unsaved)
	# Esc возвращает на шаг назад, затем в игру.
	escape()
	check(paused and table.pause.page==table.pause.Page.MAIN)
	press("Сдаться")
	press("Отмена")
	press("Выйти из игры")
	check(table.pause.page==table.pause.Page.QUIT)
	escape()
	escape()
	check(!paused and !table.pause.opened and !field.game.ending)
	await frames(20)
	check(!table.pause.visible)

func cancel_first():
	# Начатое действие Esc отменяет, пауза открывается следующим нажатием.
	field.drag=field.hand[0]
	escape()
	check(field.drag==null and !table.pause.opened)
	field.spells.selected=0
	escape()
	check(field.spells.selected<0 and !table.pause.opened)
	table.open_viewer(Catalog.LILY)
	escape()
	check(table.viewing<0 and !table.pause.opened)
	await give_up()

func surrender_anywhere():
	# Ход соперника.
	await start()
	field.pass_side(0)
	check(field.busy)
	await give_up()
	# Раздача нового раунда.
	await start()
	field.start_intro(field.RoundIntro.new(field.game))
	await frames(10)
	await give_up()
	# Атака: ответ соперника и удары.
	for wait in [5,60,110,150]:
		await start()
		for u in field.game.group(0): field.game.enter_combat(u)
		field.confirm()
		await frames(wait)
		if !field.game.ending: await give_up()
		else: table.return_home()
	# Без блоков. Сдача до замаха и во время него не должна пропустить урон.
	for wait in [5,25]:
		await start()
		var game=field.game
		check(game.enter_combat(game.group(0)[0]))
		check(game.declare_attack(0) and game.confirm_blocks(1))
		field.continue_exchange()
		await frames(wait)
		check((field.striker!=null)==(wait==25))
		await give_up()
	# Выбор формы Тремоло: первый Esc отменяет выбор, при уходе карт открывается пауза.
	await start()
	field.busy=true
	field.choice.open(0,null,0,[Catalog.CHICK,Catalog.NEUTRAL])
	await frames(5)
	escape()
	check(!table.pause.opened)
	await give_up()

func run():
	table=load("res://table.tscn").instantiate()
	table.menu.audio_path="user://test_pause_%s.cfg" % OS.get_process_id()
	root.add_child(table)
	table.set_process_input(false)
	await pages()
	await cancel_first()
	await surrender_anywhere()
	DirAccess.remove_absolute(table.menu.audio_path)
	if !failed: print("PASS pause")
	quit(int(failed))

func _initialize(): call_deferred("run")
