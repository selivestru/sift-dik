extends "res://launcher/content.gd"

# Живёт рядом со столом, пока идёт игра: докачивает песни и узнаёт о новых версиях.
# Меню находит этот узел по имени Updates и пользуется news, announced и act(). Не меняй их без нового LAUNCHER.
signal announced(kind)

const FAILURES=3
const PAGE="https://github.com/selivestru/sift-dik/releases/tag/content"
# Перезапуск скачает новую игру. Новый EXE игрок скачивает сам.
const UPDATE="update"
const EXE="launcher"

# Секунды между проверками. Для проверки у себя: --check-every=5
var interval=600.0
var news=""
var current
var busy=false

func _init():
	super()
	name="Updates"
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--check-every="): interval=maxf(1,argument.trim_prefix("--check-every=").to_float())

func run(manifest):
	current=manifest
	sync(manifest)
	while true:
		await get_tree().create_timer(interval).timeout
		await check()

func check():
	var fresh=await latest()
	if !fresh: return
	if fresh.launcher>LAUNCHER: announce(EXE)
	elif fresh.game.sha256!=current.game.sha256: announce(UPDATE)
	else:
		# Игра прежняя, могли появиться только песни. Заодно повторяем прерванную загрузку.
		current=fresh
		remember(fresh)
		sync(fresh)

func announce(kind):
	if news==kind: return
	news=kind
	announced.emit(kind)

func act():
	if news==EXE:
		OS.shell_open(PAGE)
		return
	OS.set_restart_on_exit(true,OS.get_cmdline_args()+PackedStringArray(["--"])+OS.get_cmdline_user_args())
	get_tree().quit()

# Песни скачиваются по одной. Плеер видит готовые в начале каждого матча.
func sync(manifest):
	if busy: return false
	busy=true
	var path=folder+"songs/"
	clean(path,manifest.songs.map(func(song): return song.name+".ogg"))
	var failures=0
	for song in manifest.songs:
		var target=path+song.name+".ogg"
		# Заменённую песню узнаём по размеру.
		if installed(target,song): continue
		if await download(song,target): failures=0
		else: failures+=1
		# Связи нет. Остальное скачается после следующей проверки.
		if failures==FAILURES: break
	busy=false
	return failures==0
