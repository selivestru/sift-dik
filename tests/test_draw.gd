extends SceneTree

const Fixture=preload("res://tests/fixture.gd")
const Game=preload("res://core/match/match_state.gd")
const C=Game.Catalog
var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("Ничья! ",get_stack())

func fresh(side):
	var game=Game.new()
	Fixture.round_six(game)
	game.units=[]
	game.hand=[]
	game.enemy_hand=[]
	game.hand_grants=[[],[]]
	game.hp=[10,10]
	game.round_owner=side
	game.priority=side
	(game.enemy_hand if side else game.hand).append(C.DRAW)
	return game

# Разыгрывает карту и сверяет результат с прогнозом.
func cast(game,side,target):
	check(game.play(0,target,side))
	var expected=game.forecast()
	check(game.confirm_spells(side) and game.skip_response(1-side) and game.resolve_next())
	check(game.hp==expected.hp)
	return game

# Рикошет: Репутация на экране меняется, только когда до неё долетит вода.
func show_rebound(table,side):
	var field=table.field
	var g=field.game
	var water=field.flights.styles.water
	field.clear_board()
	g.clear_match(0)
	g.hp=[10,10]
	g.mana=[10,10]
	g.priority=side
	g.enemy_hand.clear()
	var unit=g.spawn(1-side,C.JAMIE)
	unit.pos=field.destination(unit)
	g.add_to_hand(side,C.DRAW,"draw")
	while field.flights.creating() or field.flights.active: await process_frame
	check(g.play((g.enemy_hand if side else g.hand).size()-1,unit,side) and g.confirm_spells(side) and g.skip_response(1-side))
	var heard=[]
	var listen=func(kind): heard.append(kind)
	field.sounds.played.connect(listen)
	field.busy=true
	field.continue_exchange()
	while !field.flights.active: await process_frame
	check(field.flights.active[0].style=="water" and unit.life==1)
	while unit.life>0: await process_frame
	var foe=1-side
	check(g.hp[foe]==9 and water.pending(foe)==1 and field.flights.visible_reputation(foe,g.hp[foe])==10)
	check(!field.flights.impacts.any(func(h): return h.target is int) and field.impact_pending())
	while water.pending(foe): await process_frame
	check(field.flights.visible_reputation(foe,g.hp[foe])==9 and field.flights.impacts.any(func(h): return is_same(h.target,foe)))
	while water.shots: await process_frame
	check(!water.gun.visible and !water.blocking())
	field.sounds.played.disconnect(listen)
	check(heard.filter(func(kind): return kind.begins_with("water"))==["water_shot","water_ricochet"])

func _initialize():
	call_deferred("run")

func run():
	for side in 2:
		var foe=1-side
		# Выживший боец Репутацию не трогает.
		var game=fresh(side)
		var unit=game.spawn(foe,C.DEREK)
		cast(game,side,unit)
		check(unit.life==2 and game.hp==[10,10])
		# Погиб враг или свой боец: урон всегда получает соперник.
		for owner in 2:
			game=fresh(side)
			unit=game.spawn(owner,C.JAMIE)
			cast(game,side,unit)
			check(unit.life==0 and game.units.is_empty() and game.hp[foe]==9 and game.hp[side]==10)
		# Щит и Стойкость спасают бойца.
		for skill in ["Щит","Стойкость"]:
			game=fresh(side)
			unit=game.spawn(foe,C.JAMIE)
			if skill=="Щит": unit.barrier=true
			else: unit.granted.append(skill)
			cast(game,side,unit)
			check(unit.life==1 and game.hp==[10,10])
		# Репутация любой стороны теряет только 1.
		for target in 2:
			game=cast(fresh(side),side,target)
			check(game.hp[target]==9 and game.hp[1-target]==10)
		# Цель погибла раньше: эффекта нет.
		game=fresh(side)
		unit=game.spawn(foe,C.JAMIE)
		check(game.play(0,unit,side) and game.confirm_spells(side) and game.skip_response(foe))
		unit.life=0
		check(game.resolve_next() and game.hp==[10,10])
		# Последняя единица Репутации завершает партию.
		game=fresh(side)
		game.hp[foe]=1
		cast(game,side,game.spawn(foe,C.JAMIE))
		check(game.ending==("Поражение" if side else "Победа"))
	var table=load("res://table.tscn").instantiate()
	root.add_child(table)
	Fixture.start(table)
	table.set_process_input(false)
	for side in 2: await show_rebound(table,side)
	table.field.game.clear_match(0)
	table.queue_free()
	await process_frame
	if !failed: print("PASS draw")
	quit(int(failed))
