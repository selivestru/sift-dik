extends AudioStreamPlayer

# Музыка матча: случайный плейлист по кругу. Треки грузятся в фоне, чтобы игра не замирала.

signal changed

# Песни из исходников, скачанные загрузчиком и добавленные игроком.
const FOLDERS=["res://audio/playlist/","user://content/songs/","user://music/"]
const FADE=.8
const RESTART_AFTER=3.0

var tracks=[]
var order=[]
var position_in_order=0
var repeat=false
var active=false
var volume=1.0:
	set(value):
		volume=clampf(value,0,1)
		apply_volume()

var fade=1.0:
	set(value):
		fade=value
		apply_volume()
var fader:Tween
var paused=false
var loading=false
var step=1
# Запрошенные загрузки, готовые потоки (только текущий и следующий) и треки, которые не открылись.
var pending={}
var cache={}
var broken={}

func _init():
	process_mode=Node.PROCESS_MODE_ALWAYS
	finished.connect(track_ended)

# Зовём перед матчем: песни могли докачаться, пока игрок был в меню.
func scan(folders=FOLDERS):
	var found={}
	for folder in folders:
		if !DirAccess.dir_exists_absolute(folder): continue
		for file in ResourceLoader.list_directory(folder) if inside(folder) else DirAccess.get_files_at(folder):
			if file.get_extension().to_lower()=="ogg" and !found.has(file): found[file]=folder+file
	tracks=found.values()

static func inside(path):
	return path.begins_with("res://")

func _exit_tree():
	# Начатые загрузки нужно забрать, иначе движок сообщит об утечке.
	for path in pending:
		if pending[path]: WorkerThreadPool.wait_for_task_completion(pending[path].task)
		else: ResourceLoader.load_threaded_get(path)
	pending.clear()
	cache.clear()
	stop()
	stream=null

func begin():
	silence()
	cache.clear()
	broken.clear()
	order=tracks.duplicate()
	order.shuffle()
	position_in_order=0
	repeat=false
	paused=false
	active=true
	step=1
	fade=0
	switch()

func finish():
	if !active: return
	active=false
	loading=false
	if fader: fader.kill()
	if paused or !playing:
		silence()
	else:
		fader=new_tween()
		fader.tween_property(self,"fade",0.0,FADE)
		fader.tween_callback(silence)
	changed.emit()

func next():
	move(1)

func prev():
	if !active or order.is_empty(): return
	if played()>RESTART_AFTER or position_in_order==0: restart()
	else: move(-1)

func move(direction):
	if !active or order.is_empty(): return
	position_in_order+=direction
	step=direction
	paused=false
	switch()

func restart():
	paused=false
	if !loading and stream:
		play()
		stream_paused=false
		changed.emit()
	else:
		step=1
		switch()

func toggle_pause():
	if !active: return
	paused=!paused
	stream_paused=paused
	changed.emit()

func toggle_repeat():
	if !active: return
	repeat=!repeat
	changed.emit()

func is_paused():
	# У плеера без звучащего потока stream_paused всегда false, поэтому помним паузу сами.
	return paused

func played():
	return 0.0 if loading or !stream else get_playback_position()

func caption():
	if !active or order.is_empty(): return ""
	return current().get_file().get_basename().replace("？","?")

func current():
	return order[position_in_order%order.size()]

func track_ended():
	if !active or loading: return
	if repeat: restart()
	else: next()

# Ставит трек текущей позиции. Сломанные пропускает, но не больше одного круга.
func switch():
	stop()
	stream=null
	loading=false
	if !order.is_empty():
		for i in order.size():
			var path=current()
			request(path)
			if !broken.has(path):
				loading=true
				break
			skip()
		if loading and cache.has(current()): start()
		elif loading: trim()
	changed.emit()

func skip():
	if position_in_order+step<0: step=1
	position_in_order+=step

func request(path):
	if cache.has(path) or pending.has(path) or broken.has(path): return
	# Файлы вне игры не импортированы, их читает AudioStreamOggVorbis.
	if !inside(path) and path.get_extension().to_lower()=="ogg":
		var result=[]
		var task=WorkerThreadPool.add_task(func(): result.append(AudioStreamOggVorbis.load_from_file(path)))
		pending[path]={"task":task,"result":result}
		return
	if !ResourceLoader.exists(path) or ResourceLoader.load_threaded_request(path)!=OK:
		broken[path]=true
		return
	pending[path]=null

func _process(_delta):
	for path in pending.keys():
		var loaded=null
		var outside=pending[path]
		if outside:
			if !WorkerThreadPool.is_task_completed(outside.task): continue
			WorkerThreadPool.wait_for_task_completion(outside.task)
			loaded=outside.result[0]
		else:
			var status=ResourceLoader.load_threaded_get_status(path)
			if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS: continue
			if status!=ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				loaded=ResourceLoader.load_threaded_get(path)
		pending.erase(path)
		if loaded is AudioStream:
			if loaded is AudioStreamWAV: loaded.loop_mode=AudioStreamWAV.LOOP_DISABLED
			elif "loop" in loaded: loaded.loop=false
			cache[path]=loaded
		else: broken[path]=true
	if loading:
		if cache.has(current()):
			start()
			changed.emit()
		elif broken.has(current()):
			skip()
			switch()
	trim()

func start():
	loading=false
	stream=cache[current()]
	play()
	stream_paused=paused
	# Нарастание начинаем, только когда первый трек действительно заиграл.
	if fade<1 and !(fader and fader.is_valid()):
		fader=new_tween()
		fader.tween_property(self,"fade",1.0,FADE)
	request(order[(position_in_order+1)%order.size()])
	trim()

# В памяти держим только текущий и следующий треки.
func trim():
	if !active or order.is_empty(): return
	var keep=[current(),order[(position_in_order+1)%order.size()]]
	for path in cache.keys():
		if path not in keep: cache.erase(path)

func silence():
	if fader: fader.kill()
	fader=null
	loading=false
	stop()
	stream=null
	if !active: cache.clear()

func new_tween():
	return create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)

func apply_volume():
	volume_db=linear_to_db(maxf(volume*fade,.0001))
