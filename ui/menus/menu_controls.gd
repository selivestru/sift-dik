extends Control

const Card=preload("res://ui/cards/card.gd")
const C=Card.Catalog
const Lang=C.Lang
const Decks=preload("res://cards/decks.gd")
const Fonts=Card.Fonts
const GOLD=Color("ebc68a")
const IVORY=Color("fff4dc")
const DIM=Color("a5b7ca")
const MINT=Color("77e6de")
const RED=Color("ff8587")
const EDGE=Color("36485c")
const INK=Color("0b1321")
const PANEL=Color("142235")

static func box(fill,border=Color.TRANSPARENT,radius=6):
	var style=StyleBoxFlat.new()
	style.bg_color=fill
	style.border_color=border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	return style

static func place(parent,node,rect):
	parent.add_child(node)
	node.position=rect.position
	node.size=rect.size
	return node

static func panel(parent,rect,fill=PANEL,border=EDGE,radius=6):
	var node=Panel.new()
	node.add_theme_stylebox_override("panel",box(fill,border,radius))
	node.mouse_filter=MOUSE_FILTER_IGNORE
	return place(parent,node,rect)

static func label(parent,rect,caption,n=18,color=IVORY,bold=false,align=HORIZONTAL_ALIGNMENT_LEFT):
	var l=Label.new()
	l.add_theme_font_override("font",Fonts.display if bold else Fonts.body)
	l.add_theme_font_size_override("font_size",n)
	l.add_theme_color_override("font_color",color)
	l.horizontal_alignment=align
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.clip_text=true
	l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	l.text=caption
	l.mouse_filter=MOUSE_FILTER_IGNORE
	return place(parent,l,rect)

static func skin_button(b,active=false,n=18):
	b.focus_mode=FOCUS_NONE
	b.add_theme_font_override("font",Fonts.display)
	b.add_theme_font_size_override("font_size",n)
	b.add_theme_color_override("font_color",GOLD if active else IVORY)
	b.add_theme_color_override("font_hover_color",Color.WHITE)
	b.add_theme_color_override("font_pressed_color",MINT)
	b.add_theme_stylebox_override("normal",box(Color("443128") if active else PANEL,GOLD if active else EDGE))
	b.add_theme_stylebox_override("hover",box(Color("284253"),MINT))
	b.add_theme_stylebox_override("pressed",box(Color("17323e"),MINT))
	b.add_theme_stylebox_override("disabled",box(INK,EDGE))

static func button(parent,rect,caption,callback,active=false,n=18):
	var b=Button.new()
	b.text=caption
	skin_button(b,active,n)
	if callback.is_valid(): b.pressed.connect(callback)
	return place(parent,b,rect)

static func entry(parent,rect,placeholder,value=""):
	var e=LineEdit.new()
	e.placeholder_text=placeholder
	e.text=value
	e.clear_button_enabled=true
	e.add_theme_font_override("font",Fonts.body)
	e.add_theme_font_size_override("font_size",18)
	e.add_theme_color_override("font_color",IVORY)
	e.add_theme_color_override("font_placeholder_color",DIM)
	var style=box(INK,EDGE)
	style.content_margin_left=12
	style.content_margin_right=10
	e.add_theme_stylebox_override("normal",style)
	e.add_theme_stylebox_override("focus",box(Color.TRANSPARENT,MINT))
	e.text_submitted.connect(func(_text): e.release_focus())
	return place(parent,e,rect)

static func picture(parent,rect,texture,mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED):
	var t=TextureRect.new()
	t.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode=mode
	t.texture=texture
	t.mouse_filter=MOUSE_FILTER_IGNORE
	return place(parent,t,rect)

static func portrait(parent,rect,id):
	var texture=load("res://art/"+C.lookup(id).art+"_short.webp")
	var crop=AtlasTexture.new()
	crop.atlas=texture
	var extent=texture.get_size()
	var ratio=rect.size.x/rect.size.y
	var h=minf(extent.y,extent.x/ratio)
	var w=h*ratio
	var top=(extent.y-h)*.5
	crop.region=Rect2((extent.x-w)*.5,top,w,h)
	return picture(parent,rect,crop,TextureRect.STRETCH_SCALE)

static func fade(parent,rect,colors,stops,horizontal=false):
	var t=GradientTexture2D.new()
	t.gradient=Gradient.new()
	t.gradient.offsets=PackedFloat32Array(stops)
	t.gradient.colors=PackedColorArray(colors)
	t.fill_to=Vector2.RIGHT if horizontal else Vector2.DOWN
	return picture(parent,rect,t,TextureRect.STRETCH_SCALE)

static func scroll(parent,rect,columns=1,gap=10):
	var sc=ScrollContainer.new()
	sc.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_RESERVE
	var bar=sc.get_v_scroll_bar()
	var track=box(INK,EDGE)
	track.content_margin_left=5
	track.content_margin_right=5
	bar.add_theme_stylebox_override("scroll",track)
	bar.custom_minimum_size.x=10
	for key in ["grabber","grabber_highlight","grabber_pressed"]:
		var style=box(GOLD if key!="grabber" else Color("a08057"))
		style.content_margin_left=5
		style.content_margin_right=5
		bar.add_theme_stylebox_override(key,style)
	place(parent,sc,rect)
	var grid=GridContainer.new()
	grid.columns=columns
	grid.add_theme_constant_override("h_separation",gap)
	grid.add_theme_constant_override("v_separation",gap)
	sc.add_child(grid)
	return grid

static func clear_children(parent,keep=null):
	for node in parent.get_children():
		if node==keep: continue
		parent.remove_child(node)
		node.queue_free()
