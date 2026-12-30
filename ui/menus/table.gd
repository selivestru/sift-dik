extends Node2D

const GOLD = Color("e5bc76")
const INK = Color("101528")
const MILK = Color("fff2d6")
const Field=preload("res://ui/board/field.gd")
var field
var menu=preload("res://ui/menus/main_menu.gd").new()
const CardView = preload("res://ui/cards/card.gd")
const Lang=CardView.Lang
const LanguageScreen=preload("res://ui/menus/language_screen.gd")
# Экран первого запуска. Пока он открыт, остальное не реагирует.
var language_screen=null
var close_rect:Rect2
var screen:Rect2
var fan=preload("res://ui/menus/card_fan.gd").new()
var full_art=false
var viewing:
	get: return inspected.card_id if inspected else -1
var inspected:
	get: return fan.selected
var viewer=Node2D.new()
var tooltip=preload("res://ui/cards/hover_tip.gd").new()
var effects=preload("res://ui/menus/effects_panel.gd").new()
# Боец с поля, открытый в просмотре. Для карт из руки и коллекции пусто.
var inspected_unit=null
# Постоянные прибавки открытой карты из руки.
var inspected_stats=null
var inspected_grants=[]
var background=GradientTexture2D.new()
var playlist=preload("res://audio/playlist.gd").new()
var pause=preload("res://ui/menus/pause_menu.gd").new()
var player=preload("res://ui/board/music_player.gd").new()

func _ready():
	# Тесты и замеры создают стол сами: язык у них исходный и не зависит от настроек игрока.
	var main=get_tree().current_scene==self
	var known=!main or Lang.restore()
	get_tree().auto_accept_quit=false
	get_window().close_requested.connect(request_close)
	background.width=512
	background.height=512
	background.fill=GradientTexture2D.FILL_RADIAL
	background.fill_from=Vector2(.5,.5)
	background.fill_to=Vector2(1,.5)
	background.gradient=Gradient.new()
	background.gradient.offsets=PackedFloat32Array([0,.5,1])
	background.gradient.colors=PackedColorArray([Color("192f42"),Color("142537"),Color("090e1c")])
	process_mode=PROCESS_MODE_ALWAYS
	var art_cache=preload("res://ui/cards/art_cache.gd").new()
	art_cache.loaded.connect(menu.warm_collection)
	add_child(art_cache)
	add_child(playlist)
	# Плеер стоит в дереве раньше меню, чтобы окно подтверждения перехватывало щелчки.
	player.playlist=playlist
	player.z_index=122
	add_child(player)
	player.hide()
	player.volume_changed.connect(menu.set_volume)
	menu.volume_changed.connect(func(percent):
		playlist.volume=percent/100.0
		player.volume=percent)
	player.volume_released.connect(menu.save_volume)
	menu.effects_changed.connect(func(percent):
		if field: field.sounds.volume=percent/100.0)
	menu.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(menu)
	pause.menu=menu
	pause.z_index=124
	add_child(pause)
	pause.resumed.connect(resume_match)
	pause.surrendered.connect(surrender)
	menu.play.connect(start_match)
	menu.inspect.connect(open_viewer)
	menu.changed.connect(tooltip.hide)
	add_child(fan)
	fan.z_index=180
	fan.hide()
	fan.dismissed.connect(close_viewer)
	fan.illustration_requested.connect(show_art)
	fan.original_toggled.connect(update_effects)
	add_child(effects)
	effects.z_index=190
	add_child(viewer)
	viewer.z_index=200
	get_viewport().size_changed.connect(resize_table)
	resize_table()
	viewer.draw.connect(draw_viewer)
	add_child(tooltip)
	if !known: ask_language()
	# Узел загрузчика есть только в маленьком SiftDIK.exe.
	var updates=get_tree().root.get_node_or_null("Updates")
	if updates:
		menu.set_news(updates.news)
		updates.announced.connect(menu.set_news)
		menu.update_accepted.connect(updates.act)

func ask_language():
	language_screen=LanguageScreen.new()
	language_screen.z_index=300
	add_child(language_screen)
	language_screen.resize(screen)
	language_screen.chosen.connect(func(code):
		language_screen.queue_free()
		language_screen=null
		menu.set_language(code))

func request_close():
	if !menu.dirty():
		get_tree().quit()
		return
	if menu.modal: menu.dismiss()
	if full_art: close_viewer()
	if viewing>=0: close_viewer()
	menu.confirm(Lang.t("Закрыть игру?"),Lang.t("Несохранённые изменения в колоде будут потеряны."),Lang.t("Выйти"),get_tree().quit)

func start_match(deck,shuffle_cards=true):
	tooltip.hide()
	menu.body.hide()
	menu.toast.hide()
	field=Field.new()
	field.process_mode=PROCESS_MODE_PAUSABLE
	field.player_deck=deck
	field.shuffle_cards=shuffle_cards
	field.area=screen
	field.inspect.connect(open_viewer)
	field.inspect_unit.connect(open_unit)
	field.leave_requested.connect(return_home)
	add_child(field)
	field.sounds.volume=menu.effects_percent/100.0
	field.reset()
	playlist.volume=menu.music_percent/100.0
	# Без окна музыка не нужна: звучащий поток при выходе из теста считается утечкой.
	if DisplayServer.get_name()!="headless":
		playlist.scan()
		playlist.begin()
	player.volume=menu.music_percent
	player.close_now()
	player.show()

func open_pause():
	if field.game.ending: return
	tooltip.hide()
	field.tab_held=false
	get_tree().paused=true
	pause.open()

func surrender():
	resume_match()
	field.surrender()

func resume_match():
	get_tree().paused=false

func return_home():
	field.hide()
	field.queue_free()
	field=null
	inspected_unit=null
	effects.clear()
	playlist.finish()
	player.hide()
	pause.close()
	resume_match()
	menu.go(menu.Page.HOME)

func hovered_card(point):
	if viewing>=0:
		if full_art or fan.dragging or (fan.motion and fan.motion.is_running()): return null
		return inspected
	if !field: return menu.card_at(point)
	if field.choice.visible: return field.choice.card_at(point)
	if field.mulligan.visible: return field.mulligan.card_at(point)
	if field.swap.active(): return field.swap.card_at(point)
	if field.picker.active(): return field.picker.card_at(point)
	if field.drag!=null or field.game.ending or field.intro: return null
	var top=null
	for card in field.hand:
		if !card.visible or (top!=null and card.z_index<top.z_index): continue
		if Rect2(-173,-250,346,504).has_point(card.to_local(point)): top=card
	return top

func over_player(point):
	return player.visible and player.has_card_point(to_local(point))

func update_tips(point):
	if language_screen or menu.modal or pause.opened or (menu.browser and menu.browser.popup_open()):
		tooltip.hide()
		return
	if viewing<0 and over_player(point):
		tooltip.hide()
		return
	var card=hovered_card(point)
	var id=""
	var skills=[]
	var cursor=to_local(point)
	if card:
		# На картах в руке подсказок нет. Они есть в просмотре по ПКМ.
		if card.get_parent()==field and !field.mulligan.visible:
			tooltip.hide()
			return
		var local=card.to_local(point)
		if card.spell and card.speed_rect.has_point(local):
			tooltip.display([card.data.speed],cursor,screen)
			return
		skills=card.skill_tip(local)
		id=card.faction_at(local)
	elif viewing<0 and !field and menu.browser and menu.preview_id<0:
		id=menu.browser.faction_at(point)
	elif viewing<0 and field and !field.choice.visible and !field.mulligan.visible and field.drag==null and !field.game.ending:
		# Между движущимися картами курсор может на мгновение попасть на скамейку.
		if field.hover<0:
			skills=field.skill_tip(field.to_local(point))
		id=field.deck_faction_at(field.to_local(point))
	if id!="": tooltip.display([id],cursor,screen)
	elif skills: tooltip.display(skills,cursor,screen)
	else: tooltip.hide()

func open_unit(unit):
	open_viewer(unit.card_id)
	inspected_unit=unit
	update_effects()

# Пока просмотр открыт, ответ соперника может изменить бойца или убрать его с поля.
func update_effects():
	if viewing<0 or (!inspected_grants and (inspected_unit==null or !field)):
		effects.clear()
		return
	var source=inspected_unit
	var present=source!=null and field and field.game.units.any(func(u): return is_same(u,inspected_unit))
	var state={"current":inspected_stats,"grants":inspected_grants,"silenced":false,"countdown":null,"skills":null}
	var rows=[]
	if inspected_grants: rows=effects.Rows.from_grants(inspected_grants)
	elif present:
		var stats=Vector2i(source.power,maxi(0,source.life))
		# До конца смены раунда не показываем будущие значения.
		if field.intro and !field.intro.landed:
			source=field.intro.state(inspected_unit)
			stats=field.flights.visible_stats(inspected_unit,stats)
			stats.y+=field.intro.lost(inspected_unit)
		state.current=stats
		state.silenced=source.silenced
		var mark=field.countdown_mark(inspected_unit)
		if mark!=null: state.countdown=mark.number
		# Безмолвие на карте показывает крест, поэтому в плашке его значка нет.
		var keys=field.skill_icons(source).filter(func(key): return key!="Безмолвие")
		if keys or !source.silenced: state.skills=keys
		if stats.y>0: rows=effects.Rows.build(source)
	show_state(state)
	if rows.is_empty() or full_art or fan.index!=0 or fan.original: effects.clear()
	else: effects.display(rows,screen,fan.BAR_HEIGHT)

# Центральная карта показывает текущее состояние или, по кнопке, исходные данные.
func show_state(state):
	var card=fan.cards[0]
	fan.comparable=differs(card,state)
	if !fan.comparable: fan.original=false
	if fan.original: state={"current":null,"grants":[],"silenced":false,"countdown":null,"skills":null}
	for key in state: card.set(key,state[key])

func differs(card,state):
	var data=CardView.Catalog.lookup(card.card_id)
	if state.silenced or state.grants.any(func(grant): return grant.get("discount",0)!=0): return true
	if state.current!=null and state.current!=Vector2i(data.attack,data.health): return true
	if state.countdown!=null and state.countdown!=data.get("countdown"): return true
	if state.skills==null: return false
	var now=state.skills.duplicate()
	var printed=card.printed_keys().duplicate()
	now.sort()
	printed.sort()
	return now!=printed

# stats и grants — характеристики и прибавки карты из руки, если её усилили.
func open_viewer(card_id,stats=null,grants=[]):
	inspected_unit=null
	inspected_grants=grants
	inspected_stats=stats
	effects.clear()
	full_art=false
	fan.open(CardView.Catalog.related_ids(card_id))
	fan.cards[0].current=stats
	fan.cards[0].grants=grants
	update_effects()
	tooltip.hide()
	# Партия за просмотром идёт дальше, поле лишь отпускает наведение.
	if field:
		field.tab_held=false
	else:
		menu.hide_preview()
		menu.body.mouse_behavior_recursive=Control.MOUSE_BEHAVIOR_DISABLED
		get_viewport().gui_release_focus()
	viewer.queue_redraw()

func show_art():
	full_art=true
	tooltip.hide()
	fan.hide()
	viewer.queue_redraw()

func close_viewer():
	tooltip.hide()
	if full_art:
		full_art=false
		fan.show()
	else:
		fan.clear()
		inspected_unit=null
		inspected_grants=[]
		effects.clear()
		if !field: menu.body.mouse_behavior_recursive=Control.MOUSE_BEHAVIOR_INHERITED
	viewer.queue_redraw()

func resize_table():
	var size=get_viewport_rect().size
	position=(size-Vector2(1280,800))*.5
	screen=Rect2(-position,size)
	menu.resize_menu(screen)
	if language_screen: language_screen.resize(screen)
	pause.resize(screen)
	player.place(screen)
	if field:
		field.area=screen
		field.choice.queue_redraw()
		field.mulligan.queue_redraw()
		field.dirty=true
	close_rect=Rect2(screen.end.x-90,screen.position.y+20,64,64)
	fan.resize(screen)
	viewer.queue_redraw()
	queue_redraw()

func shade_edge(y,depth):
	var a=Vector2(screen.position.x,y)
	var b=Vector2(screen.end.x,y)
	var step=Vector2(0,depth)
	var dark=Color("080b14ee")
	var clear=Color("080b1400")
	viewer.draw_polygon([a,b,b+step,a+step],[dark,dark,clear,clear])

func draw_viewer():
	if viewing<0: return
	if full_art: draw_full_art()
	var close_center=close_rect.get_center()
	viewer.draw_circle(close_center,27,INK)
	viewer.draw_circle(close_center,27,GOLD,false,1.6,true)
	for side in [-1,1]:
		var d=Vector2(9,side*9)
		viewer.draw_line(close_center-d,close_center+d,GOLD,3,true)

func draw_full_art():
	var view=inspected
	var tex=view.full
	var size=tex.get_size()
	size*=maxf(screen.size.x/size.x,screen.size.y/size.y)
	var center=screen.get_center()
	viewer.draw_texture_rect(tex,Rect2(center-size*.5,size),false)
	shade_edge(screen.position.y,170)
	shade_edge(screen.end.y,-185)
	var heading=Vector2(center.x-550,screen.position.y+74)
	var caption=CardView.Catalog.title(view.data).to_upper()
	viewer.draw_string_outline(view.title,heading,caption,HORIZONTAL_ALIGNMENT_CENTER,1100,44,5,Color("99020913"))
	viewer.draw_string(view.title,heading,caption,HORIZONTAL_ALIGNMENT_CENTER,1100,44,MILK)
	var mark=Vector2(center.x,screen.position.y+96)
	for side in [-1,1]:
		viewer.draw_line(mark+Vector2(14*side,0),mark+Vector2(157*side,0),GOLD,1.4,true)
	viewer.draw_colored_polygon([mark+Vector2.UP*6,mark+Vector2.RIGHT*6,mark+Vector2.DOWN*6,mark+Vector2.LEFT*6],GOLD)
	var font=CardView.Fonts.body
	var quote=Lang.quoted(CardView.Catalog.quote(view.data))
	var width=clampf(font.get_string_size(quote,HORIZONTAL_ALIGNMENT_LEFT,-1,23).x+6,390,650)
	var height=font.get_multiline_string_size(quote,HORIZONTAL_ALIGNMENT_CENTER,width,23).y
	var box=Rect2(center.x-width/2-34,screen.end.y-height-69,width+68,height+40)
	var panel=StyleBoxFlat.new()
	panel.bg_color=Color("0b1221e8")
	panel.border_color=GOLD
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(9)
	panel.shadow_size=9
	panel.shadow_color=Color("00000088")
	viewer.draw_style_box(panel,box)
	var origin=box.position+Vector2(34,20+font.get_ascent(23))
	if view.data.has("bold_suffix"):
		var paragraph=TextParagraph.new()
		paragraph.width=width
		paragraph.alignment=HORIZONTAL_ALIGNMENT_CENTER
		var suffix=Lang.t(view.data.bold_suffix)
		paragraph.add_string(quote.left(-suffix.length()-1),font,23)
		paragraph.add_string(suffix,CardView.Fonts.display,23)
		paragraph.add_string(quote.right(1),font,23)
		paragraph.draw(viewer.get_canvas_item(),box.get_center()-Vector2(width,paragraph.get_size().y)*.5,MILK)
	else:
		viewer.draw_multiline_string(font,origin,quote,HORIZONTAL_ALIGNMENT_CENTER,width,23,-1,MILK)

func _process(_delta):
	if inspected_unit!=null or inspected_grants: update_effects()
	update_tips(get_global_mouse_position())

func _draw():
	draw_rect(screen,Color("090e1c"))
	draw_texture_rect(background,Rect2(-128,-377,1536,1536),false)

func _input(e):
	if e is InputEventKey and e.pressed and !e.echo and e.keycode==KEY_F11:
		var window=get_window()
		window.mode=Window.MODE_WINDOWED if window.mode==Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
		get_viewport().set_input_as_handled()
		return
	if language_screen: return
	if menu.modal:
		if e.is_action_pressed("ui_cancel"):
			menu.dismiss()
			get_viewport().set_input_as_handled()
		return
	if pause.opened:
		if e.is_action_pressed("ui_cancel"):
			pause.back()
			get_viewport().set_input_as_handled()
		return
	if field and e is InputEventKey and e.keycode==KEY_TAB and !e.pressed:
		field.handle(e)
		return
	var click=e is InputEventMouseButton and e.pressed
	if viewing>=0:
		get_viewport().set_input_as_handled()
		if e.is_action_pressed("ui_cancel") or (click and e.button_index==MOUSE_BUTTON_RIGHT):
			close_viewer()
		elif full_art:
			if click and e.button_index==MOUSE_BUTTON_LEFT and close_rect.has_point(to_local(e.position)):
				close_viewer()
		else:
			fan.handle(e,close_rect)
		return
	if !field:
		if e.is_action_pressed("ui_cancel"):
			if menu.page!=menu.Page.EDIT and get_viewport().gui_get_focus_owner() is LineEdit: get_viewport().gui_release_focus()
			else: menu.back()
			get_viewport().set_input_as_handled()
		return
	# Esc сначала отменяет начатое действие, а если отменять нечего, открывает меню паузы.
	if e.is_action_pressed("ui_cancel") and !field.can_cancel():
		open_pause()
		get_viewport().set_input_as_handled()
		return
	# Щелчок по плееру достаётся только ему, а пока тянут громкость, поле не следит за мышью.
	if click and over_player(e.position): return
	if player.sliding and e is InputEventMouse: return
	# Под карточкой плеера ничего не подсвечиваем, если игрок не тянет карту и не выбирает цель.
	if e is InputEventMouse and over_player(e.position) and field.drag==null and field.replacement==null and !field.picker.active() and field.spells.selected<0:
		e=e.duplicate()
		e.position=Vector2(-5000,-5000)
	if field.choice.visible:
		field.handle(e)
		return
	if click and e.button_index==MOUSE_BUTTON_LEFT:
		var p=field.to_local(e.position)
		var ended=field.end_screen
		if ended.visible and ended.finished() and ended.MENU.has_point(p):
			return_home()
			get_viewport().set_input_as_handled()
			return
	if field.mulligan.visible:
		field.handle(e)
		return
	field.handle(e)
