extends "res://ui/menus/menu_controls.gd"

signal inspect(id)
signal added(id)

const SKILLS=Card.Skills.TIPS
var library
var draft
var search
var availability
var kind
var rarity
var skill
var costs=[]
var cost_buttons=[]
var factions=[]
var faction_buttons={}
var all_factions
var grid
var cards={}
var copies={}
var cells={}
var no_matches
var total
var grey=ShaderMaterial.new()
static var icons={}

static func warm_icons(tree):
	for key in C.Factions.NAMES:
		C.Factions.icon(key)
		await tree.process_frame
	for key in SKILLS:
		if !icons.has(key): icons[key]=skill_icon(key)
		await tree.process_frame

# Сохраняем команды рисования, но полностью выключаем ввод вне страницы.
func park(bounds):
	position=bounds+Vector2(32,32)
	mouse_behavior_recursive=Control.MOUSE_BEHAVIOR_DISABLED
	focus_behavior_recursive=Control.FOCUS_BEHAVIOR_DISABLED
	for opt in [availability,kind,rarity,skill]:
		opt.get_popup().hide()

func filter_state():
	return {"query":search.text,"availability":availability.selected,"kind":kind.selected,
		"rarity":rarity.selected,"skill":skill.selected,"costs":costs.duplicate(),
		"factions":factions.duplicate(),"offset":grid.get_parent().scroll_vertical}

func build(store,editing,state={}):
	library=store
	draft=editing
	grey.shader=preload("res://shaders/unavailable.gdshader")
	var w=size.x-16
	search=entry(self,Rect2(0,0,w-694,41),Lang.t("Название или описание"))
	search.text_changed.connect(func(_text): refresh())
	availability=options(w-684,151,["Доступные","Все карты","Недоступные"])
	kind=options(w-523,143,["Любой тип","Бойцы","Заклинания"])
	rarity=options(w-370,150,["Любая"]+Card.GEMS.keys(),"rarity")
	skill=options(w-210,210,["Все навыки"]+SKILLS.keys(),"skill")
	label(self,Rect2(0,49,86,38),Lang.t("Энергия"),17,DIM)
	for i in range(1,9):
		var b=button(self,Rect2(83+44*(i-1),51,38,34),"8+" if i==8 else str(i),toggle_cost.bind(i))
		cost_buttons.append(b)
	total=label(self,Rect2(448,49,w-590,38),"",16,DIM)
	button(self,Rect2(w-130,51,130,34),Lang.t("Сбросить"),clear_filters,false,16)
	label(self,Rect2(0,95,82,40),Lang.t("Фракции"),17,DIM)
	all_factions=button(self,Rect2(83,96,56,38),Lang.t("Все"),clear_factions,true,16)
	var x=148
	for id in C.Factions.NAMES:
		var b=button(self,Rect2(x,95,42,40),"",toggle_faction.bind(id))
		picture(b,Rect2(5,4,32,32),C.Factions.icon(id))
		b.accessibility_name=C.Factions.title(id)
		faction_buttons[id]=b
		x+=49
	grid=scroll(self,Rect2(0,149,size.x,size.y-149),4,10)
	if state:
		search.text=state.query
		availability.select(state.availability)
		kind.select(state.kind)
		rarity.select(state.rarity)
		skill.select(state.skill)
		for opt in [availability,kind,rarity,skill]: fit_option_text(opt)
		factions=state.factions
		costs=state.costs
		for n in costs: skin_button(cost_buttons[n-1],true)
	update_factions()
	build_grid()
	refresh()
	if state: grid.get_parent().set_deferred("scroll_vertical",state.offset)

func options(x,w,entries,icon_kind=""):
	var opt=OptionButton.new()
	skin_button(opt,false,16)
	for key in ["normal","hover","pressed"]:
		opt.get_theme_stylebox(key).content_margin_left=9
		opt.get_theme_stylebox(key).content_margin_right=9
	opt.add_theme_constant_override("arrow_margin",9)
	var popup=opt.get_popup()
	popup.add_theme_font_override("font",Fonts.body)
	popup.add_theme_font_size_override("font_size",17)
	popup.add_theme_stylebox_override("panel",box(INK,EDGE))
	opt.fit_to_longest_item=false
	opt.clip_text=true
	for item in entries:
		if icon_kind=="rarity" and Card.GEMS.has(item):
			if !icons.has(item): icons[item]=gem_icon(Card.GEMS[item])
			opt.add_icon_item(icons[item],Lang.t(item))
		elif icon_kind=="skill" and item in SKILLS:
			if !icons.has(item): icons[item]=skill_icon(item)
			opt.add_icon_item(icons[item],Lang.t(item))
		else: opt.add_item(Lang.t(item))
		opt.set_item_metadata(-1,item)
	opt.item_selected.connect(func(_index):
		fit_option_text(opt)
		refresh())
	return place(self,opt,Rect2(x,0,w,41))

func fit_option_text(opt):
	var available=opt.size.x-40
	if opt.get_item_icon(opt.selected): available-=24
	var font_size=16
	while font_size>10 and Fonts.display.get_string_size(opt.text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>available:
		font_size-=1
	opt.add_theme_font_size_override("font_size",font_size)

static func svg_icon(content):
	var source='<svg xmlns="http://www.w3.org/2000/svg" width="20" height="20" viewBox="0 0 20 20">'+content+'</svg>'
	var image=Image.new()
	image.load_svg_from_string(source)
	return ImageTexture.create_from_image(image)

static func gem_icon(color):
	var bright=color.lightened(.27)
	return svg_icon('<path d="M10 1L19 10 10 19 1 10Z" fill="#101929"/><path d="M10 3L17 10 10 17 3 10Z" fill="#%s"/><path d="M10 5L14 9 10 13 6 9Z" fill="#%s"/>' % [color.to_html(false),bright.to_html(false)])

static func skill_icon(key):
	if Card.Skills.ICONS.has(key):
		var image=Card.Skills.ICONS[key].get_image()
		image.resize(20,20,Image.INTERPOLATE_LANCZOS)
		return ImageTexture.create_from_image(image)
	var symbols={
		"Отсчёт":"<circle cx='10' cy='10' r='7' stroke='#8fd63f' stroke-width='2.4' stroke-dasharray='8 3'/>",
		"Начало раунда":"<path d='M3 10a7 7 0 1 1 2 5M3 10V5m0 5h5'/>",
		"Самому слабому":"<path d='M4 5l6 10 6-10M7 15h6'/>",
		"Поддержка":"<circle cx='6' cy='7' r='3'/><circle cx='14' cy='7' r='3'/><path d='M2 16c0-3 2-5 4-5s4 2 4 5m0 0c0-3 2-5 4-5s4 2 4 5'/>",
		"Розыгрыш":"<rect x='5' y='3' width='10' height='14' rx='1'/><path d='M8 7h4m-4 3h4m-4 3h3'/>",
		"Атака":"<path d='M4 16L15 5m-4 0h4v4M4 12l4 4'/>",
		"Призыв":"<path d='M10 3v9m-4-4l4 4 4-4M4 17h12'/>"
	}
	return svg_icon("<g fill='none' stroke='#ebc68a' stroke-width='1.6' stroke-linecap='round' stroke-linejoin='round'>"+symbols.get(key,"")+"</g>")

func popup_open():
	for opt in [availability,kind,rarity,skill]:
		if opt.get_popup().visible: return true
	return false

func toggle_cost(n):
	if n in costs: costs.erase(n)
	else: costs.append(n)
	skin_button(cost_buttons[n-1],n in costs)
	refresh()

func toggle_faction(id):
	if id in factions: factions.erase(id)
	else: factions.append(id)
	update_factions()
	refresh()

func clear_factions():
	factions.clear()
	update_factions()
	refresh()

func update_factions():
	skin_button(all_factions,factions.is_empty(),16)
	for id in faction_buttons:
		var b=faction_buttons[id]
		skin_button(b,id in factions)
		b.get_child(0).modulate.a=1.0 if !factions or id in factions else .55

func faction_at(point):
	for id in faction_buttons:
		if faction_buttons[id].get_global_rect().has_point(point): return id
	return ""

func clear_filters():
	search.text=""
	costs.clear()
	for b in cost_buttons: skin_button(b)
	for opt in [availability,kind,rarity,skill]:
		opt.select(0)
		fit_option_text(opt)
	clear_factions()

static func normal(text):
	return text.to_lower().replace("ё","е").replace("\n"," ").strip_edges()

static func has_skill(data,key):
	if key in data.get("keywords",[]): return true
	for found in Card.glossary_pattern.search_all(data.get("description","").to_lower()):
		if found.get_string()==key.to_lower() or Card.Skills.FORMS.get(found.get_string())==key: return true
	return false

func matches(id):
	var data=C.lookup(id)
	var locked=library.owned_count(id)==0
	if (availability.selected==0 and locked) or (availability.selected==2 and !locked): return false
	if factions and !C.Factions.matches(data.factions,factions): return false
	if kind.selected and (kind.selected==2)!=data.has("speed"): return false
	if rarity.selected and rarity.get_selected_metadata()!=data.rarity: return false
	if costs and mini(8,data.energy) not in costs: return false
	if skill.selected and !has_skill(data,skill.get_selected_metadata()): return false
	var query=normal(search.text)
	return query.is_empty() or query in normal(C.title(data)) or query in normal(C.description(data))

static func before(a,b):
	var x=C.lookup(a)
	var y=C.lookup(b)
	return C.title(x).naturalnocasecmp_to(C.title(y))<0 if x.energy==y.energy else x.energy<y.energy

func refresh():
	cards.clear()
	copies.clear()
	grid.get_parent().scroll_vertical=0
	for id in cells:
		var cell=cells[id]
		cell.visible=matches(id)
		if cell.visible:
			cards[id]=cell.card
			copies[id]=cell.dots
	total.text=Lang.t("Найдено карт   %d") % cards.size()
	no_matches.visible=cards.is_empty()
	if !cards:
		var msg=Lang.t("Карты не найдены. Измените условия поиска.")
		if availability.selected==2 and !C.collection_ids().any(func(id): return library.owned_count(id)==0):
			msg=Lang.t("Закрытых карт пока нет")
		no_matches.text=msg
	update_counts()

# GridContainer пропускает скрытые ячейки. Поиск меняет только видимость.
func build_grid():
	no_matches=label(grid,Rect2(),"",21,DIM,false,HORIZONTAL_ALIGNMENT_CENTER)
	no_matches.custom_minimum_size=Vector2(size.x-28,180)
	var ids=C.collection_ids()
	ids.sort_custom(before)
	var width=floorf((size.x-54)/4)
	var zoom=minf((width-12)/350.0,.76)
	var height=ceilf(514*zoom)+37
	for id in ids:
		var cell=CardCell.new()
		cell.custom_minimum_size=Vector2(width,height)
		cell.mouse_default_cursor_shape=CURSOR_POINTING_HAND
		cell.gui_input.connect(card_input.bind(id))
		grid.add_child(cell)
		cells[id]=cell
		var card=cell.card
		card.setup(id)
		card.position=Vector2(width*.5,height*.5-14)
		card.scale=Vector2.ONE*zoom
		cell.add_child(card)
		cell.mouse_entered.connect(cell.zoom_to.bind(card,zoom*1.028))
		cell.mouse_exited.connect(cell.zoom_to.bind(card,zoom))
		var dots=cell.dots
		dots.position=Vector2(width*.5,height-15)
		cell.add_child(dots)


func update_counts():
	for id in copies:
		var owned=library.owned_count(id)
		var used=0 if draft==null else draft.count(id)
		copies[id].set_counts(owned,used)
		cards[id].material=grey if used>=owned else null

func card_input(event,id):
	if !(event is InputEventMouseButton and event.pressed): return
	if event.button_index==MOUSE_BUTTON_RIGHT: inspect.emit(id)
	elif event.button_index==MOUSE_BUTTON_LEFT:
		if draft==null: inspect.emit(id)
		else: added.emit(id)

func card_at(point):
	if !grid.get_parent().get_global_rect().has_point(point): return null
	for card in cards.values():
		if Rect2(-173,-250,346,504).has_point(card.to_local(point)): return card
	return null


# Ободок показывает наличие копии, светлая середина — её место в составе.
class CopyDots extends Node2D:
	var owned=0
	var used=0

	func set_counts(available,in_deck):
		if owned==available and used==in_deck: return
		owned=available
		used=in_deck
		queue_redraw()

	func _draw():
		for i in Decks.COPIES:
			var p=Vector2((i-1)*22,0)
			draw_circle(p+Vector2.DOWN,7.6,Color("080b12"),true,-1,true)
			draw_circle(p,6.8,Color("493a2d"),true,-1,true)
			draw_circle(p,5.7,Color("17151a"),true,-1,true)
			if i>=owned: continue
			draw_circle(p,5.9,Color("c99960"),false,1.75,true)
			draw_arc(p,5.9,PI*1.05,PI*1.65,12,Color("ffdf99"),1.5,true)
			draw_arc(p,5.9,.15,1.4,12,Color("805332"),1.5,true)
			if i<used:
				draw_circle(p,4.2,Color("f89638"),true,-1,true)
				draw_circle(p+Vector2(-.65,-.75),2.7,Color("ffda83"),true,-1,true)


class CardCell extends Control:
	var card=Card.new()
	var dots=CopyDots.new()
	var motion: Tween

	func zoom_to(card,zoom):
		if motion: motion.kill()
		motion=create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		motion.tween_property(card,"scale",Vector2.ONE*zoom,.16)
