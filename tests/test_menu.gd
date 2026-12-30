extends SceneTree

const Decks=preload("res://cards/decks.gd")
const C=Decks.C
const Fixture=preload("res://tests/fixture.gd")
var table
var menu
var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("Меню ",get_stack())

func _initialize(): call_deferred("run")

func motion(pos):
	var e=InputEventMouseMotion.new()
	e.position=pos
	e.global_position=pos
	root.push_input(e,true)

func click(pos,button=MOUSE_BUTTON_LEFT):
	motion(pos)
	for down in [true,false]:
		var e=InputEventMouseButton.new()
		e.position=pos
		e.global_position=pos
		e.button_index=button
		e.pressed=down
		root.push_input(e,true)

func find_button(caption):
	var panel=table.pause.content if table.pause.opened else (menu.modal if menu.modal else menu.body)
	var buttons=panel.find_children("*","Button",true,false)
	buttons.reverse()
	for b in buttons:
		if b.text==caption: return b
	push_error("Нет кнопки ",caption)
	return null

func press_escape():
	var e=InputEventKey.new()
	e.keycode=KEY_ESCAPE
	e.pressed=true
	root.push_input(e,true)

func press(caption):
	var b=find_button(caption)
	click(b.get_global_rect().get_center())
	await process_frame
	await process_frame

func filters():
	var b=menu.browser
	check(b.cards.size()==C.collection_ids().size() and b.availability.selected==0)
	check(b.faction_buttons.size()==C.Factions.NAMES.size())
	var lily=b.cards[C.LILY]
	var rose=b.faction_buttons.purple_rose.get_global_rect().get_center()
	table.update_tips(rose)
	check(table.tooltip.visible and table.tooltip.keys==["purple_rose"])
	b.kind.show_popup()
	table.update_tips(rose)
	check(!table.tooltip.visible)
	b.kind.get_popup().hide()
	click(rose)
	check(b.cards.keys()==[C.STANLEY_CALL,C.LILY,C.STANLEY])
	click(b.faction_buttons.hots.get_global_rect().get_center())
	check(b.cards.size()==17 and b.cards.has(C.LILY) and b.cards.has(C.JOSY) and b.cards.has(C.ARIET))
	click(b.faction_buttons.diks.get_global_rect().get_center())
	check(b.factions.size()==3 and b.cards.size()==C.collection_ids().size()-3)
	click(b.faction_buttons.hots.get_global_rect().get_center())
	check(!b.cards.has(C.JOSY) and b.cards.has(C.TRIAD))
	b.toggle_cost(1)
	check(b.cards.keys()==[C.JAMIE,C.WATERING])
	click(b.all_factions.get_global_rect().get_center())
	check(!b.factions and b.cards.keys()==[C.ARIET,C.JAMIE,C.SNOW,C.LICE,C.DRAW,C.WATERING] and !lily.is_visible_in_tree())
	b.clear_filters()
	check(b.cards[C.LILY]==lily and lily.is_visible_in_tree())
	check(b.rarity.selected==0 and b.rarity.text=="Любая")
	for opt in [b.rarity,b.skill]:
		for i in range(1,opt.item_count): check(opt.get_item_icon(i)!=null)
	for opt in [b.availability,b.kind,b.rarity,b.skill]:
		check(opt.get_theme_constant("arrow_margin")==opt.get_theme_stylebox("normal").content_margin_left)
	menu.library.inventory={C.LILY:2,C.DEREK:1}
	b.refresh()
	check(b.copies[C.LILY].owned==2 and b.copies[C.LILY].used==0)
	check(b.copies[C.DEREK].owned==1 and b.cards[C.DEREK].material==null)
	b.search.text="СИЛЬНЕЙШЕМУ ВРАГУ"
	b.refresh()
	check(b.cards.keys()==[C.LILY])
	b.search.text="треМо"
	b.refresh()
	check(b.cards.keys()==[C.TREMOLO,C.BEING_A_DIK])
	b.clear_filters()
	b.kind.select(2)
	b.refresh()
	check(b.cards.keys()==[C.SNOW,C.LICE,C.DRAW,C.WATERING,C.HELP_BRO,C.LEMON,C.COIN,C.FOR_TWO,C.PLAN_B,C.WALK,C.BREAKFAST,C.WHO_FIRST,C.DEAL,C.STANLEY_CALL,C.LOW_BLOW,C.JAW_PUNCH,C.BARRAGE,C.TOGETHER,C.SECRETS,C.DEFEND,C.BEING_A_DIK])
	b.toggle_cost(4)
	check(b.cards.keys()==[C.TOGETHER,C.SECRETS])
	b.kind.select(0)
	b.rarity.select(4)
	b.refresh()
	check(b.cards.keys()==[C.QUINN,C.LILY])
	b.clear_filters()
	for term in ["Оглушение","Уязвимость","Отсчёт","Стойкость","Щит","Изворотливость","Призыв","Безмолвие"]:
		b.skill.select(b.SKILLS.keys().find(term)+1)
		b.refresh()
		check(!b.cards.has(C.TREMOLO))
		check(b.cards.has({"Оглушение":13,"Уязвимость":0,"Изворотливость":0,"Стойкость":8,"Щит":10,"Отсчёт":12,"Призыв":14,"Безмолвие":22}[term]))
	b.clear_filters()
	b.availability.select(2)
	b.refresh()
	check(!b.cards)
	menu.library.inventory[C.LILY]=0
	b.refresh()
	check(b.cards.keys()==[C.LILY] and b.cards[0].material==b.grey)
	b.availability.select(1)
	b.refresh()
	check(b.cards.size()==C.collection_ids().size() and menu.library.issue([],0)!="")
	menu.library.inventory.clear()
	b.clear_filters()

func run():
	table=load("res://table.tscn").instantiate()
	root.add_child(table)
	menu=table.menu
	var path="user://test_menu_%s.cfg" % OS.get_process_id()
	menu.library.path=path
	menu.library.items=[]
	menu.library.load_failed=false
	menu.resize_menu(Rect2(table.screen.position,Vector2(1280,800)))
	check(!table.field and menu.page==menu.Page.HOME)
	check(menu.music.stream.loop and menu.music.stream.get_length()>0)
	var audio=DisplayServer.get_name()!="headless"
	check(menu.music.playing==audio)
	var positions=[]
	for text in ["Главная","Играть","Коллекция","Настройки","Выйти"]: positions.append(find_button(text).position.y)
	for i in range(2,positions.size()):
		check(positions[i]-positions[i-1]==positions[1]-positions[0])
	menu.audio_path=path+".audio"
	var fresh=menu.get_script().new()
	fresh.audio_path=menu.audio_path
	root.add_child(fresh)
	check(fresh.music_percent==50 and fresh.effects_percent==50 and is_equal_approx(fresh.music.volume_linear,.5))
	fresh.free()
	await press("Настройки")
	check(!menu.modal and menu.page==menu.Page.SOUND)
	check(find_button("Звук")!=null and find_button("Назад")!=null)
	var slider=menu.body.find_child("Volume",true,false)
	slider.change(0)
	check(is_zero_approx(menu.music.volume_linear))
	slider.change(100)
	check(is_equal_approx(menu.music.volume_linear,1.0))
	slider.change(37)
	var effects=menu.body.find_child("EffectsVolume",true,false)
	effects.change(25)
	check(menu.effects_percent==25 and menu.music_percent==37)
	await press("Назад")
	check(menu.page==menu.Page.HOME)
	await press("Настройки")
	check(menu.body.find_child("Volume",true,false).value==37)
	menu.back()
	check(!menu.modal and menu.page==menu.Page.HOME)
	# Ползунок плеера меняет ту же громкость, что и настройки.
	table.player.slider.change(52)
	check(menu.music_percent==52 and is_equal_approx(table.playlist.volume,.52))
	table.player.slider.change(37)
	table.player.volume_released.emit()
	check(!menu.volume_unsaved)
	var restored=menu.get_script().new()
	restored.audio_path=menu.audio_path
	root.add_child(restored)
	check(restored.effects_percent==25 and restored.music_percent==37 and is_equal_approx(restored.music.volume_linear,.37))
	restored.free()
	DirAccess.remove_absolute(menu.audio_path)
	await press("Играть")
	var play_nav=menu.body.get_children().filter(func(child): return child is Button and child.position.x<menu.SIDEBAR)
	check(play_nav.map(func(b): return b.text)==["Против бота","Назад"])
	# Без колод играть нечем, вместо списка видно приглашение создать колоду.
	check(menu.selected==-1 and find_button("Создать колоду")!=null)
	menu.launch()
	check(!table.field)
	menu.library.items.append({"name":"Колода","cards":[C.MAYA]})
	menu.go(menu.Page.PLAY)
	var first_grid=menu.deck_scroll.get_child(0)
	check(first_grid.columns==4 and first_grid.get_child_count()==1 and menu.selected==0)
	await process_frame
	await process_frame
	check(first_grid.get_child(0).size.x<=menu.deck_scroll.size.x/4)
	for i in 5: menu.library.items.append({"name":"Колода %d" % i,"cards":[C.MAYA]})
	menu.resize_menu(Rect2(table.screen.position,Vector2(1800,800)))
	await process_frame
	await process_frame
	var grid_wide=menu.deck_scroll.get_child(0)
	check(grid_wide.columns==4 and grid_wide.get_child(3).position.y==0 and grid_wide.get_child(4).position.y>0)
	menu.library.items.clear()
	menu.resize_menu(Rect2(table.screen.position,Vector2(1280,800)))
	await press("Назад")
	check(menu.page==menu.Page.HOME)
	await press("Коллекция")
	check(menu.page==menu.Page.DECKS)
	await press("Карты")
	var nav=menu.body.get_children().filter(func(child): return child is Button)
	check(nav.map(func(b): return b.text)==["Колоды","Карты","Назад"])
	var cached=menu.browser
	cached.search.grab_focus()
	await press("Назад")
	check(menu.page==menu.Page.HOME and !cached.search.has_focus())
	await press("Коллекция")
	await press("Карты")
	check(menu.browser==cached and cached.search.get_focus_mode_with_override()==Control.FOCUS_ALL)
	filters()
	await process_frame
	await process_frame
	var hovered=menu.browser.cards[C.JOSY]
	var initial=hovered.scale.x
	hovered.get_parent().mouse_entered.emit()
	check(hovered.scale.x==initial)
	await create_timer(.06).timeout
	check(hovered.scale.x>initial and hovered.scale.x<initial*1.028)
	hovered.get_parent().mouse_exited.emit()
	await create_timer(.2).timeout
	check(is_equal_approx(hovered.scale.x,initial))
	var sc=menu.browser.grid.get_parent()
	var pos=menu.browser.cards[C.JOSY].global_position
	click(pos,MOUSE_BUTTON_WHEEL_DOWN)
	await process_frame
	check(sc.scroll_vertical>0)
	click(pos,MOUSE_BUTTON_RIGHT)
	check(table.viewing==C.JOSY)
	click(pos,MOUSE_BUTTON_RIGHT)
	check(table.viewing==-1)
	await press("Колоды")
	await press("+   Новая колода")
	menu.title_field.text="Первые шаги"
	menu.browser.toggle_cost(2)
	menu.browser.toggle_faction("hots")
	menu.resize_menu(Rect2(table.screen.position,Vector2(1320,800)))
	await process_frame
	await process_frame
	check(menu.title_field.text=="Первые шаги" and menu.browser.costs==[2])
	check(menu.browser.factions==["hots"] and menu.browser.cards.keys()==[C.JOSY,C.MAYA,C.FOR_TWO])
	menu.browser.clear_filters()
	check(!menu.browser.factions and menu.draft.is_empty())
	table.request_close()
	check(menu.modal)
	await press("Отмена")
	var b=menu.browser
	menu.library.inventory[C.SNOW]=1
	b.update_counts()
	check(b.copies[C.SNOW].owned==1 and b.copies[C.SNOW].used==0)
	menu.add_card(C.SNOW)
	check(b.cards[C.SNOW].material==b.grey and b.copies[C.SNOW].used==1)
	check(menu.library.issue(menu.draft,C.SNOW)!="" and !menu.library.valid([C.SNOW,C.SNOW]))
	menu.remove_card(C.SNOW)
	check(b.cards[C.SNOW].material==null and b.copies[C.SNOW].used==0)
	menu.library.inventory.clear()
	var card_pos=b.cards[C.JOSY].global_position
	for i in 4: click(card_pos)
	check(menu.draft==[11,11,11] and menu.toast.visible)
	check(b.cards[11].material==b.grey and b.copies[11].used==3)
	await process_frame
	await process_frame
	var row_pos=menu.rows.get_child(0).get_global_rect().get_center()
	motion(row_pos)
	check(menu.preview.visible and menu.preview.card_id==11 and menu.preview.scale==Vector2.ONE*.8)
	var row=menu.rows.get_child(0)
	click(row_pos)
	check(menu.rows.get_child(0)==row and menu.counts[11].text=="2")
	check(menu.draft==[11,11])
	check(b.cards[11].material==null and b.copies[11].used==2)
	await press("Готово")
	check(menu.modal and !menu.library.items)
	click(card_pos)
	check(menu.draft.size()==2)
	menu.back()
	check(!menu.modal and menu.draft.size()==2)
	await press("Готово")
	await press("Сохранить")
	var copy=Decks.new()
	copy.path=path
	copy.load_local()
	check(!copy.load_failed and copy.items==[{"name":"Первые шаги","cards":[11,11]}])
	var tile=menu.body.find_children("*","GridContainer",true,false)[0].get_child(0)
	click(tile.get_global_rect().get_center())
	check(menu.page==menu.Page.EDIT and menu.title_field.text=="Первые шаги")
	menu.title_field.text="Второй состав"
	await press("←   Колоды")
	check(menu.modal and find_button("Сбросить") and menu.library.items[0].name=="Первые шаги")
	await press("Сохранить")
	copy.load_local()
	check(copy.items.size()==1 and copy.items[0].name=="Второй состав")
	await press("Назад")
	await press("Играть")
	await press("Против бота")
	var grid=menu.body.find_children("*","GridContainer",true,false)[0]
	click(grid.get_child(0).get_global_rect().get_center())
	check(menu.selected==0 and find_button("Играть").disabled)
	menu.launch()
	check(!table.field)
	# Готовая колода лежит в общем списке, раздел «Играть» выбирает её сам.
	var ready=Decks.starter()
	menu.library.items.append({"name":ready.name,"cards":ready.cards})
	menu.go(menu.Page.PLAY)
	check(menu.selected==1 and menu.deck_scroll.get_child(0).get_child_count()==2)
	await process_frame
	await process_frame
	await press("Играть")
	check(table.field and table.field.game.turn==1 and table.playlist.active==audio and table.player.visible)
	check(table.field.mulligan.visible)
	Fixture.keep_hand(table.field)
	var g=table.field.game
	var order=[g.hand+g.decks[0],g.enemy_hand+g.decks[1]]
	press_escape()
	check(paused and table.pause.opened and !menu.modal)
	var elapsed=table.field.intro.elapsed
	await process_frame
	check(table.field.intro.elapsed==elapsed)
	await press("Продолжить")
	check(!paused and !table.pause.opened)
	table.field.reset()
	for side in 2:
		var cards=(g.enemy_hand if side else g.hand)+g.decks[side]
		check(cards!=order[side])
		cards.sort()
		order[side].sort()
		check(cards==order[side] and cards.size()==40)
	table.return_home()
	check(!paused and !table.field and menu.page==menu.Page.HOME)
	check(menu.music.playing==audio and !table.playlist.active and !table.player.visible)
	menu.library.items.pop_back()
	menu.edit(0)
	await press("Удалить")
	await press("Отмена")
	check(menu.library.items.size()==1)
	await press("Удалить")
	await press("Удалить")
	copy.load_local()
	check(!copy.items and !copy.load_failed)
	menu.edit(-1)
	menu.add_card(C.JOSY)
	await press("←   Колоды")
	await press("Сбросить")
	check(menu.page==menu.Page.DECKS and !menu.library.items and !menu.draft)
	check(menu.library.store_deck(-1,"Оставить",[C.MAYA]))
	check(menu.library.store_deck(-1,"Удалить",[C.JOSY]))
	menu.edit(1)
	await press("Готово")
	menu.back()
	check(menu.page==menu.Page.EDIT and menu.library.items.size()==2)
	menu.title_field.text="Удалить после Esc"
	menu.title_field.grab_focus()
	var escape=InputEventKey.new()
	escape.keycode=KEY_ESCAPE
	escape.pressed=true
	root.push_input(escape,true)
	check(menu.modal and find_button("Сохранить"))
	await press("Сбросить")
	copy.load_local()
	check(menu.page==menu.Page.DECKS and copy.items.size()==1 and copy.items[0].name=="Оставить")
	DirAccess.remove_absolute(path)
	if !failed: print("PASS menu")
	quit(int(failed))
