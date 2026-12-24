extends Control

# Ползунок громкости: настройки, меню паузы и плеер используют один и тот же.
# Щелчок, перетаскивание и колесо мыши. Рисуется кодом, масштаб задаёт thickness.
signal changed(percent)
signal released

const Fonts=preload("res://ui/fonts.gd")
const IVORY=Color("fff4dc")
const TRACK=Color("080f1b")
const RIM=Color("3b4f66")
var thickness=12.0
var low=Color("9a6a34")
var high=Color("f3cf92")
# Место справа под проценты. Ноль — без подписи.
var caption_width=0.0
var value=100:
	set(next):
		value=next
		set_process(true)
var dragging=false
var hovering=false
# Показанные значения догоняют настоящие, поэтому ручка едет и растёт плавно.
var shown=-1.0
var active=0.0

func _ready():
	mouse_default_cursor_shape=CURSOR_POINTING_HAND
	mouse_entered.connect(set_hovering.bind(true))
	mouse_exited.connect(set_hovering.bind(false))
	visibility_changed.connect(func(): if !is_visible_in_tree(): stop())

func _exit_tree():
	dragging=false

func set_hovering(on):
	hovering=on
	set_process(true)

func stop():
	if !dragging: return
	dragging=false
	set_process(true)
	released.emit()

func knob():
	return thickness*1.15

func margin():
	return thickness*1.6

func track_width():
	return size.x-margin()*2-caption_width

func change(percent):
	percent=clampi(percent,0,100)
	if percent==value: return
	value=percent
	changed.emit(value)

func _gui_input(e):
	if e is InputEventMouseButton:
		if e.button_index==MOUSE_BUTTON_LEFT:
			if e.pressed:
				dragging=true
				set_process(true)
				follow(e.position.x)
			else: stop()
		elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			change(value+(5 if e.button_index==MOUSE_BUTTON_WHEEL_UP else -5))
			released.emit()
	elif e is InputEventMouseMotion and dragging: follow(e.position.x)

func follow(x):
	change(roundi((x-margin())/track_width()*100))

func _process(delta):
	if shown<0: shown=value
	var goal=1.0 if dragging else (.55 if hovering else 0.0)
	var k=1-exp(-delta*(38 if dragging else 18))
	shown=lerpf(shown,value,k)
	active=lerpf(active,goal,1-exp(-delta*18))
	if absf(shown-value)<.05 and absf(active-goal)<.01:
		shown=value
		active=goal
		set_process(false)
	queue_redraw()

func bar(rect,fill,edge=Color.TRANSPARENT):
	var style=StyleBoxFlat.new()
	style.bg_color=fill
	style.border_color=edge
	style.set_border_width_all(1 if edge.a>0 else 0)
	style.set_corner_radius_all(ceili(rect.size.y*.5))
	draw_style_box(style,rect)

func _draw():
	var level=value if shown<0 else shown
	var y=size.y*.5
	var left=margin()
	var half=thickness*.5
	bar(Rect2(left-half,y-half,track_width()+thickness,thickness),TRACK,RIM)
	var x=left+track_width()*level/100.0
	var inner=half-1.0
	if level>0:
		# Скруглённое начало и плавный переход цвета до самой ручки.
		bar(Rect2(left-inner,y-inner,x-left+inner*2,inner*2),low)
		var end=low.lerp(high,.35+.65*level/100.0)
		draw_polygon([Vector2(left,y-inner),Vector2(x,y-inner),Vector2(x,y+inner),Vector2(left,y+inner)],[low,end,end,low])
	var spot=Vector2(x,y)
	var radius=knob()*(1.0+.1*active)
	draw_circle(spot,radius+thickness*.5*active,Color(high,.2*active),true,-1,true)
	draw_circle(spot+Vector2(0,thickness*.12),radius+1,Color(0,0,0,.35),true,-1,true)
	# Ручка непрозрачная: полоса под ней не видна.
	draw_circle(spot,radius,high,true,-1,true)
	draw_circle(spot,radius*.8,IVORY,true,-1,true)
	draw_circle(spot,radius*.3,low.lerp(high,.4),true,-1,true)
	if caption_width>0:
		var font=Fonts.display
		var n=14
		draw_string(font,Vector2(size.x-caption_width,y+(font.get_ascent(n)-font.get_descent(n))*.5),str(value)+"%",HORIZONTAL_ALIGNMENT_RIGHT,caption_width-2,n,IVORY)
