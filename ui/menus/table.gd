extends Node2D

const GOLD = Color("e5bc76")
const INK = Color("101528")
const MILK = Color("fff2d6")
const PINK = Color("ff697c")
const BLUE = Color("52e9dc")
const Field=preload("res://ui/board/field.gd")
var field=Field.new()
const MENU=Rect2(18,14,162,39)
const CardView = preload("res://ui/cards/card.gd")
const SWITCH = Rect2(948,36,258,54)
var close_rect:Rect2
var screen:Rect2
var gallery=false
var fan=preload("res://ui/menus/card_fan.gd").new()
var full_art=false
var viewing:
	get: return inspected.card_id if inspected else -1
var cards=[]
var gallery_ids=CardView.Catalog.gallery_ids()
var page=0
var inspected:
	get: return fan.selected
var viewer=Node2D.new()
var faction_tip=Label.new()
var speed_tip=preload("res://ui/cards/speed_tip.gd").new()

var background=GradientTexture2D.new()

func _ready():
	background.width=512
	background.height=512
	background.fill=GradientTexture2D.FILL_RADIAL
	background.fill_from=Vector2(.5,.5)
	background.fill_to=Vector2(1,.5)
	background.gradient=Gradient.new()
	background.gradient.offsets=PackedFloat32Array([0,.5,1])
	background.gradient.colors=PackedColorArray([Color("192f42"),Color("142537"),Color("090e1c")])
	add_child(field)
	field.inspect.connect(open_viewer)
	for i in 2:
		var view=CardView.new()
		add_child(view)
		cards.append(view)
	show_page(0)
	add_child(fan)
	fan.z_index=180
	fan.hide()
	fan.dismissed.connect(close_viewer)
	fan.illustration_requested.connect(show_art)
	add_child(viewer)
	viewer.z_index=200
	get_viewport().size_changed.connect(resize_table)
	resize_table()
	viewer.draw.connect(draw_viewer)
	setup_faction_tip()
	speed_tip.z_index=250
	speed_tip.hide()
	add_child(speed_tip)
	layout_cards()

func setup_faction_tip():
	var panel=StyleBoxFlat.new()
	panel.bg_color=INK
	panel.border_color=GOLD
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(7)
	panel.set_content_margin_all(9)
	faction_tip.add_theme_stylebox_override("normal",panel)
	faction_tip.add_theme_font_size_override("font_size",17)
	faction_tip.add_theme_color_override("font_color",MILK)
	faction_tip.mouse_filter=Control.MOUSE_FILTER_IGNORE
	faction_tip.z_index=250
	faction_tip.hide()
	add_child(faction_tip)

func hovered_card(point):
	if viewing>=0:
		if full_art or fan.dragging: return null
		return inspected
	if !gallery and (field.drag!=null or field.game.ending or field.intro): return null
	var top=null
	for card in (cards if gallery else field.hand):
		if !card.visible or (top!=null and card.z_index<top.z_index): continue
		if Rect2(-173,-250,346,504).has_point(card.to_local(point)): top=card
	return top

func update_tips(point):
	var card=hovered_card(point)
	var id=""
	if card:
		var local=card.to_local(point)
		if card.spell and card.speed_rect.has_point(local):
			var anchor=card.to_global(Vector2(0,card.speed_rect.position.y))
			speed_tip.display(card,to_local(anchor),screen)
			faction_tip.hide()
			return
		id=card.faction_at(local)
	elif viewing<0 and !gallery and field.drag==null and !field.game.ending and !field.intro:
		id=field.deck_faction_at(field.to_local(point))
	speed_tip.hide()
	faction_tip.visible=id!=""
	if !faction_tip.visible: return
	var caption=CardView.Catalog.Factions.NAMES[id]
	if faction_tip.text!=caption:
		faction_tip.text=caption
		faction_tip.reset_size()
	var pos=to_local(point)+Vector2(20,-faction_tip.size.y-12)
	if pos.x+faction_tip.size.x>screen.end.x-6:
		pos.x=to_local(point).x-faction_tip.size.x-20
	faction_tip.position=pos.clamp(screen.position+Vector2.ONE*6,screen.end-faction_tip.size-Vector2.ONE*6)

func page_count():
	return ceili(gallery_ids.size()/2.0)

func show_page(index):
	page=clampi(index,0,page_count()-1)
	for i in cards.size():
		var slot=page*2+i
		if slot<gallery_ids.size():
			cards[i].setup(gallery_ids[slot])
			cards[i].queue_redraw()
	layout_cards()
	queue_redraw()

func open_viewer(card_id):
	full_art=false
	fan.open(CardView.Catalog.related_ids(card_id))
	speed_tip.hide()
	faction_tip.hide()
	field.paused=true
	viewer.queue_redraw()

func show_art():
	full_art=true
	speed_tip.hide()
	fan.hide()
	faction_tip.hide()
	viewer.queue_redraw()

func close_viewer():
	speed_tip.hide()
	faction_tip.hide()
	if full_art:
		full_art=false
		fan.show()
	else:
		fan.clear()
		field.paused=gallery
	viewer.queue_redraw()

func layout_cards():
	field.visible=!gallery
	field.paused=gallery or viewing>=0
	for i in 2:
		var view=cards[i]
		view.visible=gallery and page*2+i<gallery_ids.size()
		if !view.visible: continue
		view.position=Vector2(640 if page*2+1>=gallery_ids.size() else 398+i*484,387)
		var mouse=view.get_local_mouse_position().abs()
		view.scale=Vector2.ONE*(1.04 if mouse.x<169 and mouse.y<240 and viewing<0 else 1.0)

func resize_table():
	var size=get_viewport_rect().size
	position=(size-Vector2(1280,800))*.5
	screen=Rect2(-position,size)
	field.area=screen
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
	var caption=view.data.name.to_upper()
	viewer.draw_string_outline(view.title,heading,caption,HORIZONTAL_ALIGNMENT_CENTER,1100,44,5,Color("99020913"))
	viewer.draw_string(view.title,heading,caption,HORIZONTAL_ALIGNMENT_CENTER,1100,44,MILK)
	var mark=Vector2(center.x,screen.position.y+96)
	for side in [-1,1]:
		viewer.draw_line(mark+Vector2(14*side,0),mark+Vector2(157*side,0),GOLD,1.4,true)
	viewer.draw_colored_polygon([mark+Vector2.UP*6,mark+Vector2.RIGHT*6,mark+Vector2.DOWN*6,mark+Vector2.LEFT*6],GOLD)
	var font=ThemeDB.fallback_font
	var quote="«"+view.data.quote+"»"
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
	viewer.draw_multiline_string(font,box.position+Vector2(34,20+font.get_ascent(23)),quote,HORIZONTAL_ALIGNMENT_CENTER,width,23,-1,MILK)

func _process(_delta):
	if gallery: layout_cards()
	update_tips(get_global_mouse_position())

func label(s,x,y,size,color=MILK):
	draw_string(ThemeDB.fallback_font,Vector2(x-300,y),s,HORIZONTAL_ALIGNMENT_CENTER,600,size,color)

func shape(points,color):
	draw_colored_polygon(PackedVector2Array(points),color)

func plaque(x,y,w,h,c,edge,cut=12):
	var p = PackedVector2Array([Vector2(x+cut,y),Vector2(x+w-cut,y),Vector2(x+w,y+cut),Vector2(x+w,y+h-cut),Vector2(x+w-cut,y+h),Vector2(x+cut,y+h),Vector2(x,y+h-cut),Vector2(x,y+cut)])
	draw_colored_polygon(p,c)
	p.append(p[0])
	draw_polyline(p,edge,2,true)

func _draw():
	draw_rect(screen,Color("090e1c"))
	draw_texture_rect(background,Rect2(-128,-377,1536,1536),false)
	if !gallery: return
	plaque(screen.position.x+22,screen.position.y+20,screen.size.x-44,screen.size.y-40,Color.TRANSPARENT,Color(GOLD,.4),28)
	label("S I F T  /  D I K",158,70,23,GOLD)
	plaque(948,36,258,54,INK,GOLD)
	label("К полю   →",1077,70,20,GOLD)
	label("К А Р Т Ы",640,74,28)
	for card in cards:
		if !card.visible: continue
		var x=card.position.x
		label("ЗАКЛИНАНИЕ" if card.spell else "БОЕЦ",x,687,16,GOLD)
		label(card.data.rarity,x,715,19,CardView.GEMS[card.data.rarity])
	if page_count()>1:
		label("←  %d / %d  →     •     Колесо мыши или стрелки     •     ПКМ для просмотра"%[page+1,page_count()],640,758,16)
	else:
		label("ПКМ по карте     •     Просмотр карты и связанных карт",640,758,18)

func _input(e):
	if e is InputEventKey and e.pressed and !e.echo and e.keycode==KEY_F11:
		var window=get_window()
		window.mode=Window.MODE_WINDOWED if window.mode==Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
		return
	var click=e is InputEventMouseButton and e.pressed
	if click and !gallery and viewing<0 and e.button_index==MOUSE_BUTTON_LEFT and field.AUTO_BUTTON.has_point(field.to_local(e.position)):
		field.toggle_auto_pass()
		return
	if e is InputEventKey and e.keycode==KEY_TAB and !e.pressed:
		field.handle(e)
		return
	if viewing>=0:
		if e.is_action_pressed("ui_cancel") or (click and e.button_index==MOUSE_BUTTON_RIGHT):
			close_viewer()
		elif full_art:
			if click and e.button_index==MOUSE_BUTTON_LEFT and close_rect.has_point(to_local(e.position)):
				close_viewer()
		else:
			fan.handle(e,close_rect)
		return
	if field.busy and !gallery:
		if field.waiting_for_opponent():
			field.handle(e)
		elif field.intro and click and e.button_index==MOUSE_BUTTON_LEFT:
			field.intro.speed=4.0
		return
	if click and e.button_index==MOUSE_BUTTON_LEFT and (SWITCH if gallery else MENU).has_point(to_local(e.position)):
		field.cancel()
		gallery=!gallery
		queue_redraw()
		layout_cards()
		return
	if gallery:
		if click and e.button_index==MOUSE_BUTTON_RIGHT:
			for card in cards:
				if card.visible and Rect2(-173,-250,346,504).has_point(card.to_local(e.position)):
					open_viewer(card.card_id)
					break
		elif click and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			show_page(page+(-1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1))
		elif e is InputEventKey and e.pressed and e.keycode in [KEY_LEFT,KEY_RIGHT]:
			show_page(page+(-1 if e.keycode==KEY_LEFT else 1))
		return
	field.handle(e)
