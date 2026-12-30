extends SceneTree

const Content=preload("res://launcher/content.gd")
const Updates=preload("res://launcher/updates.gd")
const Boot=preload("res://launcher/boot.gd")
const Playlist=preload("res://audio/playlist.gd")
const DIR="user://test_launcher/"
var failed=false
var server=TCPServer.new()
var clients=[]
var files={}
var asked=[]
# Обрыв связи: сервер объявляет полный размер, но присылает половину и молчит.
var stall=false

# Проверяем решения загрузчика без подключения пакета и смены сцены.
class Screen extends "res://launcher/boot.gd":
	var launched=null
	var problem=""
	var news=""
	func launch(manifest,kind=""):
		launched=manifest
		news=kind
	func fail(text,actions):
		super.fail(text,actions)
		problem=text

func check(ok,note=""):
	if !ok:
		failed=true
		push_error("launcher ",note," ",get_stack())

func serve():
	# Сеть работает в реальном времени, а кадры в тесте идут без пауз.
	OS.delay_msec(3)
	while server.is_connection_available(): clients.append(server.take_connection())
	for client in clients.duplicate():
		client.poll()
		if client.get_available_bytes()<=0: continue
		var file=client.get_utf8_string(client.get_available_bytes()).get_slice(" ",1).trim_prefix("/")
		asked.append(file)
		var body=files.get(file,PackedByteArray())
		client.put_data(("HTTP/1.1 %s\r\nContent-Length: %d\r\nConnection: close\r\n\r\n"%["200 OK" if files.has(file) else "404 Not Found",body.size()]).to_utf8_buffer())
		client.put_data(body.slice(0,body.size()/2) if stall else body)
		if !stall: client.disconnect_from_host()
		clients.erase(client)
		if stall: held.append(client)
var held=[]

func entry(file,body):
	files[file]=body
	var context=HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(body)
	return {"file":file,"size":body.size(),"sha256":context.finish().hex_encode()}

func manifest(game,songs=[],launcher=1):
	var data={"launcher":launcher,"game":game,"songs":songs}
	files["manifest.json"]=JSON.stringify(data).to_utf8_buffer()
	return data

func setup(content):
	content.source="http://127.0.0.1:%d/"%server.get_local_port()
	content.folder=DIR
	content.patience=.3

func boot():
	var screen=Screen.new()
	setup(screen.content)
	root.add_child(screen)
	for i in 1000:
		if screen.launched or screen.problem: break
		await process_frame
	check(screen.launched!=null or screen.problem!="","загрузчик завис")
	screen.queue_free()
	return {"file":screen.launched.game.file if screen.launched else "","problem":screen.problem,"news":screen.news,"texts":screen.texts}

func erase(path):
	if !DirAccess.dir_exists_absolute(path): return
	for folder in DirAccess.get_directories_at(path): erase(path+folder+"/")
	for file in DirAccess.get_files_at(path): DirAccess.remove_absolute(path+file)
	DirAccess.remove_absolute(path)

func run():
	erase(DIR)
	check(server.listen(0,"127.0.0.1")==OK)
	process_frame.connect(serve)
	var first=entry("game-1.pck","первая версия".repeat(50000).to_utf8_buffer())
	var second=entry("game-2.pck","вторая версия".to_utf8_buffer())

	# Повреждённый список и чужие пути не принимаем.
	check(Content.parse(JSON.stringify(manifest(first)))!=null)
	for text in ["","[]","{}",JSON.stringify(manifest(first)).replace("game-1.pck","../game.pck"),
		JSON.stringify(manifest(first,[second.merged({"name":"../песня"})]))]:
		check(Content.parse(text)==null,text.left(60))

	# Первый запуск, затем запуск без повторной загрузки.
	manifest(first)
	check((await boot()).file=="game-1.pck" and FileAccess.get_file_as_bytes(DIR+"game-1.pck")==files["game-1.pck"])
	asked.clear()
	check((await boot()).file=="game-1.pck" and asked==["manifest.json"],"лишняя загрузка")

	# Повреждённая и оборванная загрузка обновления: играем в старую версию.
	manifest(second)
	var body=files["game-2.pck"]
	var wrong=body.duplicate()
	wrong[0]^=1
	files["game-2.pck"]=wrong
	check((await boot()).file=="game-1.pck" and asked.count("game-2.pck")==Boot.ATTEMPTS)
	check(!FileAccess.file_exists(DIR+"game-2.pck") and !FileAccess.file_exists(DIR+"game-2.pck.part"))
	files["game-2.pck"]=body
	stall=true
	check((await boot()).file=="game-1.pck")
	stall=false
	held.clear()
	check((await boot()).file=="game-2.pck")

	# Новому пакету нужен новый EXE: старая версия работает, без неё просим обновить EXE.
	manifest(first,[],Content.LAUNCHER+1)
	var kept=await boot()
	check(kept.file=="game-2.pck" and kept.news==Updates.EXE)
	files.erase("manifest.json")
	check((await boot()).file=="game-2.pck","без связи")
	erase(DIR)
	var result=await boot()
	check(result.file=="" and result.problem==result.texts.failed)
	manifest(first,[],Content.LAUNCHER+1)
	result=await boot()
	check(result.file=="" and result.problem==result.texts.outdated)

	# Песни: скачиваем недостающие, убираем лишние, повторно не запрашиваем.
	var songs=[]
	for name in ["Автор - Один","Кто это？ - Два"]:
		songs.append(entry("%d.ogg"%songs.size(),name.to_utf8_buffer()).merged({"name":name}))
	DirAccess.make_dir_recursive_absolute(DIR+"songs")
	FileAccess.open(DIR+"songs/Старая.ogg",FileAccess.WRITE).store_string("старая")
	var loader=Updates.new()
	setup(loader)
	root.add_child(loader)
	check(await loader.sync(Content.parse(JSON.stringify(manifest(first,songs)))))
	var names=Array(DirAccess.get_files_at(DIR+"songs"))
	names.sort()
	check(names==["Автор - Один.ogg","Кто это？ - Два.ogg"],str(names))
	asked.clear()
	check(await loader.sync(manifest(first,songs)) and asked.is_empty())

	# Проверка во время игры: новые песни докачиваются сами, о новой игре и новом EXE сообщаем по одному разу.
	var heard=[]
	loader.announced.connect(func(kind): heard.append(kind))
	loader.current=manifest(first,songs)
	songs.append(entry("2.ogg","Новая".to_utf8_buffer()).merged({"name":"Новая"}))
	manifest(first,songs)
	await loader.check()
	for i in 100:
		if !loader.busy: break
		await process_frame
	check(heard.is_empty() and FileAccess.file_exists(DIR+"songs/Новая.ogg") and loader.saved().songs.size()==3)
	DirAccess.remove_absolute(DIR+"songs/Новая.ogg")
	manifest(second,songs)
	await loader.check()
	await loader.check()
	check(heard==[Updates.UPDATE] and loader.news==Updates.UPDATE)
	check(loader.saved().game.file=="game-1.pck","список новой игры сохранён раньше самой игры")
	manifest(second,songs,Content.LAUNCHER+1)
	await loader.check()
	check(heard==[Updates.UPDATE,Updates.EXE])
	files.erase("manifest.json")
	await loader.check()
	check(heard.size()==2)

	# Уведомление стоит только на главной и не мешает другим экранам.
	var table=load("res://table.tscn").instantiate()
	root.add_child(table)
	var menu=table.menu
	var accepted=[0]
	menu.update_accepted.connect(func(): accepted[0]+=1)
	for kind in ["update","launcher"]:
		menu.set_news(kind)
		await process_frame
		var notices=menu.find_children("UpdateNotice*","Panel",true,false)
		check(notices.size()==1 and menu.notice.get_global_rect().end.x<=root.get_visible_rect().end.x)
		menu.notice.find_children("*","Button",true,false)[0].pressed.emit()
		check(menu.notice.find_children("*","Button",true,false)[0].text==("Перезапустить игру" if kind=="update" else "Открыть страницу"))
	check(accepted[0]==2)
	menu.go(menu.Page.SOUND)
	await process_frame
	menu.set_news("update")
	check(menu.find_children("UpdateNotice*","Panel",true,false).is_empty())
	menu.go(menu.Page.HOME)
	check(menu.find_children("UpdateNotice*","Panel",true,false).size()==1)
	table.free()

	# Плеер объединяет папки, одинаковые имена не повторяет. Файл, который не читается, пропускает.
	DirAccess.make_dir_recursive_absolute(DIR+"own")
	for name in ["Моя.OGG","Автор - Один.ogg","заметка.txt"]:
		FileAccess.open(DIR+"own/"+name,FileAccess.WRITE).store_string("не музыка")
	var list=Playlist.new()
	root.add_child(list)
	list.scan([DIR+"нет/",DIR+"songs/",DIR+"own/"])
	list.tracks.sort()
	check(list.tracks==[DIR+"own/Моя.OGG",DIR+"songs/Автор - Один.ogg",DIR+"songs/Кто это？ - Два.ogg"],str(list.tracks))
	list.free()

	for language in Boot.TEXTS: check(Boot.TEXTS[language].keys()==Boot.TEXTS.ru.keys())
	loader.free()
	process_frame.disconnect(serve)
	server.stop()
	erase(DIR)
	await process_frame
	await process_frame
	if !failed: print("PASS launcher")
	quit(int(failed))

func _initialize(): call_deferred("run")
