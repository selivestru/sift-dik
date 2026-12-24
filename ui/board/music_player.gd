extends Control

# Плеер матча: кнопка с эквалайзером в правом верхнем углу и отдельная карточка под ней.
# Всё рисуется кодом.
signal volume_changed(percent)
signal volume_released

const Fonts=preload("res://ui/fonts.gd")
const GOLD=Color("dbba7b")
const SKY=Color("65ddf1")
const MILK=Color("f8eed9")
const INK=Color("0b1322")
const MUTED=Color("a3b5c7")

const TOGGLE=Rect2(261,0,39,39)
# Карточка висит под кнопкой. С ползунком громкости она становится выше на VOLUME_ROW.
const CARD=Rect2(0,49,300,122)
const VOLUME_ROW=40
const PADDING=24
const CAPTION=Rect2(PADDING,18,300-PADDING*2,28)
const BUTTONS={"Volume":Rect2(13,62,40,40),"Prev":Rect2(71,62,40,40),"Play":Rect2(127,59,46,46),
	"Next":Rect2(189,62,40,40),"Repeat":Rect2(247,62,40,40)}
const SLIDER=Rect2(PADDING,112,300-PADDING*2,32)
const TRACK_LEFT=4
const TRACK_WIDTH=194
const TEXT_SIZE=17
const EMPTY="Нет треков"
const OPEN_TIME=.3
const SCROLL_SPEED=28.0
const START_PAUSE=1.6
const END_PAUSE=1.4
const EDGE_FADE=12.0

var playlist
var expanded=false
var openness=0.0:
	set(value):
		openness=value
		layout()

var volume_shown=false
var volume_open=0.0:
	set(value):
		volume_open=value
		layout()
# Громкость музыки в процентах, общая с настройками.
var volume=100:
	set(value):
		volume=value
		slider.queue_redraw()
		if buttons: buttons.Volume.queue_redraw()
var sliding=false
var beat=0.0

var shade=Control.new()
var panel=Control.new()
var slider=Control.new()
var content=Control.new()
var title=Control.new()
var buttons={}
var opening
var volume_motion
var tweens={}
# Плавные значения от 0 до 1: наведение, нажатие, пауза, повтор и смена названия.
var values={"playing":1.0,"repeat":0.0,"swap":1.0,"volume":0.0,"slider":0.0}
var caption=""
var old_caption=""
var offset=0.0
var old_offset=0.0
var clock=0.0
var background=StyleBoxFlat.new()

func _ready():
	process_mode=PROCESS_MODE_ALWAYS
	mouse_filter=MOUSE_FILTER_IGNORE
	size=Vector2(CARD.size.x,CARD.end.y+VOLUME_ROW)
	shade.mouse_filter=MOUSE_FILTER_IGNORE
	shade.draw.connect(draw_shade)
	add_child(shade)
	panel.clip_contents=true
	add_child(panel)
	content.mouse_filter=MOUSE_FILTER_IGNORE
	content.size=Vector2(CARD.size.x,CARD.size.y+VOLUME_ROW)
	panel.add_child(content)
	title.mouse_filter=MOUSE_FILTER_IGNORE
	title.clip_contents=true
	title.position=CAPTION.position
	title.size=CAPTION.size
	title.draw.connect(draw_title)
	content.add_child(title)
	for key in BUTTONS:
		make_button(content,key,BUTTONS[key])
	slider.name="Slider"
	slider.position=SLIDER.position
	slider.size=SLIDER.size
	slider.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	slider.draw.connect(draw_slider)
	slider.gui_input.connect(slide)
	slider.mouse_entered.connect(func(): animate("slider",1.0,.14))
	slider.mouse_exited.connect(func(): animate("slider",0.0,.2))
	content.add_child(slider)
	make_button(self,"Toggle",TOGGLE)
	buttons.Toggle.pressed.connect(toggle)
	buttons.Volume.pressed.connect(toggle_volume)
	buttons.Prev.pressed.connect(func(): playlist.prev())
	buttons.Play.pressed.connect(func(): playlist.toggle_pause())
	buttons.Next.pressed.connect(func(): playlist.next())
	buttons.Repeat.pressed.connect(func(): playlist.toggle_repeat())
	playlist.changed.connect(refresh)
	caption=playlist.caption()
	values.playing=sounding()
	values.repeat=1.0 if playlist.repeat else 0.0
	visibility_changed.connect(update_process)
	layout()

func sounding():
	return 0.0 if playlist.is_paused() or playlist.caption()=="" else 1.0

func make_button(parent,key,rect):
	var b=Button.new()
	b.name=key
	b.focus_mode=FOCUS_NONE
	b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	for style in ["normal","hover","pressed","disabled","focus","hover_pressed"]:
		b.add_theme_stylebox_override(style,StyleBoxEmpty.new())
	parent.add_child(b)
	b.position=rect.position
	b.size=rect.size
	buttons[key]=b
	values[key+"_hover"]=0.0
	values[key+"_press"]=0.0
	b.draw.connect(draw_button.bind(key))
	b.mouse_entered.connect(func(): animate(key+"_hover",1.0,.14))
	b.mouse_exited.connect(func(): animate(key+"_hover",0.0,.2))
	b.button_down.connect(func(): animate(key+"_press",1.0,.07))
	b.button_up.connect(func(): animate(key+"_press",0.0,.16))

func place(screen:Rect2):
	position=Vector2(screen.end.x-18-CARD.size.x,screen.position.y+14)

func toggle():
	expanded=!expanded
	if expanded:
		clock=0.0
		offset=0.0
		if openness==0.0: hide_volume()
	if opening: opening.kill()
	var target=1.0 if expanded else 0.0
	# Разворот на полпути продолжается с текущего положения и занимает меньше времени.
	var duration=OPEN_TIME*maxf(.55,absf(target-openness))
	opening=create_tween()
	opening.tween_property(self,"openness",target,duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	layout()

func toggle_volume():
	volume_shown=!volume_shown
	if volume_motion: volume_motion.kill()
	volume_motion=create_tween()
	volume_motion.tween_property(self,"volume_open",float(volume_shown),.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	animate("volume",float(volume_shown),.2)
	layout()

func hide_volume():
	if volume_motion: volume_motion.kill()
	if tweens.has("volume"): tweens.volume.kill()
	volume_shown=false
	sliding=false
	values.volume=0.0
	volume_open=0.0

# Ползунок: щелчок, перетаскивание и колесо мыши.
func slide(e):
	if e is InputEventMouseButton:
		if e.button_index==MOUSE_BUTTON_LEFT:
			sliding=e.pressed
			if e.pressed: set_volume_at(e.position.x)
			else: volume_released.emit()
		elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			change_volume(volume+(5 if e.button_index==MOUSE_BUTTON_WHEEL_UP else -5))
			volume_released.emit()
	elif e is InputEventMouseMotion and sliding: set_volume_at(e.position.x)

func set_volume_at(x):
	change_volume(roundi((x-TRACK_LEFT)/TRACK_WIDTH*100))

func change_volume(percent):
	percent=clampi(percent,0,100)
	if percent==volume: return
	volume=percent
	volume_changed.emit(volume)

func close_now():
	if opening: opening.kill()
	hide_volume()
	for key in tweens: tweens[key].kill()
	tweens.clear()
	expanded=false
	values.slider=0.0
	for key in buttons:
		values[key+"_hover"]=0.0
		values[key+"_press"]=0.0
	values.swap=1.0
	if playlist:
		caption=playlist.caption()
		values.playing=sounding()
		values.repeat=1.0 if playlist.repeat else 0.0
	offset=0.0
	clock=0.0
	openness=0.0

# Карточка вырастает из-под кнопки к своему полному размеру.
func card_rect():
	var full=CARD.grow_side(SIDE_BOTTOM,VOLUME_ROW*volume_open)
	var seed=Rect2(TOGGLE.position.x,CARD.position.y-10,TOGGLE.size.x,16)
	return Rect2(seed.position.lerp(full.position,openness),seed.size.lerp(full.size,openness))

func has_card_point(point):
	return TOGGLE.has_point(point-position) or (openness>0.0 and card_rect().has_point(point-position))

func layout():
	if !panel.is_inside_tree(): return
	var rect=card_rect()
	panel.position=rect.position
	panel.size=rect.size
	panel.visible=openness>0.0
	panel.mouse_filter=MOUSE_FILTER_STOP if panel.visible else MOUSE_FILTER_IGNORE
	shade.position=rect.position
	shade.size=rect.size
	shade.visible=panel.visible
	shade.modulate.a=smoothstep(0.0,.4,openness)
	content.position=CARD.position-rect.position
	var shown=smoothstep(.45,1.0,openness)
	content.modulate.a=shown
	for key in BUTTONS:
		var b=buttons[key]
		b.position=BUTTONS[key].position-Vector2(0,(1.0-shown)*8.0)
		b.disabled=!expanded
		b.mouse_filter=MOUSE_FILTER_STOP if expanded else MOUSE_FILTER_IGNORE
	slider.modulate.a=smoothstep(.3,1.0,volume_open)
	slider.visible=volume_open>0.0
	slider.mouse_filter=MOUSE_FILTER_STOP if expanded and volume_shown else MOUSE_FILTER_IGNORE
	shade.queue_redraw()
	buttons.Toggle.queue_redraw()
	update_marquee()

func animate(key,target,duration):
	if tweens.has(key): tweens[key].kill()
	var tween=create_tween()
	tweens[key]=tween
	tween.tween_method(set_value.bind(key),values[key],target,duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func set_value(value,key):
	values[key]=value
	if key=="swap": title.queue_redraw()
	elif key=="slider": slider.queue_redraw()
	elif key=="volume": buttons.Volume.queue_redraw()
	elif key=="playing":
		buttons.Play.queue_redraw()
		buttons.Toggle.queue_redraw()
		update_process()
	elif key=="repeat": buttons.Repeat.queue_redraw()
	else: buttons[key.get_slice("_",0)].queue_redraw()

func refresh():
	var next=playlist.caption()
	if next!=caption:
		old_caption=caption
		old_offset=offset
		caption=next
		offset=0.0
		clock=0.0
		values.swap=0.0
		animate("swap",1.0,.32)
		title.queue_redraw()
		update_marquee()
	var playing=sounding()
	if playing!=values.playing: animate("playing",playing,.2)
	var repeating=1.0 if playlist.repeat else 0.0
	if repeating!=values.repeat: animate("repeat",repeating,.24)

func overflow():
	return maxf(0.0,Fonts.display.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,TEXT_SIZE).x-CAPTION.size.x)

func scrolling():
	return openness>0.0 and overflow()>0.0

func update_marquee():
	update_process()
	title.queue_redraw()

# Кадры считаются, только пока играет эквалайзер или прокручивается длинное название.
func update_process():
	set_process(is_visible_in_tree() and (values.playing>0.0 or scrolling()))

func _process(delta):
	if values.playing>0.0:
		beat+=delta
		buttons.Toggle.queue_redraw()
	if !scrolling(): return
	var distance=overflow()
	var travel=distance/SCROLL_SPEED+.4
	clock=fmod(clock+delta,START_PAUSE+END_PAUSE+travel*2)
	var next=0.0
	if clock<START_PAUSE: next=0.0
	elif clock<START_PAUSE+travel: next=distance*smoothstep(0.0,1.0,(clock-START_PAUSE)/travel)
	elif clock<START_PAUSE+travel+END_PAUSE: next=distance
	else: next=distance*(1.0-smoothstep(0.0,1.0,(clock-START_PAUSE-travel-END_PAUSE)/travel))
	if !is_equal_approx(next,offset):
		offset=next
		title.queue_redraw()

func draw_shade():
	background.bg_color=Color("0d1728")
	background.border_color=Color(GOLD,.75)
	background.set_border_width_all(1)
	background.set_corner_radius_all(14)
	background.shadow_color=Color(0,0,0,.5)
	background.shadow_size=16
	background.shadow_offset=Vector2(0,6)
	shade.draw_style_box(background,Rect2(Vector2.ZERO,shade.size))

func draw_line_of_text(text,shift,y,alpha):
	var empty=text==""
	var font=Fonts.body if empty else Fonts.display
	var baseline=CAPTION.size.y*.5+(font.get_ascent(TEXT_SIZE)-font.get_descent(TEXT_SIZE))*.5
	var color=Color(MUTED if empty else MILK,alpha)
	# Короткое название стоит по центру над кнопкой паузы.
	var width=font.get_string_size(EMPTY if empty else text,HORIZONTAL_ALIGNMENT_LEFT,-1,TEXT_SIZE).x
	var left=maxf(0.0,(CAPTION.size.x-width)*.5)
	title.draw_string(font,Vector2(left-shift,baseline+y),EMPTY if empty else text,HORIZONTAL_ALIGNMENT_LEFT,-1,TEXT_SIZE,color)

func draw_title():
	var swap=values.swap
	if swap<1.0: draw_line_of_text(old_caption,old_offset,-9.0*swap,1.0-swap)
	draw_line_of_text(caption,offset,9.0*(1.0-swap),swap)
	var distance=overflow()
	if distance<=0.0: return
	# Мягкие края там, где название продолжается за границей.
	if offset>0.5: draw_fade(0.0,EDGE_FADE,minf(1.0,offset/EDGE_FADE))
	if offset<distance-.5: draw_fade(CAPTION.size.x,-EDGE_FADE,minf(1.0,(distance-offset)/EDGE_FADE))

func draw_fade(x,width,strength):
	var solid=Color(Color("0d1728"),strength)
	var clear=Color(Color("0d1728"),0)
	var h=CAPTION.size.y
	title.draw_polygon([Vector2(x,0),Vector2(x+width,0),Vector2(x+width,h),Vector2(x,h)],[solid,clear,clear,solid])

func draw_button(key):
	var b=buttons[key]
	var hover=values[key+"_hover"]
	var press=values[key+"_press"]
	var center=b.size*.5
	b.draw_set_transform(center,0.0,Vector2.ONE*(1.0-.1*press))
	var rect=Rect2(-center,b.size)
	var color=MILK.lerp(Color.WHITE,hover)
	if key=="Toggle":
		rounded_box(b,rect,INK.lerp(Color("21405a"),hover),GOLD.lerp(SKY,maxf(hover*.6,openness)),8)
		equalizer(b,GOLD.lerp(SKY,openness).lerp(Color.WHITE,hover*.35))
	else:
		if key=="Play":
			b.draw_circle(Vector2.ZERO,22,Color("153248").lerp(Color("24536c"),hover),true,-1,true)
			b.draw_circle(Vector2.ZERO,22,GOLD.lerp(SKY,hover),false,1.2,true)
			var p=values.playing
			if p<1.0: play_icon(b,Color(color,1.0-p),lerpf(1.0,.6,p))
			if p>0.0: pause_icon(b,Color(color,p),lerpf(.6,1.0,p))
		else:
			rounded_box(b,rect.grow(-2),Color(SKY,.14*hover),Color(SKY,.28*hover),8)
			if key=="Repeat": repeat_icon(b,hover)
			elif key=="Volume": volume_icon(b,color.lerp(SKY,values.volume))
			else: skip_icon(b,color,-1.0 if key=="Prev" else 1.0)
	b.draw_set_transform(Vector2.ZERO)

func rounded_box(b,rect,fill,edge,radius):
	var style=StyleBoxFlat.new()
	style.bg_color=fill
	style.border_color=edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	b.draw_style_box(style,rect)

# Многоугольник со скруглёнными углами и сглаженным краем.
func shape(b,points,color,radius=1.6):
	var path=PackedVector2Array()
	for i in points.size():
		var corner=points[i]
		# Скругление не длиннее 45% стороны, иначе контур пересечёт сам себя.
		var back=points[i-1]-corner
		var ahead=points[(i+1)%points.size()]-corner
		var from=corner+back.limit_length(minf(radius,back.length()*.45))
		var to=corner+ahead.limit_length(minf(radius,ahead.length()*.45))
		for step in 5:
			var t=step/4.0
			path.append(from.lerp(corner,t).lerp(corner.lerp(to,t),t))
	b.draw_colored_polygon(path,color)
	path.append(path[0])
	b.draw_polyline(path,color,.6,true)

func play_icon(b,color,zoom):
	shape(b,[Vector2(-4.5,-8)*zoom,Vector2(9,0)*zoom,Vector2(-4.5,8)*zoom],color,2.4)

func pause_icon(b,color,zoom):
	for x in [-6.0,2.0]:
		shape(b,[Vector2(x,-7.5)*zoom,Vector2(x+4,-7.5)*zoom,Vector2(x+4,7.5)*zoom,Vector2(x,7.5)*zoom],color)

func skip_icon(b,color,side):
	var flip=func(x,y): return Vector2(x*side,y)
	shape(b,[flip.call(-8,-7),flip.call(3.5,0),flip.call(-8,7)],color,2.0)
	shape(b,[flip.call(4.5,-7),flip.call(8,-7),flip.call(8,7),flip.call(4.5,7)],color,1.2)

func repeat_icon(b,hover):
	var on=values.repeat
	var color=MUTED.lerp(SKY,on).lerp(Color.WHITE,hover*.3)
	if on>0.0:
		for i in 4:
			b.draw_circle(Vector2.ZERO,17.0-i*2.5,Color(SKY,.04*on),true,-1,true)
	# Две половины петли, каждая заканчивается стрелкой; вторая повёрнута на 180 градусов.
	for side in [1.0,-1.0]:
		var path=PackedVector2Array([Vector2(-10,1.5)*side])
		for step in 7:
			var angle=PI+step*PI/12
			path.append((Vector2(-6,-2.5)+Vector2(cos(angle),sin(angle))*4)*side)
		path.append(Vector2(5.5,-6.5)*side)
		b.draw_polyline(path,color,1.8,true)
		shape(b,[Vector2(5,-10.5)*side,Vector2(10.5,-6.5)*side,Vector2(5,-2.5)*side],color,1.0)
	if on>0.0:
		var font=Fonts.display
		var width=font.get_string_size("1",HORIZONTAL_ALIGNMENT_LEFT,-1,11).x
		b.draw_string(font,Vector2(-width*.5,(font.get_ascent(11)-font.get_descent(11))*.5),"1",HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color(color,on))

# Четыре столбика на общем основании. На паузе они плавно опускаются в точки.
func equalizer(b,color):
	for i in 4:
		var wave=.5+.27*sin(beat*(5.3+i*1.37)+i*1.9)+.23*sin(beat*(8.9-i*1.13)+i*.8)
		var height=lerpf(4.0,5.0+15.0*wave,values.playing)
		# На паузе точки встают по центру кнопки, при игре основание ниже.
		var bottom=lerpf(2.0,10.0,values.playing)
		pill(b,Rect2(-11.5+i*6.33,bottom-height,4,height),color)

func pill(b,rect,color):
	var style=StyleBoxFlat.new()
	style.bg_color=color
	style.set_corner_radius_all(2)
	b.draw_style_box(style,rect)

func volume_icon(b,color):
	shape(b,[Vector2(-10,-3.5),Vector2(-6,-3.5),Vector2(-.5,-8),Vector2(-.5,8),Vector2(-6,3.5),Vector2(-10,3.5)],color,1.2)
	if volume==0:
		for side in [-1,1]: b.draw_line(Vector2(3.5,-3.5*side),Vector2(10.5,3.5*side),color,1.8,true)
		return
	for i in 2:
		# Вторая волна проступает к половине громкости.
		var strength=1.0 if i==0 else clampf((volume-25)/25.0,.25,1.0)
		b.draw_arc(Vector2(-1,0),5.5+i*4.5,-PI*.27,PI*.27,14,Color(color,color.a*strength),1.8,true)

func draw_slider():
	var y=SLIDER.size.y*.5
	var from=Vector2(TRACK_LEFT,y)
	var knob=from+Vector2(TRACK_WIDTH*volume/100.0,0)
	var active=values.slider
	pill(slider,Rect2(from.x-2,y-2,TRACK_WIDTH+4,4),Color("2b3c54"))
	pill(slider,Rect2(from.x-2,y-2,knob.x-from.x+4,4),SKY)
	slider.draw_circle(knob,11,Color(SKY,.2*active),true,-1,true)
	slider.draw_circle(knob,6.5+active,MILK,true,-1,true)
	var font=Fonts.display
	var baseline=y+(font.get_ascent(14)-font.get_descent(14))*.5
	slider.draw_string(font,Vector2(SLIDER.size.x-48,baseline),str(volume)+"%",HORIZONTAL_ALIGNMENT_RIGHT,46,14,MILK)
