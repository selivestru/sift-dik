extends "res://ui/menus/menu_controls.gd"

signal inspect(id)
signal play(deck)
signal changed
signal volume_changed(percent)
signal effects_changed(percent)
signal update_accepted

const Browser=preload("res://ui/menus/card_browser.gd")
const VolumeSlider=preload("res://ui/volume_slider.gd")
const LanguageScreen=preload("res://ui/menus/language_screen.gd")
const HomeArt=preload("res://ui/menus/home_art.gd")
const LOGO=preload("res://art/icon.png")
enum Page { HOME, PLAY, DECKS, CARDS, EDIT, SOUND, LANGUAGE }
const SIDEBAR=324
# Громкость музыки и эффектов, пока игрок не выбрал свою.
const DEFAULT_VOLUME=50
const VOLUME_ROW=96
# Две строки громкости с отступом между ними.
const VOLUME_HEIGHT=220
var library=Decks.new()
var page=Page.HOME
var body=Control.new()
var music=AudioStreamPlayer.new()
const MUSIC_FADE=.8
var music_motion
var music_fade=1.0:
	set(value):
		music_fade=value
		apply_volume()
var audio_path="user://siftdik_audio.cfg"
var music_percent=DEFAULT_VOLUME
var effects_percent=DEFAULT_VOLUME
var volume_unsaved=false
var browser
var cached_browser
var modal
var toast
var toast_motion
var hero=-1
var artwork
var selected=-1
var draft=[]
var edit_index=-1
var title_field
var rows
var counts={}
var row_pool=Control.new()
var deck_rows={}
var empty_hint
var counter
var faction_caption
var preview
var preview_id=-1
var deck_scroll
# Что вышло: "update" — новая версия игры, "launcher" — новый SiftDIK.exe. Сообщает загрузчик.
var news=""
var notice

func _ready():
	library.load_local()
	add_child(body)
	row_pool.mouse_behavior_recursive=Control.MOUSE_BEHAVIOR_DISABLED
	add_child(row_pool)
	music.stream=preload("res://audio/menu-theme.mp3")
	add_child(music)
	load_volume()
	if DisplayServer.get_name()!="headless":
		music.play()
		Browser.warm_icons(get_tree())
		body.visibility_changed.connect(switch_music)
	toast=label(self,Rect2(),"",19,IVORY,true,HORIZONTAL_ALIGNMENT_CENTER)
	toast.add_theme_stylebox_override("normal",box(Color("401929f8"),RED,9))
	toast.z_index=100
	toast.hide()
	go(Page.HOME)
	if library.load_failed: notify(Lang.t("Не удалось прочитать колоды. Файл сохранён без изменений."))

func resize_menu(bounds):
	if position==bounds.position and size==bounds.size: return
	position=bounds.position
	size=bounds.size
	body.size=size
	row_pool.position=size+Vector2(32,32)
	toast.position=size*.5-Vector2(300,29)
	toast.size=Vector2(600,58)
	if modal:
		modal.size=size
		modal.get_child(0).position=(size-modal.get_child(0).size)*.5
	if is_node_ready() and body.visible: render()

func notify(message):
	if toast_motion: toast_motion.kill()
	toast.text=message
	toast.modulate.a=1
	toast.show()
	toast_motion=create_tween()
	toast_motion.tween_interval(1.45)
	toast_motion.tween_property(toast,"modulate:a",0,.25)
	toast_motion.tween_callback(toast.hide)

func apply_volume():
	music.volume_linear=music_percent/100.0*music_fade

# Музыка меню плавно уступает место плейлисту матча и так же возвращается.
func switch_music():
	if !is_inside_tree(): return
	var home=body.is_visible_in_tree()
	if music_motion: music_motion.kill()
	if home:
		music_fade=0
		music.play()
	music_motion=create_tween()
	music_motion.tween_property(self,"music_fade",float(home),MUSIC_FADE)
	if !home: music_motion.tween_callback(music.stop)

func set_volume(percent):
	music_percent=percent
	volume_unsaved=true
	apply_volume()
	volume_changed.emit(percent)

func set_effects_volume(percent):
	effects_percent=percent
	volume_unsaved=true
	effects_changed.emit(percent)

func load_volume():
	var config=ConfigFile.new()
	if config.load(audio_path)==OK:
		var value=config.get_value("audio","music",DEFAULT_VOLUME)
		if value is int: music_percent=clampi(value,0,100)
		var effects=config.get_value("audio","effects",DEFAULT_VOLUME)
		if effects is int: effects_percent=clampi(effects,0,100)
	apply_volume()

func save_volume():
	if !volume_unsaved: return
	var config=ConfigFile.new()
	config.set_value("audio","music",music_percent)
	config.set_value("audio","effects",effects_percent)
	if config.save(audio_path)==OK:
		volume_unsaved=false
	elif is_inside_tree() and toast.is_inside_tree():
		notify(Lang.t("Не удалось сохранить громкость"))

func _exit_tree():
	save_volume()

func confirm(title,message,accept,callback,cancel=Callable(),reset=Callable()):
	if modal: return
	hide_preview()
	changed.emit()
	toast.hide()
	get_viewport().gui_release_focus()
	modal=ColorRect.new()
	modal.color=Color("040914ce")
	modal.z_index=125
	place(self,modal,Rect2(Vector2.ZERO,size))
	var box_size=Vector2(536,228)
	var dialog=panel(modal,Rect2((size-box_size)*.5,box_size),PANEL,GOLD,12)
	label(dialog,Rect2(16,21,504,42),title,27,GOLD,true,HORIZONTAL_ALIGNMENT_CENTER)
	modal.set_meta("cancel",cancel)
	var desc=label(dialog,Rect2(28,67,480,69),message,19,IVORY,false,HORIZONTAL_ALIGNMENT_CENTER)
	desc.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var left=Rect2(30,155,224,46)
	if reset.is_valid():
		var discard=button(dialog,left,Lang.t("Сбросить","deck"),func():
			close_modal()
			reset.call())
		discard.add_theme_color_override("font_color",RED)
	else:
		button(dialog,left,Lang.t("Отмена"),dismiss)
	button(dialog,Rect2(282,155,224,46),accept,func():
		close_modal()
		callback.call()
	,true)

func close_modal():
	modal.hide()
	modal.queue_free()
	modal=null

func dismiss():
	var cancel=modal.get_meta("cancel")
	close_modal()
	if cancel.is_valid(): cancel.call()

func go(next):
	if next==Page.HOME and artwork and body.visible:
		artwork.advance()
		return
	var leaving_sound=page==Page.SOUND and next!=Page.SOUND
	page=next
	changed.emit()
	body.show()
	toast.hide()
	if page==Page.HOME:
		var ids=C.collection_ids()
		if ids.size()>1: ids.erase(hero)
		hero=ids.pick_random()
	if page==Page.PLAY:
		selected=first_playable()
	if size.x>0: render()
	if leaving_sound: save_volume()

func render():
	var old_name=title_field.text if title_field else ""
	var filters={}
	if browser and ((page==Page.EDIT and browser.draft!=null) or (page==Page.CARDS and browser.draft==null)):
		filters=browser.filter_state()
	if rows and is_instance_valid(rows):
		for row in rows.get_children():
			if row is Button: row.reparent(row_pool,false)
	rows=null
	empty_hint=null
	if cached_browser:
		cached_browser.park(size)
		if cached_browser.size!=browser_bounds().size: cached_browser=null
	clear_children(body,cached_browser)
	artwork=null
	browser=null
	preview=null
	preview_id=-1
	title_field=null
	panel(body,Rect2(Vector2.ZERO,size),INK,INK,0)
	if page==Page.HOME:
		home()
		return
	fade(body,Rect2(Vector2.ZERO,size),[Color("1c3044"),INK],[0,1])
	if page!=Page.EDIT: navigation()
	if page==Page.SOUND:
		sound_screen()
		return
	if page==Page.LANGUAGE:
		language_screen()
		return
	if page==Page.PLAY:
		play_screen()
		return
	if page==Page.EDIT:
		editor()
		if filters: title_field.text=old_name
	elif page==Page.DECKS:
		deck_screen()
		return
	if !cached_browser:
		prepare_browser(filters)
	else:
		cached_browser.draft=draft if page==Page.EDIT else null
		if !filters: cached_browser.clear_filters()
		else: cached_browser.update_counts()
	browser=cached_browser
	browser.focus_behavior_recursive=Control.FOCUS_BEHAVIOR_INHERITED
	browser.mouse_behavior_recursive=Control.MOUSE_BEHAVIOR_INHERITED
	browser.position=browser_bounds().position
	body.move_child(browser,-1)
	browser.show()

func browser_bounds():
	var origin=Vector2(SIDEBAR+32,28)
	return Rect2(origin,size-origin-Vector2(24,10))

# Одну сетку делят коллекция и редактор. Пересобираем её при смене размера.
func prepare_browser(filters={}):
	if cached_browser or !body.visible: return
	cached_browser=place(body,Browser.new(),browser_bounds())
	cached_browser.hide()
	cached_browser.inspect.connect(inspect.emit)
	cached_browser.added.connect(add_card)
	cached_browser.build(library,draft if page==Page.EDIT else null,filters)

# За пределами экрана по одной карте за кадр готовим текст и строки редактора.
func warm_collection():
	if cached_browser or page!=Page.HOME or !body.visible: return
	prepare_browser()
	var grid=cached_browser
	grid.park(size)
	for cell in grid.cells.values(): cell.hide()
	grid.show()
	for id in grid.cells:
		await get_tree().process_frame
		if cached_browser!=grid or page!=Page.HOME or !body.visible: break
		if !deck_rows.has(id): build_row(id)
		grid.cells[id].show()

func home():
	artwork=place(body,HomeArt.new(),Rect2(Vector2.ZERO,size))
	artwork.changed.connect(func(id): hero=id)
	artwork.start(hero)
	navigation(true)
	show_notice()

func set_news(kind):
	news=kind
	if page==Page.HOME and is_node_ready(): show_notice()

# Стоит только на главной, чтобы не мешать матчу и редактору колод. Внизу справа подпись карты.
func show_notice():
	if is_instance_valid(notice): notice.queue_free()
	notice=null
	if news=="": return
	var exe=news=="launcher"
	var extent=Vector2(440,132)
	notice=panel(body,Rect2(Vector2(size.x-extent.x-28,28),extent),Color("0a1220f2"),GOLD,10)
	notice.name="UpdateNotice"
	notice.mouse_filter=MOUSE_FILTER_STOP
	label(notice,Rect2(20,12,400,32),Lang.t("Вышло обновление"),22,GOLD,true)
	label(notice,Rect2(20,42,400,26),Lang.t("Скачайте новый SiftDIK.exe." if exe else "Перезапустите игру, чтобы установить его."),17)
	button(notice,Rect2(20,78,400,40),Lang.t("Открыть страницу" if exe else "Перезапустить игру"),update_accepted.emit,true)

func navigation(large=false):
	var w=SIDEBAR
	var x=18
	var y=(size.y-540)*.5 if large else 34
	if !large: panel(body,Rect2(-2,-2,w+2,size.y+4),Color("0a1220"),EDGE,0)
	var emblem=75 if large else 49
	picture(body,Rect2((w-emblem)*.5,y,emblem,emblem),LOGO)
	label(body,Rect2(0,y+emblem+5,w,69 if large else 50),"SiftDIK",57 if large else 36,IVORY,true,HORIZONTAL_ALIGNMENT_CENTER)
	var line_y=y+emblem+(92 if large else 68)
	divider(w*.5,line_y,w-x*2)
	var options=["Главная","Играть","Коллекция","Настройки","Выйти"]
	var actions=[go.bind(Page.HOME),go.bind(Page.PLAY),go.bind(Page.DECKS),go.bind(Page.SOUND),get_tree().quit]
	var active=page
	var collection=page in [Page.DECKS,Page.CARDS]
	if collection:
		options=["Колоды","Карты","Назад"]
		actions=[go.bind(Page.DECKS),go.bind(Page.CARDS),go.bind(Page.HOME)]
		active=0 if page==Page.DECKS else 1
	elif page in [Page.SOUND,Page.LANGUAGE]:
		options=["Звук","Язык","Назад"]
		actions=[go.bind(Page.SOUND),go.bind(Page.LANGUAGE),go.bind(Page.HOME)]
		active=0 if page==Page.SOUND else 1
	elif page==Page.PLAY:
		options=["Против бота","Назад"]
		actions=[select_bot,go.bind(Page.HOME)]
		active=0
	for i in options.size():
		var top=line_y+30+i*(72 if large else 62)
		if !large and i==options.size()-1: top=size.y-84
		var b=button(body,Rect2(x,top,w-x*2,55 if large else 48),Lang.t(options[i]),actions[i],i==active,24 if large else 19)
		if i!=active: b.add_theme_stylebox_override("normal",box(Color("0a122047"),Color("53668066")))
		if i==active: panel(b,Rect2(0,8,3,b.size.y-16),GOLD,GOLD)

func divider(x,y,width):
	panel(body,Rect2(x-width*.5,y,width,1),Color("917749"),Color("917749"),0)
	var jewel=panel(body,Rect2(x-4,y-4,9,9),GOLD,INK,0)
	jewel.pivot_offset=Vector2(4.5,4.5)
	jewel.rotation=PI/4

func sound_screen():
	var x=SIDEBAR+36
	var width=minf(size.x-x-36,920)
	label(body,Rect2(x,25,width,54),Lang.t("Звук"),32,GOLD,true)
	var row=panel(body,Rect2(x,95,width,264),PANEL,EDGE,14)
	volume_controls(row,Rect2(30,22,width-60,VOLUME_HEIGHT))

func language_screen():
	var x=SIDEBAR+36
	label(body,Rect2(x,25,size.x-x-36,54),Lang.t("Язык"),32,GOLD,true)
	var row=panel(body,Rect2(x,95,LanguageScreen.width()+60,LanguageScreen.TILE.y+60),PANEL,EDGE,14)
	LanguageScreen.tiles(row,Vector2(30,30),set_language,Lang.code)

# Тексты карт и строк колоды кэшированы, поэтому их собираем заново.
func set_language(code):
	var saved=Lang.choose(code)
	var warmed=cached_browser!=null
	if cached_browser:
		cached_browser.hide()
		cached_browser.queue_free()
		cached_browser=null
	for row in deck_rows.values(): row.queue_free()
	deck_rows.clear()
	counts.clear()
	changed.emit()
	render()
	if warmed: warm_collection()
	if library.load_failed: notify(Lang.t("Не удалось прочитать колоды. Файл сохранён без изменений."))
	elif !saved: notify(Lang.t("Не удалось сохранить язык"))

# Музыка и эффекты. Такой же блок стоит в меню паузы.
func volume_controls(parent,rect):
	volume_row(parent,Rect2(rect.position,Vector2(rect.size.x,VOLUME_ROW)),
		"Volume",Lang.t("Громкость музыки"),music_percent,set_volume)
	volume_row(parent,Rect2(rect.position+Vector2(0,VOLUME_HEIGHT-VOLUME_ROW),Vector2(rect.size.x,VOLUME_ROW)),
		"EffectsVolume",Lang.t("Громкость эффектов"),effects_percent,set_effects_volume)

# Подпись, проценты и ползунок.
func volume_row(parent,rect,id,caption,value,apply):
	var group=place(parent,Control.new(),rect)
	group.mouse_filter=MOUSE_FILTER_IGNORE
	label(group,Rect2(0,0,rect.size.x-100,36),caption,22,IVORY,true)
	var percent=label(group,Rect2(rect.size.x-100,0,100,36),str(value)+"%",24,GOLD,true,HORIZONTAL_ALIGNMENT_RIGHT)
	var slider=VolumeSlider.new()
	slider.name=id
	slider.value=value
	# Концы полосы выравниваем по краям подписей.
	var overhang=slider.margin()-slider.thickness*.5
	place(group,slider,Rect2(-overhang,rect.size.y-52,rect.size.x+overhang*2,48))
	slider.changed.connect(func(next):
		apply.call(next)
		percent.text=str(next)+"%")
	slider.released.connect(save_volume)

func play_screen():
	var x=SIDEBAR+36
	label(body,Rect2(x,25,650,54),Lang.t("Выберите колоду"),32,GOLD,true)
	if selected<0 or selected>=library.items.size(): selected=first_playable()
	if selected<0:
		no_decks()
		return
	deck_grid(108,true)
	var deck=library.items[selected]
	var ready=library.playable(deck)
	var hint=Decks.title(deck)
	if !ready: hint=Lang.t("В колоде %d из 40 карт. Дополните её в коллекции.") % deck.cards.size()
	if !library.valid(deck.cards): hint=Lang.t("Исправьте состав в редакторе. Допустимо до трёх фракций.")
	label(body,Rect2(x,size.y-87,size.x-x-300,52),hint,18,DIM if ready else RED)
	button(body,Rect2(size.x-268,size.y-88,228,54),Lang.t("Играть"),launch,true,23).disabled=!ready

# Первая готовая к игре колода, иначе просто первая. -1, если колод нет.
func first_playable():
	for i in library.items.size():
		if library.playable(library.items[i]): return i
	return -1 if library.items.is_empty() else 0

func select_bot():
	choose(first_playable())

func launch():
	if selected<0: return
	var deck=library.items[selected].duplicate(true)
	if !library.playable(deck): return
	deck.factions=Decks.factions(deck.cards)
	play.emit(deck)

func deck_screen():
	label(body,Rect2(SIDEBAR+34,22,420,54),Lang.t("Мои колоды"),30,GOLD,true)
	button(body,Rect2(size.x-253,28,214,44),Lang.t("+   Новая колода"),edit.bind(-1),true)
	if library.items:
		deck_grid(108,false)
	else: no_decks()

func no_decks():
	var center=Vector2((size.x+SIDEBAR)*.5,size.y*.5)
	for i in [-1,1,0]:
		var tile=panel(body,Rect2(center+Vector2(i*49-52,-147),Vector2(104,145)),PANEL,GOLD,9)
		tile.pivot_offset=Vector2(52,145)
		tile.rotation=i*.21
		picture(tile,Rect2(24,43,56,56),LOGO)
	label(body,Rect2(center.x-300,center.y+34,600,44),Lang.t("У вас пока нет колод"),28,IVORY,true,HORIZONTAL_ALIGNMENT_CENTER)
	button(body,Rect2(center.x-128,center.y+99,256,51),Lang.t("Создать колоду"),edit.bind(-1),true,20)

func deck_grid(y,picking):
	var width=size.x-SIDEBAR-64
	const COLUMNS=4
	var grid=scroll(body,Rect2(SIDEBAR+34,y,width,size.y-y-(106 if picking else 24)),COLUMNS,22)
	deck_scroll=grid.get_parent()
	if cached_browser: body.move_child(cached_browser,-1)
	var w=floorf((width-22-22*(COLUMNS-1))/COLUMNS)
	for i in library.items.size():
		var deck=library.items[i]
		var cards=deck.cards
		var tile=button(grid,Rect2(),"",choose.bind(i) if picking else edit.bind(i),picking and i==selected)
		tile.custom_minimum_size=Vector2(w,305)
		if cards:
			var id=cards[0]
			var rect=Rect2(5,5,w-10,232)
			portrait(tile,rect,id)
			fade(tile,rect,[Color("0b132100"),INK],[.55,1])
			var factions=Decks.factions(cards)
			for j in factions.size():
				picture(tile,Rect2(w*.5-20+(j-(factions.size()-1)*.5)*47,191,40,40),C.Factions.icon(factions[j]))
		else: picture(tile,Rect2(w*.5-38,85,76,76),LOGO)
		var short_deck=cards.size()!=Decks.SIZE
		if picking and selected==i:
			var badge=panel(tile,Rect2(10,11,95,29),INK,GOLD,4)
			label(badge,Rect2(0,0,95,29),Lang.t("Выбрано"),15,GOLD,true,HORIZONTAL_ALIGNMENT_CENTER)
		if short_deck:
			var mark=panel(tile,Rect2(w-49,11,38,38),Color("bc263b"),RED,19)
			label(mark,Rect2(0,0,38,37),"!",27,IVORY,true,HORIZONTAL_ALIGNMENT_CENTER)
		label(tile,Rect2(8,237,w-16,36),Decks.title(deck),20,IVORY,true,HORIZONTAL_ALIGNMENT_CENTER)
		label(tile,Rect2(8,270,w-16,26),"%d / 40" % cards.size(),16,RED if short_deck else GOLD,true,HORIZONTAL_ALIGNMENT_CENTER)
	return grid

func choose(index):
	if selected==index: return
	var offset=deck_scroll.scroll_vertical
	selected=index
	render()
	deck_scroll.set_deferred("scroll_vertical",offset)

func edit(index):
	edit_index=index
	draft=[] if index<0 else library.items[index].cards.duplicate()
	go(Page.EDIT)

func editor():
	panel(body,Rect2(-1,-1,SIDEBAR+1,size.y+2),INK,EDGE,0)
	button(body,Rect2(16,19,124,36),Lang.t("←   Колоды"),leave_editor,false,16)
	if edit_index>=0:
		var del=button(body,Rect2(202,19,104,36),Lang.t("Удалить"),ask_remove,false,16)
		del.add_theme_color_override("font_color",RED)
	var title="" if edit_index<0 else Decks.title(library.items[edit_index])
	title_field=entry(body,Rect2(16,69,290,44),Lang.t("Новая колода"),title)
	title_field.max_length=32
	faction_caption=label(body,Rect2(17,120,290,36),"",17,DIM)
	rows=scroll(body,Rect2(14,169,SIDEBAR-24,size.y-299),1,7)
	counter=label(body,Rect2(18,size.y-117,286,33),"",21,GOLD,true,HORIZONTAL_ALIGNMENT_CENTER)
	button(body,Rect2(16,size.y-72,290,52),Lang.t("Готово"),done,true,21)
	preview=Card.new()
	preview.scale=Vector2.ONE*.8
	preview.z_index=45
	preview.hide()
	body.add_child(preview)
	update_list()

func update_list():
	hide_preview()
	counter.text="%d / 40" % draft.size()
	var amounts={}
	for id in draft: amounts[id]=amounts.get(id,0)+1
	for row in rows.get_children():
		if row is Button and !amounts.has(row.get_meta("card_id")):
			row.reparent(row_pool,false)
	var names=[]
	for faction in Decks.factions(draft): names.append(C.Factions.title(faction))
	faction_caption.text="  ·  ".join(names) if names else Lang.t("До трёх фракций")
	if draft and !names: faction_caption.text=Lang.t("Больше трёх фракций")
	var font_size=17
	while font_size>11 and Fonts.body.get_string_size(faction_caption.text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>faction_caption.size.x:
		font_size-=1
	faction_caption.add_theme_font_size_override("font_size",font_size)
	var ids=amounts.keys()
	ids.sort_custom(Browser.before)
	if !ids:
		if !is_instance_valid(empty_hint):
			empty_hint=label(rows,Rect2(),Lang.t("Выберите карты справа"),18,DIM,false,HORIZONTAL_ALIGNMENT_CENTER)
			empty_hint.custom_minimum_size=Vector2(274,74)
	elif is_instance_valid(empty_hint):
		empty_hint.free()
		empty_hint=null
	for i in ids.size():
		var id=ids[i]
		if !deck_rows.has(id): build_row(id)
		var row=deck_rows[id]
		if row.get_parent()!=rows: row.reparent(rows,false)
		if row.get_index()!=i: rows.move_child(row,i)
		counts[id].text=str(amounts[id])
	if browser: browser.update_counts()

func build_row(id):
	var data=C.lookup(id)
	var row=button(row_pool,Rect2(),"",remove_card.bind(id))
	row.custom_minimum_size=Vector2(276,49)
	row.add_theme_stylebox_override("hover",box(PANEL,MINT))
	row.add_theme_stylebox_override("pressed",box(PANEL,GOLD))
	row.mouse_entered.connect(show_preview.bind(id,row))
	row.mouse_exited.connect(hide_preview)
	# Портрет проявляется под концом названия и заканчивается перед счётчиком.
	var art=Rect2(112,2,128,45)
	var strip=place(row,Control.new(),art)
	strip.mouse_filter=MOUSE_FILTER_IGNORE
	strip.clip_contents=true
	var sidebar_art="res://art/"+data.art+"_sidebar.webp"
	if ResourceLoader.exists(sidebar_art):
		picture(strip,Rect2(0,0,162,45),load(sidebar_art),TextureRect.STRETCH_SCALE)
	else:
		portrait(strip,Rect2(0,0,162,45),id)
	fade(row,art,[PANEL,Color(PANEL,.728),Color(PANEL,.464),Color(PANEL,.16),Color(PANEL,.096)],
		[0,.18,.46,.82,1],true)
	var gem=panel(row,Rect2(6,7,35,35),Color("143e68"),Color("65b7e9"),18)
	var digits=str(data.energy)
	var origin=gem.size*.5-Fonts.ink_bounds(Fonts.display,digits,20).get_center()
	gem.draw.connect(func(): gem.draw_string(Fonts.display,origin,digits,HORIZONTAL_ALIGNMENT_LEFT,-1,20,IVORY))
	var title=label(row,Rect2(49,0,191,49),C.title(data),17,IVORY,true)
	title.add_theme_constant_override("outline_size",4)
	title.add_theme_color_override("font_outline_color",INK)
	counts[id]=label(row,Rect2(240,0,34,49),"",21,GOLD,true,HORIZONTAL_ALIGNMENT_CENTER)
	row.set_meta("card_id",id)
	deck_rows[id]=row

func show_preview(id,row):
	if modal or !row.is_inside_tree(): return
	preview_id=id
	preview.setup(id)
	preview.position=Vector2(SIDEBAR+153,clampf(row.get_global_rect().get_center().y-global_position.y,212,size.y-212))
	preview.queue_redraw()
	preview.show()

func hide_preview():
	preview_id=-1
	if preview: preview.hide()

func add_card(id):
	var message=library.issue(draft,id)
	if message:
		notify(message)
		return
	draft.append(id)
	update_list()

func remove_card(id):
	draft.erase(id)
	update_list()

func done():
	if draft and !Decks.factions(draft):
		notify(Lang.t("Оставьте в колоде не больше трёх фракций"))
		return
	if draft.size()!=Decks.SIZE:
		var warning=Lang.t("«Сбросить» удалит сохранённую колоду." if edit_index>=0 else "«Сбросить» удалит черновик.")
		var message=Lang.t("В колоде %d из 40 карт. Для игры нужны все 40.\n%s") % [draft.size(),warning]
		confirm(Lang.t("Неполная колода"),message,Lang.t("Сохранить"),save_deck,Callable(),reset_deck)
	else: save_deck()

func reset_deck():
	if edit_index>=0:
		remove_deck()
	else:
		draft=[]
		go(Page.DECKS)

func save_deck():
	var title=title_field.text
	# Непереименованная готовая колода хранит исходное название и переводится дальше.
	if edit_index>=0 and title.strip_edges()==Decks.title(library.items[edit_index]): title=library.items[edit_index].name
	if library.store_deck(edit_index,title,draft): go(Page.DECKS)
	else: notify(Lang.t("Не удалось сохранить колоду"))

func ask_remove():
	confirm(Lang.t("Удалить колоду?"),Lang.t("Колода «%s» будет удалена.") % Decks.title(library.items[edit_index]),Lang.t("Удалить"),remove_deck)

func remove_deck():
	if library.remove(edit_index): go(Page.DECKS)
	else: notify(Lang.t("Не удалось удалить колоду"))

func dirty():
	if page!=Page.EDIT: return false
	if edit_index<0: return !draft.is_empty() or !title_field.text.strip_edges().is_empty()
	var saved=library.items[edit_index]
	return draft!=saved.cards or title_field.text.strip_edges()!=Decks.title(saved)

func back():
	if modal: dismiss()
	elif page==Page.EDIT:
		if draft.size()==Decks.SIZE and dirty():
			confirm(Lang.t("Выйти без сохранения?"),Lang.t("Изменения в колоде будут потеряны."),Lang.t("Выйти","editor"),go.bind(Page.DECKS))
		else: leave_editor()
	elif page!=Page.HOME: go(Page.HOME)

func leave_editor():
	if dirty(): done()
	else: go(Page.DECKS)

func card_at(point):
	if modal or !body.visible or !browser or preview_id>=0: return null
	return browser.card_at(point)
