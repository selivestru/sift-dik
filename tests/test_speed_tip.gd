extends SceneTree

const Fixture=preload("res://tests/fixture.gd")

var failed=false
var table

func check(ok):
	if !ok:
		failed=true
		push_error("Check failed ",get_stack())

func _initialize():
	call_deferred("run")

func check_tip(card,speed):
	check(is_equal_approx(card.speed_rect.size.y,card.SKILL_HEIGHT))
	var tip=table.tooltip
	var point=card.to_global(card.speed_rect.get_center())
	table.update_tips(point)
	check(tip.visible and tip.keys==[speed])
	check(tip.position.y>=table.screen.position.y)
	check(tip.position.y+tip.extent.y+10<table.to_local(point).y)
	var prev=tip.position
	table.update_tips(point+Vector2(6,3))
	check(tip.position!=prev and tip.keys==[speed])
	table.update_tips(card.to_global(Vector2(0,card.speed_rect.end.y+3)))
	check(!tip.visible)

func run():
	table=load("res://table.tscn").instantiate()
	root.add_child(table)
	Fixture.start(table)
	table.set_process_input(false)
	var field=table.field
	var speeds=["Взрывное","Быстрое","Медленное"]
	for i in 3:
		var slot=i*2+1
		field.pointer=Vector2(field.hand_x(slot,false),field.area.end.y-20)
		field.update_focus()
		await create_timer(.4).timeout
		var card=field.hand[slot]
		field.pointer=field.to_local(card.to_global(card.speed_rect.get_center()))
		field.update_focus()
		check(field.hover==slot)
		# На картах в руке подсказок нет.
		table.update_tips(card.to_global(card.speed_rect.get_center()))
		check(!table.tooltip.visible)
		field.cancel()
	table.return_home()
	table.menu.go(table.menu.Page.CARDS)
	await process_frame
	await process_frame
	check_tip(table.menu.browser.cards[1],speeds[0])
	table.update_tips(table.menu.browser.cards[11].to_global(Vector2.ZERO))
	check(!table.tooltip.visible)
	for i in 3:
		table.open_viewer([1,13,10][i])
		await create_timer(.3).timeout
		check_tip(table.inspected,speeds[i])
	var point=table.inspected.to_global(table.inspected.speed_rect.get_center())
	table.update_tips(point)
	check(table.tooltip.visible)
	table.show_art()
	table.update_tips(point)
	check(!table.tooltip.visible)
	if !failed: print("PASS speed_tip")
	quit(int(failed))
