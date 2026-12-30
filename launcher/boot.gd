extends Control

# Первый экран SiftDIK.exe. Скачивает или обновляет игру и открывает стол.
# Карты, перевод и меню лежат в пакете, поэтому здесь нельзя ссылаться на файлы вне launcher/ и fonts/. Исключение — логотип.
const LOGO=preload("res://art/icon.png")
const Content=preload("res://launcher/content.gd")
const Updates=preload("res://launcher/updates.gd")
const DISPLAY=preload("res://fonts/beaufort_bold.woff2")
const BODY=preload("res://fonts/beaufort_regular.woff2")
const GOLD=Color("e5bc76")
const INK=Color("101528")
const MILK=Color("fff2d6")
const ATTEMPTS=3
const TEXTS={
	"ru":{"check":"Проверяем обновления…","load":"Скачиваем игру: %s из %s МБ","start":"Запускаем…",
		"failed":"Не удалось скачать игру.\nПроверьте интернет и свободное место на диске.",
		"outdated":"Нужна новая версия SiftDIK.exe.\nСкачайте её на странице игры.",
		"retry":"Повторить","page":"Открыть страницу","quit":"Выйти"},
	"en":{"check":"Checking for updates…","load":"Downloading the game: %s of %s MB","start":"Starting…",
		"failed":"The game could not be downloaded.\nCheck your internet connection and free disk space.",
		"outdated":"A new version of SiftDIK.exe is required.\nDownload it from the game page.",
		"retry":"Try Again","page":"Open Page","quit":"Quit"},
}

var content=Content.new()
var texts=TEXTS.en
var status=Label.new()
var bar=ProgressBar.new()
var buttons=HBoxContainer.new()
var total=0

func _ready():
	texts=TEXTS[language()]
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	build()
	add_child(content)
	start()

static func language():
	var config=ConfigFile.new()
	config.load("user://siftdik_language.cfg")
	var code=str(config.get_value("language","code",OS.get_locale_language()))
	return code if TEXTS.has(code) else "en"

func build():
	var back=ColorRect.new()
	back.color=INK
	back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(back)
	var center=CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(center)
	var column=VBoxContainer.new()
	column.custom_minimum_size.x=620
	column.add_theme_constant_override("separation",24)
	center.add_child(column)
	var logo=TextureRect.new()
	logo.texture=LOGO
	logo.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size.y=110
	column.add_child(logo)
	var title=Label.new()
	title.text="SiftDIK"
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font",DISPLAY)
	title.add_theme_font_size_override("font_size",64)
	title.add_theme_color_override("font_color",GOLD)
	column.add_child(title)
	bar.custom_minimum_size.y=14
	bar.show_percentage=false
	bar.max_value=1
	bar.step=0
	bar.add_theme_stylebox_override("background",box(Color("1c3044"),Color(GOLD,.5)))
	bar.add_theme_stylebox_override("fill",box(GOLD,GOLD))
	column.add_child(bar)
	status.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	# Две строки занимают место всегда, чтобы экран не прыгал.
	status.custom_minimum_size.y=64
	status.add_theme_font_override("font",BODY)
	status.add_theme_font_size_override("font_size",22)
	status.add_theme_color_override("font_color",MILK)
	column.add_child(status)
	buttons.alignment=BoxContainer.ALIGNMENT_CENTER
	buttons.custom_minimum_size.y=48
	buttons.add_theme_constant_override("separation",20)
	column.add_child(buttons)
	show_buttons({"quit":get_tree().quit})

static func box(fill,edge):
	var style=StyleBoxFlat.new()
	style.bg_color=fill
	style.border_color=edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.set_content_margin_all(4)
	return style

func show_buttons(actions):
	for child in buttons.get_children():
		buttons.remove_child(child)
		child.queue_free()
	for key in actions:
		var button=Button.new()
		button.name=key
		button.text=texts[key]
		button.custom_minimum_size=Vector2(200,48)
		button.add_theme_font_override("font",DISPLAY)
		button.add_theme_font_size_override("font_size",20)
		button.add_theme_color_override("font_color",MILK)
		button.add_theme_color_override("font_hover_color",GOLD)
		for state in ["normal","hover","pressed","focus"]:
			button.add_theme_stylebox_override(state,box(Color("1c3044"),Color(GOLD,.5 if state=="normal" else 1.0)))
		button.pressed.connect(actions[key])
		buttons.add_child(button)

func _process(_delta):
	if total<=0: return
	bar.value=float(content.received)/total
	status.text=texts.load%[megabytes(content.received),megabytes(total)]

static func megabytes(bytes):
	return "%.1f"%(bytes/1048576.0)

func start():
	show_buttons({"quit":get_tree().quit})
	status.text=texts.check
	bar.value=0
	var old=content.saved()
	if old and !content.installed(pack(old),old.game): old=null
	var fresh=await content.latest()
	var outdated=fresh!=null and fresh.launcher>Content.LAUNCHER
	if fresh and !outdated and await install(fresh): launch(fresh)
	# Без связи и при неудачном обновлении запускаем то, что уже скачано.
	elif old: launch(old,Updates.EXE if outdated else "")
	elif outdated: fail(texts.outdated,{"page":OS.shell_open.bind(Updates.PAGE),"quit":get_tree().quit})
	else: fail(texts.failed,{"retry":start,"quit":get_tree().quit})

func pack(manifest):
	return content.folder+manifest.game.file

func install(manifest):
	var path=pack(manifest)
	for i in ATTEMPTS:
		if content.installed(path,manifest.game): break
		total=int(manifest.game.size)
		await content.download(manifest.game,path)
		total=0
	return content.installed(path,manifest.game) and content.remember(manifest)

func fail(text,actions):
	bar.value=0
	status.text=text
	show_buttons(actions)

func launch(manifest,news=""):
	bar.value=1
	status.text=texts.start
	show_buttons({})
	content.clean(content.folder,[manifest.game.file,Content.MANIFEST])
	# Сюда игрок может положить свои песни.
	DirAccess.make_dir_recursive_absolute("user://music")
	# Стол открывается не сразу, поэтому сначала показываем надпись.
	# После смены сцены этот экран уже вне дерева, поэтому дерево запоминаем.
	var tree=get_tree()
	await tree.process_frame
	await tree.process_frame
	if !ProjectSettings.load_resource_pack(pack(manifest)) or tree.change_scene_to_file("res://table.tscn")!=OK:
		# Файл повреждён уже на диске, «Повторить» скачает его заново.
		DirAccess.remove_absolute(pack(manifest))
		fail(texts.failed,{"retry":start,"quit":tree.quit})
		return
	# Сцена сменится в конце кадра, поэтому стол уже найдёт этот узел.
	var updates=Updates.new()
	updates.news=news
	tree.root.add_child(updates)
	updates.run(manifest)
