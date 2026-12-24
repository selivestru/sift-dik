extends SceneTree

const Playlist=preload("res://audio/playlist.gd")
const DIR="user://test_playlist/"
const NAMES=["Автор - Первый","Автор - For Her..","Без автора","Кто это？ - Вопрос","Пятый - Трек"]
var failed=false
var files=[]
var list

# Позиция воспроизведения без звуковой карты зависит от времени, поэтому подменяем её.
class Player extends "res://audio/playlist.gd":
	var seconds=0.0
	func played(): return seconds

func check(ok):
	if !ok:
		failed=true
		push_error("playlist ",get_stack())

func frames(n):
	for i in n:
		await process_frame
		OS.delay_msec(1)

func settle():
	for i in 300:
		await frames(1)
		if !list.loading and list.pending.is_empty(): return
	check(false)

func save(name,resource):
	var path=DIR+name+".tres"
	check(ResourceSaver.save(resource,path)==OK)
	files.append(path)
	return path

func tone():
	var wav=AudioStreamWAV.new()
	var data=PackedByteArray()
	data.resize(44100*10)
	wav.data=data
	wav.loop_mode=AudioStreamWAV.LOOP_FORWARD
	return wav

func sounds():
	return list.stream!=null and list.stream.resource_path==list.current()

func run():
	DirAccess.make_dir_recursive_absolute(DIR)
	var paths=[]
	for name in NAMES: paths.append(save(name,tone()))
	var wrong=save("Не музыка",Resource.new())
	list=Player.new()
	root.add_child(list)
	list.tracks=paths.duplicate()
	var signals=[0]
	list.changed.connect(func(): signals[0]+=1)
	check(list.caption()=="" and list.process_mode==Node.PROCESS_MODE_ALWAYS)

	list.begin()
	check(list.active and !list.repeat and !list.is_paused() and signals[0]>0)
	check(list.caption()==list.current().get_file().get_basename().replace("？","?"))
	check(list.fade==0)
	for i in 300:
		if !list.loading: break
		await frames(1)
	# Только что заиграл: нарастание ещё не закончилось.
	check(list.fade<1)
	await settle()
	check(sounds() and list.stream.loop_mode==AudioStreamWAV.LOOP_DISABLED)
	await frames(60)
	check(is_equal_approx(list.fade,1.0) and is_equal_approx(list.volume_db,0.0))
	list.volume=.5
	check(is_equal_approx(list.volume_db,linear_to_db(.5)))
	list.volume=1.0

	var sorted=list.order.duplicate()
	sorted.sort()
	var all=paths.duplicate()
	all.sort()
	check(sorted==all and list.cache.size()<=2)
	var first=list.current()
	var captions=[list.caption()]
	for i in paths.size()-1:
		list.next()
		captions.append(list.caption())
		await settle()
		check(sounds() and list.cache.size()<=2)
	captions.sort()
	check(captions.size()==5 and "Автор - For Her.." in captions and "Без автора" in captions and "Кто это? - Вопрос" in captions)
	list.next()
	check(list.current()==first)
	await settle()

	# Повтор: конец трека оставляет его же, а next всё равно переключает.
	list.toggle_repeat()
	var track=list.current()
	list.finished.emit()
	check(list.current()==track and sounds())
	list.next()
	check(list.current()!=track and list.repeat)
	await settle()
	list.toggle_repeat()
	track=list.current()
	list.finished.emit()
	check(list.current()!=track)
	await settle()

	# prev: позже трёх секунд — сначала, раньше — предыдущий, самый первый — сначала.
	var at=list.position_in_order
	list.seconds=4.0
	list.prev()
	check(list.position_in_order==at)
	list.seconds=1.0
	list.prev()
	check(list.position_in_order==at-1)
	list.position_in_order=0
	list.prev()
	check(list.position_in_order==0)
	await settle()

	list.toggle_pause()
	check(list.is_paused() and list.stream_paused)
	list.toggle_pause()
	check(!list.is_paused() and !list.stream_paused)
	list.toggle_pause()
	list.next()
	check(!list.is_paused())
	await settle()
	check(!list.stream_paused)
	list.prev()
	list.toggle_pause()
	list.cache.clear()
	list.next()
	list.toggle_pause()
	check(list.loading and list.is_paused())
	await settle()
	check(sounds() and list.stream_paused)

	# Частые переключения: звучит только последний.
	list.cache.clear()
	for i in 13: list.next()
	await settle()
	check(sounds() and !list.is_paused() and list.cache.size()<=2)

	list.finish()
	check(!list.active and list.caption()=="" and list.stream!=null)
	await frames(10)
	list.begin()
	check(list.fade==0 and list.position_in_order==0)
	await frames(90)
	await settle()
	check(list.active and sounds() and is_equal_approx(list.fade,1.0))
	list.finish()
	await frames(90)
	check(list.stream==null and !list.playing and list.cache.is_empty())
	# Выход из матча до окончания загрузки.
	list.begin()
	list.finish()
	await settle()
	check(list.stream==null)

	var fake=[]
	for i in 200: fake.append(DIR+"нет %d.tres"%i)
	list.tracks=fake
	list.begin()
	var shuffled=list.order.duplicate()
	list.begin()
	check(shuffled!=list.order and !list.loading and list.stream==null)
	list.next()
	list.prev()
	list.finished.emit()

	list.tracks=[wrong,DIR+"нет.tres"]
	list.begin()
	await settle()
	check(list.stream==null and list.broken.size()==2)
	for i in 5:
		list.tracks=[wrong,DIR+"нет.tres",paths[0]]
		list.begin()
		await settle()
		check(sounds() and list.current()==paths[0])
		list.prev()
		list.next()
		await settle()
		check(sounds() and list.current()==paths[0])

	list.tracks=[]
	list.begin()
	list.next()
	list.prev()
	list.finished.emit()
	check(list.caption()=="" and list.stream==null)
	list.finish()

	list.free()
	# Звуковой поток освобождает воспроизведение не сразу.
	OS.delay_msec(200)
	await frames(30)
	for path in files: DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(DIR)
	if !failed: print("PASS playlist")
	quit(int(failed))

func _initialize(): call_deferred("run")
