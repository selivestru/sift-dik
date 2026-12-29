extends SceneTree

const Fixture=preload("res://tests/fixture.gd")
const Game=preload("res://core/match/match_state.gd")
const Rows=preload("res://ui/cards/effect_rows.gd")
const Card=preload("res://ui/cards/card.gd")
const C=Game.Catalog
var failed=false
var table
var field
var g

func check(ok):
	if !ok:
		failed=true
		push_error("Действующие эффекты ",get_stack())

# Строки блока в виде «источник: действие xN».
func rows(unit):
	return Rows.build(unit).map(func(r): return "%s: %s%s" % [r.source,r.text," x%d" % r.count if r.count>1 else ""])

func advance(game):
	check(game.pass_turn(game.priority) and game.pass_turn(game.priority))

func fresh():
	var game=Game.new()
	Fixture.round_six(game)
	return game

func _initialize(): call_deferred("run")

func sources():
	var game=fresh()
	var lily=game.group(0)[0]
	var derek=game.group(0)[1]
	# Врождённые навыки карты в блок не входят.
	check(rows(lily).is_empty() and rows(derek).is_empty())

	# Поддержка Дерека: прибавка до конца раунда, повторная объединяется.
	derek.lane=0
	lily.lane=1
	game.Abilities.trigger(game,"attack",derek)
	check(rows(lily)==["Дерек: +1|+1 до конца раунда"])
	game.Abilities.trigger(game,"attack",derek)
	check(rows(lily)==["Дерек: +1|+1 до конца раунда x2"])
	# Гибель Майи даёт Дереку прибавку и навык.
	game.Abilities.trigger(game,"ally_death",derek,null,{"card_id":C.MAYA})
	check(rows(derek)==["Дерек: +2|+1","Дерек: Стойкость"])
	# Начало раунда Джози.
	game=fresh()
	var giver=game.spawn(0,C.JOSY)
	game.Abilities.trigger(game,"round_start",giver)
	check(game.units.any(func(u): return rows(u)==["Джози: +1|+1"]))

	# Постоянная прибавка остаётся, временные записи и Щит исчезают.
	game=fresh()
	lily=game.group(0)[0]
	derek=game.group(0)[1]
	var josy={"card_id":C.JOSY}
	game.Abilities.boost(game,josy,lily,1,1,true)
	game.Abilities.boost(game,{"kind":C.TOGETHER},lily,2,2,false,true)
	game.Abilities.boost(game,{"kind":C.TOGETHER},lily,0,0,false,true)
	game.Abilities.stun(game,{"kind":C.LOW_BLOW},lily)
	game.Abilities.stun(game,{"kind":C.LOW_BLOW},lily)
	game.Abilities.grant_skill(game,{"card_id":C.LILY},lily,"Уязвимость")
	game.Abilities.grant_skill(game,{"card_id":C.MAYA},lily,"Уязвимость")
	check(rows(lily)==["Джози: +1|+1","Вместе и навсегда: +2|+2 и Щит до конца раунда",
		"Удар в пах: Оглушение до конца раунда","Лили: Уязвимость"])
	# Навык, который у бойца уже есть, не записывается.
	var innate=game.card_data(derek.card_id).get("keywords",[])
	for skill in innate: game.Abilities.grant_skill(game,josy,derek,skill)
	check(derek.effects.is_empty())

	# Прогноз не меняет список.
	var before=lily.effects.duplicate(true)
	game.forecast()
	check(lily.effects==before)

	# Снятый ударом Щит уходит, прибавка той же записи остаётся.
	check(game.Abilities.damage(lily,3,game)==0)
	check(rows(lily)[1]=="Вместе и навсегда: +2|+2 до конца раунда")
	advance(game)
	check(game.turn==7 and rows(lily)==["Джози: +1|+1","Лили: Уязвимость"])

	# Щит без прибавки исчезает целиком.
	game.Abilities.boost(game,{"kind":C.TOGETHER},derek,0,0,false,true)
	check(rows(derek)==["Вместе и навсегда: Щит до конца раунда"])
	game.Abilities.damage(derek,1,game)
	check(derek.effects.is_empty())

	# Возврат в руку и повторный розыгрыш начинают с пустого списка.
	check(game.recall(lily))
	var again=game.spawn(0,C.LILY)
	check(again.effects.is_empty() and rows(again).is_empty())

func lice():
	var game=fresh()
	var derek=game.group(1)[1]
	derek.life=20
	game.Abilities.delay(game,{"card_id":C.ARIET},derek,C.LICE)
	game.Abilities.delay(game,{"kind":C.LICE},derek,C.LICE)
	check(rows(derek)==["Лобковые вши: Через 2 раунда: 2 ед. урона x2"])
	advance(game)
	game.Abilities.delay(game,null,derek,C.LICE)
	check(rows(derek)==["Лобковые вши: Через 1 раунд: 2 ед. урона x2","Лобковые вши: Через 2 раунда: 2 ед. урона"])
	advance(game)
	check(derek.life==16 and rows(derek)==["Лобковые вши: Через 1 раунд: 2 ед. урона"])
	advance(game)
	check(derek.life==14 and rows(derek).is_empty())

	check(Rows.rounds(1)=="1 раунд" and Rows.rounds(3)=="3 раунда" and Rows.rounds(5)=="5 раундов")
	check(Rows.rounds(11)=="11 раундов" and Rows.rounds(21)=="21 раунд")
	var triad=game.spawn(0,C.TRIAD)
	check(rows(triad)==["Триада: Через %s: погибнет" % Rows.rounds(triad.countdown)])
	# Отсчёт стоит выше прочих эффектов, ближайший срок первым.
	game.Abilities.boost(game,null,triad,1,1)
	game.Abilities.delay(game,null,triad,C.LICE)
	check(Rows.build(triad).map(func(r): return r.turns)==[2,3,0])

func colors():
	for base in [1,3]:
		check(Card.stat_color(base+1,base)==Card.RAISED and Card.stat_color(base-1,base)==Card.LOWERED)
		check(Card.stat_color(base,base)==Card.WHITE)
	# Прибавка здоровья и ранение на столько же дают обычное число.
	var game=fresh()
	var derek=game.group(0)[1]
	var health=game.card_data(derek.card_id).health
	game.Abilities.boost(game,null,derek,0,1,true)
	game.Abilities.damage(derek,1,game)
	check(Card.stat_color(derek.life,health)==Card.WHITE)

# Кнопка слева от глазика переключает центральную карту на исходную и обратно.
func toggle():
	var fan=table.fan
	var own=g.group(0)[1]
	var panel=table.effects
	click(own.pos,MOUSE_BUTTON_RIGHT)
	var shown=fan.cards[0]
	# Нетронутую карту сравнивать не с чем.
	check(!fan.comparable)
	click(fan.toggle)
	check(!fan.original and table.viewing==own.card_id)
	table.close_viewer()
	var printed=shown_keys(own.card_id)
	g.Abilities.grant_skill(g,source(C.LILY),own,"Уязвимость")
	g.Abilities.boost(g,source(C.DEREK),own,1,0)
	g.Abilities.delay(g,g.group(1)[0],own,C.LICE)
	field.flights.clear()
	await create_timer(.6).timeout
	click(own.pos,MOUSE_BUTTON_RIGHT)
	shown=fan.cards[0]
	var data=C.lookup(own.card_id)
	check(fan.comparable and !fan.original and panel.visible)
	check(shown.current==Vector2i(own.power,own.life))
	check(shown.skill_keys().has("Уязвимость") and shown.skill_keys()[0]=="Отсчёт" and shown.countdown!=null)
	click(fan.toggle)
	check(fan.original and !panel.visible and table.viewing==own.card_id)
	check(shown.current==null and shown.countdown==null and shown.skill_keys()==printed)
	check(shown.data.energy==data.energy and !shown.silenced)
	# Следующий кадр не возвращает текущие числа.
	await process_frame
	check(shown.current==null and !panel.visible)
	click(fan.toggle)
	check(!fan.original and panel.visible and shown.current!=null and shown.skill_keys().has("Уязвимость"))
	# У связанных карт кнопки нет.
	if fan.cards.size()>1:
		fan.select(1)
		check(!fan.has_toggle())
		fan.select(0)
	click(fan.toggle)
	table.close_viewer()
	# Новый просмотр начинается с текущего состояния.
	click(own.pos,MOUSE_BUTTON_RIGHT)
	check(!fan.original and fan.comparable)
	g.Abilities.silence(g,source(C.WALK),own)
	table.update_effects()
	shown=fan.cards[0]
	check(shown.silenced and fan.comparable and shown.skill_keys()==printed)
	click(fan.toggle)
	check(!shown.silenced and fan.original)
	table.close_viewer()

func shown_keys(card_id):
	var card=preload("res://ui/cards/card.gd").new()
	card.setup(card_id)
	var keys=card.printed_keys()
	card.free()
	return keys

# Источник эффекта на поле: боец с нужной картой, от него летит эффект.
func source(card_id):
	var unit=g.group(0)[0].duplicate()
	unit.card_id=card_id
	return unit

func click(point,button=MOUSE_BUTTON_LEFT):
	for pressed in [true,false]:
		var e=InputEventMouseButton.new()
		e.button_index=button
		e.pressed=pressed
		e.position=table.to_global(point)
		table._input(e)

func interface():
	table=load("res://table.tscn").instantiate()
	root.add_child(table)
	Fixture.start(table)
	table.set_process_input(false)
	field=table.field
	g=field.game
	Fixture.board(field)
	await create_timer(.6).timeout
	var panel=table.effects
	var own=g.group(0)[1]
	var foe=g.group(1)[0]
	await toggle()
	Fixture.board(field)
	await create_timer(.6).timeout
	own=g.group(0)[1]
	foe=g.group(1)[0]
	for unit in [own,foe]:
		# Без эффектов панели нет.
		click(unit.pos,MOUSE_BUTTON_RIGHT)
		check(table.viewing==unit.card_id and !panel.visible)
		table.close_viewer()
	g.Abilities.boost(g,source(C.JOSY),own,1,1,true)
	g.Abilities.delay(g,g.group(0)[0],foe,C.LICE)
	field.flights.clear()
	await create_timer(.6).timeout
	for unit in [own,foe]:
		click(unit.pos,MOUSE_BUTTON_RIGHT)
		table.update_effects()
		check(table.viewing==unit.card_id and panel.visible and panel.rows==Rows.build(unit))
		var shown=table.fan.cards[0]
		check(shown.current==Vector2i(unit.power,unit.life))
		# Связанные карты остаются с базовыми числами и без панели.
		check(table.fan.cards.slice(1).all(func(c): return c.current==null))
		check(panel.position.x+panel.WIDTH*panel.scale.x<=panel.RIGHT+1)
		check(panel.position.y+panel.height*panel.scale.y<=table.screen.end.y-table.fan.BAR_HEIGHT)
		if table.fan.cards.size()>1:
			table.fan.select(1)
			table.update_effects()
			check(!panel.visible)
			table.fan.select(0)
			table.update_effects()
			check(panel.visible)
		table.close_viewer()
		check(!panel.visible and table.inspected_unit==null)

	# Открытый просмотр следует за бойцом и переживает его уход.
	click(own.pos,MOUSE_BUTTON_RIGHT)
	g.Abilities.boost(g,source(C.DEREK),own,1,0)
	table.update_effects()
	check(panel.rows.size()==2 and table.fan.cards[0].current.x==own.power)
	# Длинный список уменьшается, но помещается целиком.
	for i in 14: g.Abilities.boost(g,source(C.DEREK),own,i+2,i)
	table.update_effects()
	# Экран Full HD в логических координатах.
	var full_hd=Rect2(-71,0,1422,800)
	panel.display(panel.rows,full_hd,table.fan.BAR_HEIGHT)
	check(panel.entries.size()==16 and panel.scale.y<1)
	check(panel.position.x>=full_hd.position.x and panel.position.y>=0)
	check(panel.position.y+panel.height*panel.scale.y<=full_hd.end.y-table.fan.BAR_HEIGHT)
	g.units=g.units.filter(func(u): return !is_same(u,own))
	table.update_effects()
	check(!panel.visible and table.fan.cards[0].current==null and table.viewing==own.card_id)
	table.close_viewer()

	# Карта в руке и карта коллекции открываются без панели и с базовыми числами.
	field.pointer=Vector2(-500,-500)
	var held=field.hand[0]
	field.inspect.emit(held.card_id)
	check(table.viewing==held.card_id and !panel.visible and table.fan.cards[0].current==null)
	table.close_viewer()
	table.return_home()
	table.menu.inspect.emit(C.DEREK)
	table.update_effects()
	check(!panel.visible and table.fan.cards[0].current==null)
	table.close_viewer()

func run():
	sources()
	lice()
	colors()
	await interface()
	if !failed: print("PASS effects_panel")
	quit(int(failed))
