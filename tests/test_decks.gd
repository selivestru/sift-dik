extends SceneTree

const Decks=preload("res://cards/decks.gd")
const C=Decks.C
const Fixture=preload("res://tests/fixture.gd")
var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("Колоды ",get_stack())

func _initialize(): call_deferred("run")

# Готовая колода один раз попадает в список игрока и дальше ведёт себя как обычная.
func gift():
	var path="user://test_gift_%s.cfg" % OS.get_process_id()
	var open=func():
		var decks=Decks.new()
		decks.path=path
		decks.load_local()
		return decks
	var decks=open.call()
	check(decks.items.size()==1 and decks.playable(decks.items[0]) and !FileAccess.file_exists(path))
	check(decks.items[0].name=="Тестовая колода" and Decks.within_copies(decks.items[0].cards))
	# Изменённая колода сохраняется, удалённая не возвращается.
	check(decks.store_deck(0,"Моя",decks.items[0].cards))
	check(open.call().items.map(func(d): return d.name)==["Моя"])
	check(decks.remove(0) and open.call().items.is_empty())
	# Файл прежней версии: свои колоды на месте, готовая добавлена в конец.
	var old=ConfigFile.new()
	old.set_value("collection","decks",[{"name":"Старая","cards":[C.MAYA]}])
	old.save(path)
	decks=open.call()
	check(decks.items.map(func(d): return d.name)==["Старая","Тестовая колода"])
	check(decks.remove(1) and open.call().items.size()==1)
	# Повреждённый файл не трогаем.
	old.set_value("collection","decks","нет")
	old.save(path)
	decks=open.call()
	check(decks.load_failed and decks.items.is_empty())
	DirAccess.remove_absolute(path)
	check(!Decks.within_copies([C.MAYA,C.MAYA,C.MAYA,C.MAYA]))

func run():
	gift()
	var decks=Decks.new()
	var three=[C.DEREK,C.MAYA,C.SNOW]
	check(decks.valid(three) and Decks.factions(three)==["diks","jocks","hots"])
	check(decks.valid([]) and !decks.playable({"cards":[]}))
	check(!decks.valid([C.DIK]) and !decks.valid([2]) and !decks.valid([999]))
	check(!decks.valid([0,0,0,0]) and decks.issue([0,0,0],0)!="")
	check(Decks.factions([C.LILY,C.DEREK,C.MAYA])==["diks","hots"])
	# Моделируем расширенный каталог только в этом процессе.
	var cards=[]
	for i in 14:
		var id=200+i
		var data=C.lookup(C.LILY).duplicate(true)
		data.factions=["jocks"]
		data.energy=9
		C._cards[id]=data
		cards.append_array([id,id,id])
	# Карта четвёртой фракции, чтобы проверить отказ.
	var fourth=C.lookup(C.LILY).duplicate(true)
	fourth.factions=["nerds"]
	C._cards[299]=fourth
	check(decks.issue([C.DEREK,C.LILY],200)=="")
	check(decks.issue([C.DEREK,C.MAYA,200],299)!="" and !decks.valid([C.DEREK,C.MAYA,200,299]))
	check(decks.issue([C.LILY],200)=="")
	check(!decks.valid(cards.slice(0,41)))
	cards.resize(40)
	check(decks.issue(cards,213)!="" and decks.valid(cards))
	var table=load("res://table.tscn").instantiate()
	root.add_child(table)
	var m=table.menu
	m.library.path="user://test_decks_%s.cfg" % OS.get_process_id()
	m.library.load_failed=false
	m.library.items=[]
	m.resize_menu(Rect2(table.screen.position,Vector2(1280,800)))
	m.edit(-1)
	m.browser.toggle_cost(8)
	check(m.browser.cards.has(200))
	for id in cards: m.add_card(id)
	await process_frame
	await process_frame
	var sc=m.rows.get_parent()
	var done=m.body.find_children("*","Button",true,false).filter(func(b): return b.text=="Готово")[0]
	var pos=done.global_position
	sc.scroll_vertical=550
	await process_frame
	check(sc.scroll_vertical>0 and pos==done.global_position and m.rows.get_child_count()==14)
	m.done()
	check(!m.modal and m.library.items.size()==1 and m.library.playable(m.library.items[0]))
	m.go(m.Page.PLAY)
	m.select_bot()
	m.choose(0)
	m.launch()
	var field=table.field
	var game=field.game
	for i in 2:
		check(field.mulligan.visible)
		Fixture.keep_hand(field)
		check(game.turn==1 and game.deck_factions[0]==["jocks"])
		var order=game.hand+game.decks[0]
		check(order!=cards and m.library.items[0].cards==cards)
		order.sort()
		check(order==cards)
		field.intro=null
		field.busy=false
		game.finish("Победа")
		field.reset()
	table.return_home()
	DirAccess.remove_absolute(m.library.path)
	# Дождаться завершения фоновой загрузки обложки до очистки каталога.
	table.free()
	for i in 14: C._cards.erase(200+i)
	C._cards.erase(299)
	if !failed: print("PASS decks")
	quit(int(failed))
