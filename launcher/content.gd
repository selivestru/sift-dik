extends Node

# Скачанная часть игры: пакет game-<хеш>.pck и песни. Список файлов с размерами и SHA-256 — manifest.json.
# Файл получает своё имя только после проверки, поэтому прерванная загрузка ничего не портит.

# Увеличивай, когда новому пакету нужен новый SiftDIK.exe, например при смене версии Godot.
const LAUNCHER=1
const SOURCE="https://github.com/selivestru/sift-dik/releases/download/content/"
const MANIFEST="manifest.json"
const MANIFEST_LIMIT=4*1024*1024
const CHUNK=1024*1024

var source=SOURCE
var folder="user://content/"
# Сколько секунд ждать новых данных, прежде чем считать связь оборванной.
var patience=15.0
var received=0

func _init():
	process_mode=Node.PROCESS_MODE_ALWAYS
	# Для проверки сборки с локального сервера: SiftDIK.exe -- --source=http://127.0.0.1:8000/
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--source="): source=argument.trim_prefix("--source=").trim_suffix("/")+"/"

# null, если список повреждён. Имена проверяем, чтобы файл не попал за пределы своей папки.
static func parse(text):
	var json=JSON.new()
	if json.parse(text)!=OK or !(json.data is Dictionary): return null
	var data=json.data
	if !(data.get("launcher") is float) or !valid(data.get("game")): return null
	if !(data.get("songs") is Array): return null
	for song in data.songs:
		if !valid(song) or !(song.get("name") is String) or !song.name.is_valid_filename(): return null
	return data

static func valid(entry):
	if !(entry is Dictionary and entry.get("file") is String and entry.get("size") is float and entry.get("sha256") is String): return false
	return entry.size>0 and entry.sha256.length()==64 and RegEx.create_from_string("^[A-Za-z0-9][A-Za-z0-9._-]*$").search(entry.file)!=null

func saved():
	return parse(FileAccess.get_file_as_string(folder+MANIFEST)) if FileAccess.file_exists(folder+MANIFEST) else null

func remember(manifest):
	var path=folder+MANIFEST
	var file=FileAccess.open(path+".part",FileAccess.WRITE)
	if !file: return false
	file.store_string(JSON.stringify(manifest))
	var written=file.get_error()==OK
	file.close()
	return written and DirAccess.rename_absolute(path+".part",path)==OK

static func installed(path,entry):
	if !FileAccess.file_exists(path): return false
	var file=FileAccess.open(path,FileAccess.READ)
	return file!=null and file.get_length()==int(entry.size)

func latest():
	var body=await request(MANIFEST,"",MANIFEST_LIMIT)
	return parse(body.get_string_from_utf8()) if body!=null else null

func download(entry,path):
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var part=path+".part"
	var body=await request(entry.file,part,int(entry.size))
	var good=body!=null and installed(part,entry) and await digest(part)==entry.sha256
	if good: good=DirAccess.rename_absolute(part,path)==OK
	if !good and FileAccess.file_exists(part): DirAccess.remove_absolute(part)
	return good

# Возвращает тело ответа (пустое, если писали в файл) или null при ошибке.
func request(file,path,limit):
	var http=HTTPRequest.new()
	# Без потока: при обрыве связи отмена ждала бы поток и заморозила игру. За кадр читаем до одного CHUNK.
	http.download_chunk_size=CHUNK
	http.download_file=path
	http.body_size_limit=limit
	add_child(http)
	received=0
	var answer=[]
	http.request_completed.connect(func(result,code,_headers,body): answer.assign([result,code,body]))
	if http.request(source+file)!=OK:
		http.queue_free()
		return null
	var moved=Time.get_ticks_msec()
	while answer.is_empty():
		await get_tree().process_frame
		var now=http.get_downloaded_bytes()
		if now!=received:
			received=now
			moved=Time.get_ticks_msec()
		elif Time.get_ticks_msec()-moved>patience*1000: break
	http.cancel_request()
	http.queue_free()
	if answer.is_empty() or answer[0]!=HTTPRequest.RESULT_SUCCESS or answer[1]!=200: return null
	return answer[2]

# Считаем частями, чтобы не задерживать кадры: песни скачиваются и во время матча.
func digest(path):
	var file=FileAccess.open(path,FileAccess.READ)
	if !file: return ""
	var context=HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	var started=Time.get_ticks_usec()
	while file.get_position()<file.get_length():
		context.update(file.get_buffer(CHUNK))
		if Time.get_ticks_usec()-started>3000:
			await get_tree().process_frame
			started=Time.get_ticks_usec()
	# Иначе файл ещё открыт, когда вызвавший его переименовывает, и Windows отвечает отказом.
	file.close()
	return context.finish().hex_encode()

# Удаляет из папки всё, чего нет в списке нужных имён. Вложенные папки не трогает.
static func clean(path,keep):
	if !DirAccess.dir_exists_absolute(path): return
	for file in DirAccess.get_files_at(path):
		if file not in keep: DirAccess.remove_absolute(path.path_join(file))
