extends SceneTree

const Catalog=preload("res://cards/catalog.gd")
const Factions=Catalog.Factions
var failed=false
var table

func check(ok):
	if !ok:
		failed=true
		push_error("Check failed ",get_stack())

func _initialize():
	call_deferred("run")

func check_catalog():
	check(Factions.NAMES.size()==10)
	for id in Factions.NAMES:
		var icon=Factions.icon(id)
		check(icon!=null and icon.get_size()==Vector2(88,88))
		check(Catalog.deck_matches_factions([0],[id])==(id in ["hots","purple_rose"]))
	for ids in [[],["unknown"],["hots","hots"],["diks","hots","purple_rose"]]:
		check(!Catalog.deck_matches_factions([0],ids))
	check(!Catalog.deck_matches_factions([0,1],["diks","others"]))
	check(!Catalog.deck_matches_factions([0,1],["hots","purple_rose"]))
	check(!Catalog.deck_matches_factions([999],["hots"]))
	check(Catalog.deck_matches_factions([1,2,3],["diks"]))
	check(Catalog.lookup(0).factions==["purple_rose","hots"])
	for id in [1,2,3]:
		check(Catalog.lookup(id).factions==["diks"])
	var spell=Catalog.lookup(2)
	spell.factions=["diks","hots"]
	check(!Catalog.valid_factions(spell))
	var deck=[]
	deck.resize(39)
	deck.fill(1)
	deck.append(0)
	check(Catalog.deck_matches_factions(deck,["diks","hots"]))
	# Одного бойца учитываем один раз, даже если подходят обе фракции.
	var targets=[0,1].filter(func(id): return Factions.matches(Catalog.lookup(id).factions,["hots","purple_rose"]))
	check(targets==[0])

func tip(point,caption):
	table.update_tips(point)
	check(table.tooltip.visible==(caption!=""))
	if caption!="":
		check(table.tooltip.entries[0].title==caption)
		check(table.screen.encloses(Rect2(table.tooltip.position,table.tooltip.extent)))

func run():
	check_catalog()
	table=load("res://table.tscn").instantiate()
	root.add_child(table)
	table.set_process_input(false)
	var f=table.field
	var game=f.game
	check(game.deck_factions==[["diks","hots"],["diks","purple_rose"]])
	for side in 2:
		check(Catalog.deck_matches_factions(game.decks[side],game.deck_factions[side]))
		tip(f.to_global(f.deck_badge_center(side,0)),"ДИКи")
		tip(f.to_global(f.deck_badge_center(side,1)),"Пурпурная роза" if side else "СЕКСи")
		tip(f.to_global(f.DECK_POS[side]),"")
	game.deck_factions[0]=["others"]
	tip(f.to_global(f.deck_badge_center(0,0)),"Другие")
	tip(f.to_global(f.deck_badge_center(0,0)+Vector2(0,24)),"")
	game.deck_factions[0]=["diks","hots"]
	for i in [2,3]:
		f.pointer=Vector2(f.hand_x(i,false),f.area.end.y-20)
		f.update_focus()
		await create_timer(.5).timeout
		var card=f.hand[i]
		for j in card.data.factions.size():
			var point=card.to_global(card.badge_center(j))
			f.pointer=f.to_local(point)
			f.update_focus()
			check(f.hover==i)
			tip(point,Factions.NAMES[card.data.factions[j]])
		f.cancel()
	var foe=game.group(1)[0]
	var badge=f.to_global(f.icon_rect(foe,foe.pos,0,1).get_center())
	tip(badge,"Изворотливость")
	var click=InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT
	click.pressed=true
	click.position=table.to_global(table.MENU.get_center())
	table._input(click)
	check(table.gallery and !table.tooltip.visible)
	for page in table.page_count():
		table.show_page(page)
		tip(badge,"")
		for side in 2:
			for index in 2:
				tip(f.to_global(f.deck_badge_center(side,index)),"")
	table.show_page(0)
	var lily=table.cards[0]
	var snow=table.cards[1]
	tip(lily.to_global(lily.badge_center(0)),"Пурпурная роза")
	tip(lily.to_global(lily.badge_center(1)),"СЕКСи")
	tip(snow.to_global(snow.badge_center(0)),"ДИКи")
	tip(snow.to_global(snow.badge_center(0)+Vector2(24,0)),"ДИКи")
	tip(lily.to_global(lily.badge_center(0)+Vector2(0,24)),"Пурпурная роза")
	tip(lily.to_global(lily.badge_center(0).lerp(lily.badge_center(1),.5)),"")
	tip(lily.to_global(lily.badge_center(1)-Vector2(0,24)),"СЕКСи")
	tip(f.to_global(f.deck_badge_center(0,0)),"")
	table.open_viewer(0)
	tip(lily.to_global(lily.badge_center(0)),"")
	table.close_viewer()
	tip(badge,"")
	tip(lily.to_global(lily.badge_center(0)),"Пурпурная роза")
	click.position=table.to_global(table.SWITCH.get_center())
	table._input(click)
	check(!table.gallery and !table.tooltip.visible)
	tip(badge,"Изворотливость")
	if !failed: print("PASS factions")
	quit(int(failed))
