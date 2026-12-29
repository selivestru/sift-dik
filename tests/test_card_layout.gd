extends SceneTree

const Fixture=preload("res://tests/fixture.gd")

const Card=preload("res://ui/cards/card.gd")
var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("Разметка карты ",get_stack())

func _initialize():
	call_deferred("run")

func check_hand_layers(field):
	var layers=[field.halos,field.mist,field.shield,field.shield.debris,field.parts,
		field.parts.plate,field.parts.plate.top,field.flights,field.flights.lights,field.badges]
	for layer in layers:
		var z=layer.z_index
		if layer.get_parent()!=field and layer.z_as_relative:
			z+=layer.get_parent().z_index
		check(field.hand.all(func(card): return card.z_index>z))

# До трёх строк шрифт обычный, дальше уменьшается, чтобы описание не легло на рамку.
func check_spell_text():
	var card=Card.new()
	for id in Card.Catalog.collection_ids():
		card.setup(id)
		var lines=card.data.get("description","").split("\n",false).size()
		if !card.spell or lines<=3: check(card.description_size(lines)==card.TEXT_SIZE)
	card.setup(Card.Catalog.PLAN_B)
	for lines in [4,5]:
		var n=card.description_size(lines)
		check(n<card.TEXT_SIZE and n>=11 and card.speed_rect.end.y+card.BLOCK_GAP+card.line_step(n)*lines<=card.SPELL_TEXT_BOTTOM)
	card.free()

func run():
	check_spell_text()
	check(Card.Fonts.display.get_font_name()=="Beaufort for LOL")
	check(Card.Fonts.display.get_font_style_name()=="Bold")
	check(Card.Fonts.body.get_font_name()=="Beaufort for LOL")
	check(Card.Fonts.body.get_font_style_name()=="Regular")
	for ch in "АБВГДЕЁЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯабвгдеёжзийклмнопрстуфхцчшщъыьэюя0123456789":
		check(Card.Fonts.display.has_char(ch.unicode_at(0)))
		check(Card.Fonts.body.has_char(ch.unicode_at(0)))
	var table=load("res://table.tscn").instantiate()
	root.add_child(table)
	Fixture.start(table)
	table.set_process(false)
	var field=table.field
	check_hand_layers(field)
	var original_area=field.area
	field.area=Rect2(-71,0,1422,800)
	await create_timer(.4).timeout
	var bench_lily=field.game.group(0)[0]
	var covered=field.icon_rect(bench_lily,bench_lily.pos,0,1).get_center()+Vector2.UP*6
	var badge_point=field.to_global(covered)
	table.update_tips(badge_point)
	check(table.tooltip.visible and table.tooltip.keys==["Изворотливость"])
	field.pointer=Vector2(field.hand_x(6,false),field.area.end.y-20)
	field.update_focus()
	# Рука уже активна, но карты ещё не успели закрыть значок.
	check(table.hovered_card(badge_point)==null)
	table.update_tips(badge_point)
	check(!table.tooltip.visible)
	await create_timer(.4).timeout
	check(field.hover==6 and field.badges.z_index>field.flights.z_index)
	for card_in_hand in field.hand:
		check(card_in_hand.z_index>field.badges.z_index)
		if card_in_hand!=field.hand[6]: check(card_in_hand.z_index<field.hand[6].z_index)
	check(table.hovered_card(badge_point)!=null)
	table.update_tips(badge_point)
	check(!table.tooltip.visible)
	var raised=field.hand[6]
	var emblem=raised.to_global(raised.badge_center(0))
	table.update_tips(emblem)
	check(!table.tooltip.visible)
	var skill=raised.to_global(raised.skill_rect.get_center())
	if DisplayServer.get_name()!="headless":
		table.update_tips(skill)
		check(!table.tooltip.visible)
	# Выбор уже перешёл к Майе, а Джози ещё видна на прежнем месте.
	field.pointer=Vector2(field.hand_x(7,true),field.area.end.y-20)
	field.update_focus()
	check(field.hover==7)
	table.update_tips(emblem)
	check(!table.tooltip.visible)
	table.update_tips(skill)
	check(!table.tooltip.visible)
	for slot in range(field.hand.size()-1,-1,-1):
		field.pointer=Vector2(field.hand_x(slot,true),field.area.end.y-20)
		field.update_focus()
		await process_frame
		check_hand_layers(field)
		check(field.hover==slot)
		if table.hovered_card(badge_point)==null:
			table.update_tips(badge_point)
			check(!table.tooltip.visible)
	field.cancel()
	await create_timer(.4).timeout
	table.update_tips(badge_point)
	check(table.tooltip.visible and table.tooltip.keys==["Изворотливость"])
	field.area=original_area
	for side in 2:
		var lily=field.game.group(side)[0]
		check(field.skill_icons(lily)==["Изворотливость"] and field.status_layer(lily)==field.mist)
		lily.barrier=true
		for wide in [0.0,1.0]:
			lily.wide=wide
			var eye=field.icon_rect(lily,lily.pos,0,2,"Изворотливость")
			var shield=field.icon_rect(lily,lily.pos,1,2,"Щит")
			check(shield.size.x<eye.size.x and eye.size.x<21)
			check(eye.get_center().y==shield.get_center().y and !eye.intersects(shield))
		lily.wide=0.0
		check(field.status_layer(lily)==field.shield and field.skill_icons(lily)==["Изворотливость","Щит"])
		check(field.game.Abilities.damage(lily,1)==0 and field.status_layer(lily)==field.mist)
		var unit=field.game.spawn(side,Card.Catalog.DIK)
		unit.pos=Vector2(410,132 if side else 668)
		var badge=field.icon_rect(unit,unit.pos,0,1).get_center()
		var edge=field.unit_height(unit)*.5+field.RIM
		check(badge==unit.pos+Vector2(0,-edge if side else edge))
		check(field.badge_rect(unit,unit.pos,1).size.y==26)
		check(field.skill_tip(badge)==["Быстрая атака"])
		var outward=Vector2.UP if side else Vector2.DOWN
		var outside=unit.pos+outward*(field.unit_height(unit)*.5+6)
		check(field.skill_tip(outside)==["Быстрая атака"] and is_same(field.at(outside),unit))
		check(field.skill_tip(badge+Vector2(18,13)).is_empty())
		unit.granted=["Уязвимость"]
		var pair=field.badge_rect(unit,unit.pos,2)
		check(pair.size.x<field.card_width(unit))
		check(field.skill_tip(pair.get_center()-Vector2(2,0))==["Быстрая атака"])
		check(field.skill_tip(pair.get_center()+Vector2(2,0))==["Уязвимость"])
		unit.granted.append("Стойкость")
		check(field.badge_rect(unit,unit.pos,3).size.x<=field.card_width(unit))
		check(field.skill_tip(field.icon_rect(unit,unit.pos,2,3).get_center())==["Стойкость"])
		unit.barrier=true
		var last=field.icon_rect(unit,unit.pos,2,3).get_center()
		check(field.skill_tip(last)==["Стойкость","Щит"])
	field.commit_card(field.hand[4],null)
	field.choice.advance(field.choice.arrival())
	var choices=field.choice.cards
	var card=choices[0]
	var keys=Card.Skills.TIPS.keys().slice(0,7)
	# Headless не рисует CanvasItem, поэтому геометрию проверяем через сигнал draw отдельно при наличии экрана.
	check(Card.Skills.caption(["Стойкость"],6)=="СТОЙКОСТЬ")
	check(Card.Skills.caption(keys.slice(0,2),6)=="")
	check(Card.Skills.visible_count(6,6)==6 and Card.Skills.caption(keys.slice(0,6),6)=="")
	check(Card.Skills.visible_count(7,6)==5 and Card.Skills.caption(keys.slice(0,7),6)=="+2")
	card.data=card.data.duplicate(true)
	card.data.keywords=keys
	check(Card.Skills.slot_keys(keys,3,2)==keys.slice(2))
	check(Card.Skills.slot_keys(keys,6,4)==[keys[4]])
	check(Card.Skills.slot_keys(keys,6,5)==keys.slice(5))
	card.queue_redraw()
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		check(choices[1].skill_rect.size.x>choices[2].skill_rect.size.x)
		check(is_equal_approx(card.skill_rect.position.y-card.name_bottom,5))
		check(is_equal_approx(card.trigger_rect.position.y-card.skill_rect.end.y,5))
		check(card.trigger_rect.end.y<=165)
		check(card.skill_slot(0).position==card.skill_rect.position)
		check(card.skill_slot(5).end.is_equal_approx(card.skill_rect.end))
		check(is_equal_approx(card.skill_rect.size.y,41.04) and card.skill_rect.size.x<=284)
		check(card.skill_slot(0).size==Vector2.ONE*choices[1].skill_rect.size.y)
		check(card.skill_tip(card.skill_slot(0).position+Vector2.ONE)==[keys[0]])
		check(card.skill_tip(card.skill_rect.get_center()).is_empty())
		for i in 5:
			table.update_tips(card.to_global(card.skill_slot(i).get_center()))
			check(table.tooltip.visible and table.tooltip.keys==[keys[i]])
		table.update_tips(card.to_global(card.skill_rect.get_center()-Vector2(0,17)))
		check(!table.tooltip.visible)
		table.update_tips(card.to_global(card.skill_slot(5).get_center()))
	else:
		table.tooltip.display(keys.slice(5),Vector2(1200,620),table.screen)
	var panel=table.tooltip
	check(panel.visible and panel.keys==keys.slice(5))
	check(table.screen.encloses(Rect2(panel.position,panel.extent)))
	panel.display(card.data.keywords,Vector2(1200,620),table.screen)
	check(panel.entries.size()==7 and panel.entries.all(func(entry): return !entry.info.is_empty()))
	for point in [Vector2(5,4),Vector2(634,470),Vector2(320,240)]:
		var bounds=Rect2(0,0,640,480)
		panel.display(card.data.keywords,point,bounds)
		check(bounds.encloses(Rect2(panel.position,panel.extent)))
		check(panel.below==(point.y<240))
	table.update_tips(table.to_global(Vector2(320,60)))
	check(!panel.visible)
	field.game.deal(0)
	check_hand_layers(field)
	if !failed: print("PASS card_layout")
	quit(int(failed))
