extends SceneTree

const Card=preload("res://ui/cards/card.gd")
var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("Разметка карты ",get_stack())

func _initialize():
	call_deferred("run")

func run():
	check(Card.Fonts.display.get_font_name()=="Beaufort for LOL")
	check(Card.Fonts.display.get_font_style_name()=="Bold")
	check(Card.Fonts.body.get_font_name()=="Beaufort for LOL")
	check(Card.Fonts.body.get_font_style_name()=="Regular")
	for ch in "АБВГДЕЁЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯабвгдеёжзийклмнопрстуфхцчшщъыьэюя0123456789":
		check(Card.Fonts.display.has_char(ch.unicode_at(0)))
		check(Card.Fonts.body.has_char(ch.unicode_at(0)))
	var table=load("res://table.tscn").instantiate()
	root.add_child(table)
	table.set_process(false)
	var field=table.field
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
		check(card.skill_slot(0).position-card.skill_rect.position==Vector2.ONE*Card.PAD)
		check(card.skill_rect.end-card.skill_slot(5).end==Vector2.ONE*Card.PAD)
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
	if !failed: print("PASS card_layout")
	quit(int(failed))
