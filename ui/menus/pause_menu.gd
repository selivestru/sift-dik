extends "res://ui/menus/menu_controls.gd"

# Меню паузы по Esc. Матч стоит, пока оно открыто. Страницы меняются внутри одной панели.
signal resumed
signal surrendered

enum Page { MAIN, SETTINGS, SURRENDER, QUIT }
const WIDTH=440
var menu
var opened=false
var page=Page.MAIN
var screen=Rect2(0,0,1280,800)
var shade=ColorRect.new()
var frame=Panel.new()
var content
var motion
var height=0.0:
	set(value):
		height=value
		arrange()
# 0 — закрыто, 1 — открыто.
var openness=0.0:
	set(value):
		openness=value
		modulate.a=value
		arrange()

func _ready():
	process_mode=PROCESS_MODE_ALWAYS
	mouse_filter=MOUSE_FILTER_IGNORE
	shade.color=Color("040914d0")
	add_child(shade)
	var style=box(PANEL,GOLD,16)
	style.shadow_color=Color(0,0,0,.55)
	style.shadow_size=26
	frame.add_theme_stylebox_override("panel",style)
	add_child(frame)
	hide()

func resize(bounds):
	screen=bounds
	arrange()

func arrange():
	position=screen.position
	size=screen.size
	shade.size=size
	frame.size=Vector2(WIDTH,height)
	frame.pivot_offset=frame.size*.5
	frame.position=(size-frame.size)*.5+Vector2(0,(1-openness)*18)
	frame.scale=Vector2.ONE*lerpf(.95,1.0,openness)

func open():
	if opened: return
	opened=true
	get_viewport().gui_release_focus()
	mouse_behavior_recursive=MOUSE_BEHAVIOR_INHERITED
	show()
	show_page(Page.MAIN,false)
	animate(1.0,.2)

func close():
	if !opened: return
	opened=false
	# Кнопки гаснущей панели уже не нажимаются.
	mouse_behavior_recursive=MOUSE_BEHAVIOR_DISABLED
	animate(0.0,.14)

func animate(target,duration):
	if motion: motion.kill()
	motion=create_tween()
	motion.tween_property(self,"openness",target,duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if target==0: motion.tween_callback(hide)

func resume():
	close()
	resumed.emit()

func surrender():
	close()
	surrendered.emit()

# Esc: со вложенной страницы — назад, с главной — в игру.
func back():
	if page==Page.MAIN: resume()
	else: show_page(Page.MAIN)

func show_page(next,smooth=true):
	page=next
	if content:
		content.hide()
		content.queue_free()
	content=Control.new()
	content.mouse_filter=MOUSE_FILTER_IGNORE
	place(frame,content,Rect2(0,0,WIDTH,0))
	var goal=0
	match page:
		Page.MAIN:
			heading(Lang.t("Пауза"))
			goal=options([[Lang.t("Продолжить"),resume,true],[Lang.t("Настройки"),show_page.bind(Page.SETTINGS)],
				[Lang.t("Сдаться"),show_page.bind(Page.SURRENDER)],[Lang.t("Выйти из игры"),show_page.bind(Page.QUIT)]])
		Page.SETTINGS:
			heading(Lang.t("Настройки"))
			menu.volume_controls(content,Rect2(34,98,WIDTH-68,menu.VOLUME_HEIGHT))
			button(content,Rect2(34,338,WIDTH-68,52),Lang.t("Назад"),back,false,20)
			goal=424
		Page.SURRENDER:
			goal=question(Lang.t("Сдаться?"),Lang.t("Партия сразу закончится поражением."),Lang.t("Сдаться"),surrender)
		Page.QUIT:
			goal=question(Lang.t("Выйти из игры?"),Lang.t("Текущая партия не сохранится."),Lang.t("Выйти"),get_tree().quit)
	if !smooth:
		height=goal
		return
	content.modulate.a=0
	# Анимация принадлежит странице и исчезает вместе с ней.
	var turn=content.create_tween().set_parallel()
	turn.tween_property(self,"height",float(goal),.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	turn.tween_property(content,"modulate:a",1.0,.16).set_delay(.05)

func heading(caption):
	label(content,Rect2(20,22,WIDTH-40,44),caption,30,GOLD,true,HORIZONTAL_ALIGNMENT_CENTER)
	panel(content,Rect2(34,78,WIDTH-68,1),Color("917749"),Color("917749"),0)
	var jewel=panel(content,Rect2(WIDTH*.5-4,74,9,9),GOLD,INK,0)
	jewel.pivot_offset=Vector2(4.5,4.5)
	jewel.rotation=PI/4

func options(list):
	var y=104
	for item in list:
		button(content,Rect2(34,y,WIDTH-68,52),item[0],item[1],item.size()>2,20)
		y+=64
	return y+22

func question(caption,message,accept,action):
	heading(caption)
	label(content,Rect2(30,94,WIDTH-60,56),message,19,IVORY,false,HORIZONTAL_ALIGNMENT_CENTER)
	var half=(WIDTH-68-16)*.5
	button(content,Rect2(34,166,half,52),Lang.t("Отмена"),back,false,20)
	var b=button(content,Rect2(34+half+16,166,half,52),accept,action,false,20)
	b.add_theme_color_override("font_color",RED)
	b.add_theme_stylebox_override("normal",box(Color("3a1620"),Color("b9505a")))
	b.add_theme_stylebox_override("hover",box(Color("5a1f2c"),RED))
	b.add_theme_stylebox_override("pressed",box(Color("2a0f17"),RED))
	return 252
