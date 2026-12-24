extends SceneTree

const Player=preload("res://ui/board/music_player.gd")

class Stub extends RefCounted:
	signal changed
	var repeat=false
	var paused=false
	var title="Автор - Название"
	var calls=[]

	func next():
		calls.append("next")
		changed.emit()

	func prev():
		calls.append("prev")
		changed.emit()

	func toggle_pause():
		calls.append("pause")
		paused=!paused
		changed.emit()

	func toggle_repeat():
		calls.append("repeat")
		repeat=!repeat
		changed.emit()

	func is_paused() -> bool:
		return paused

	func caption() -> String:
		return title

	func rename(value):
		title=value
		changed.emit()

var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("music_player ",get_stack())

func wait(seconds):
	await create_timer(seconds).timeout

func button(player,key):
	return player.find_child(key,true,false)

func press(player,key):
	button(player,key).pressed.emit()

func drag(player,index,down,x):
	var event=InputEventMouseButton.new()
	event.button_index=index
	event.pressed=down
	event.position.x=x
	player.slider._gui_input(event)

func run():
	var stub=Stub.new()
	var player=Player.new()
	player.playlist=stub
	root.add_child(player)
	await process_frame
	var screen=Rect2(0,0,1280,800)
	player.place(screen)

	# Сначала свёрнут: видна только кнопка в правом верхнем углу.
	check(!player.expanded and player.openness==0.0)
	var toggle=button(player,"Toggle")
	check(Rect2(player.position+toggle.position,toggle.size)==Rect2(1223,14,39,39))
	check(player.has_card_point(Vector2(1240,30)) and !player.has_card_point(Vector2(1100,80)))
	# Эквалайзер на кнопке движется, пока играет музыка.
	check(!player.panel.visible and player.is_processing())
	for key in ["Toggle","Volume","Prev","Play","Next","Repeat"]:
		var b=button(player,key)
		check(b and b.focus_mode==Control.FOCUS_NONE and b.tooltip_text=="")
		check(b.mouse_default_cursor_shape==Control.CURSOR_POINTING_HAND)
	for key in ["Prev","Play","Next","Repeat"]:
		check(button(player,key).disabled and !button(player,key).is_visible_in_tree())

	press(player,"Toggle")
	check(player.expanded)
	await wait(.45)
	check(player.openness==1.0 and player.panel.visible)
	check(player.has_card_point(Vector2(970,100)) and !player.has_card_point(Vector2(955,100)))
	# Карточка отдельно и ниже кнопки.
	check(player.card_rect().position.y>toggle.position.y+toggle.size.y)
	check(!player.has_card_point(Vector2(1100,30)) and !player.has_card_point(Vector2(1100,190)))
	for key in ["Prev","Play","Next","Repeat"]:
		check(!button(player,key).disabled and button(player,key).is_visible_in_tree())

	press(player,"Prev")
	press(player,"Play")
	press(player,"Next")
	press(player,"Repeat")
	check(stub.calls==["prev","pause","next","repeat"])
	await wait(.4)
	check(player.values.playing==0.0 and player.values.repeat==1.0 and !player.is_processing())
	press(player,"Play")
	press(player,"Repeat")
	await wait(.4)
	check(player.values.playing==1.0 and player.values.repeat==0.0)

	# Громкость: карточка вырастает вниз, ползунок ограничен краями.
	var heard=[]
	var released=[0]
	player.volume_changed.connect(func(percent): heard.append(percent))
	player.volume_released.connect(func(): released[0]+=1)
	var slider=button(player,"Slider")
	check(!slider.visible)
	press(player,"Volume")
	await wait(.4)
	check(slider.is_visible_in_tree() and player.volume_open==1.0 and player.has_card_point(Vector2(1100,190)))
	drag(player,MOUSE_BUTTON_LEFT,true,slider.margin()+slider.track_width()*.3)
	check(player.sliding and player.volume==30)
	var motion=InputEventMouseMotion.new()
	motion.position.x=-50
	player.slider._gui_input(motion)
	check(player.volume==0 and released[0]==0)
	drag(player,MOUSE_BUTTON_LEFT,false,0)
	check(!player.sliding and released[0]==1)
	drag(player,MOUSE_BUTTON_WHEEL_UP,true,0)
	check(player.volume==5 and heard==[30,0,5] and released[0]==2)
	press(player,"Volume")
	await wait(.4)
	check(!slider.visible and player.volume_open==0.0)

	# Длинное название прокручивается, короткое и пустое стоят на месте.
	stub.rename("Очень длинное имя исполнителя - И такое же бесконечно длинное название песни")
	check(player.scrolling())
	await wait(2.4)
	check(player.offset>0 and player.values.swap==1.0)
	stub.rename("Коротко")
	check(!player.scrolling() and player.offset==0.0)
	stub.rename("")
	await wait(.4)
	check(!player.is_processing() and player.overflow()==0)

	press(player,"Toggle")
	await wait(.45)
	check(!player.expanded and player.openness==0.0 and !player.panel.visible)
	check(!player.has_card_point(Vector2(1100,80)))

	# Нажатие на полпути разворачивает движение без скачка.
	press(player,"Toggle")
	await wait(.14)
	var middle=player.openness
	check(middle>0 and middle<1)
	check(player.has_card_point(player.position+player.card_rect().position+Vector2(1,1)))
	press(player,"Toggle")
	check(player.openness==middle and !player.expanded)
	await process_frame
	check(absf(player.openness-middle)<.1 and player.openness<=middle)
	await wait(.45)
	check(player.openness==0.0)

	# Широкий экран Full HD.
	player.place(Rect2(-71,0,1422,800))
	check(Rect2(player.position+toggle.position,toggle.size)==Rect2(1294,14,39,39))
	check(player.has_card_point(Vector2(1310,30)) and !player.has_card_point(Vector2(1240,30)))

	press(player,"Toggle")
	press(player,"Volume")
	await wait(.1)
	player.close_now()
	check(!player.expanded and player.openness==0.0 and !player.panel.visible and !player.is_processing())
	check(!player.volume_shown and player.volume_open==0.0)
	await wait(.4)
	check(player.openness==0.0)

	# Плеер работает и на паузе дерева.
	paused=true
	press(player,"Toggle")
	await create_timer(.45,true).timeout
	check(player.openness==1.0)
	paused=false

	player.free()
	stub=null
	await process_frame
	if failed:
		quit(1)
		return
	print("PASS music_player")
	quit()

func _initialize():
	run()
