extends SceneTree

const Fixture=preload("res://tests/fixture.gd")
const Game=preload("res://core/match/match_state.gd")
const Rows=preload("res://ui/cards/effect_rows.gd")
const C=Game.Catalog
var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("Безмолвие ",get_stack())

# Раунд 6, у обеих сторон на скамейке Лили 2/3 и Дерек 1/3.
func fresh():
	var g=Game.new()
	Fixture.round_six(g)
	g.hand=[C.WALK]
	return g

func hush(g,unit):
	if C.WALK not in g.hand: g.hand.append(C.WALK)
	g.mana[0]=6
	check(g.play(g.hand.find(C.WALK),unit))

func next_round(g):
	check(g.pass_turn(g.priority) and g.pass_turn(g.priority))

func _initialize(): call_deferred("run")

func card():
	var data=C.lookup(C.WALK)
	check(data.energy==2 and data.speed=="Взрывное" and data.factions==["diks"] and data.rarity=="Эпическая")
	check(C.related_ids(C.WALK)==[C.WALK])
	# Репутацию выбрать нельзя, бойца любой стороны можно. Инициатива остаётся.
	var g=fresh()
	check(!g.play(0,0) and !g.play(0,1))
	hush(g,g.group(0)[0])
	hush(g,g.group(1)[0])
	check(g.priority==0 and g.stack.is_empty() and g.hand.is_empty())

func strips():
	var g=fresh()
	var lily=g.group(1)[0]
	g.Abilities.boost(g,null,lily,1,2,true)
	g.Abilities.boost(g,null,lily,2,2,false,true)
	g.Abilities.grant_skill(g,null,lily,"Стойкость")
	g.Abilities.stun(g,null,lily)
	g.Abilities.delay(g,null,lily,C.LICE)
	check(lily.power==5 and lily.life==7)
	hush(g,lily)
	check(lily.power==2 and lily.life==3 and !lily.barrier and !lily.stunned and lily.delayed.is_empty())
	for skill in ["Изворотливость","Стойкость"]: check(!g.Abilities.has_skill(lily,skill))
	check(Rows.build(lily).map(func(r): return [r.source,r.text])==[["Прогулка позора","Безмолвие"]])
	# Снятое не возвращается в новом раунде.
	next_round(g)
	check(lily.silenced and lily.power==2 and lily.life==3 and Rows.build(lily).size()==1)
	# Новые эффекты действуют, поглощённый Щит не стирает строку Безмолвия.
	g.Abilities.boost(g,null,lily,1,1,true,true)
	g.Abilities.grant_skill(g,null,lily,"Изворотливость")
	check(lily.power==3 and lily.life==4 and g.Abilities.has_skill(lily,"Изворотливость"))
	check(g.Abilities.damage(lily,2,g)==0 and Rows.build(lily)[0].text=="Безмолвие")
	next_round(g)
	check(lily.power==3 and lily.life==4)
	# Каталог не изменился, возврат в руку снимает Безмолвие.
	check(C.lookup(C.LILY).keywords==["Изворотливость"] and g.recall(lily))
	check(!g.spawn(1,C.LILY).silenced)

func wounds():
	# Текущее здоровье ограничивается исходным максимумом карты.
	var g=fresh()
	var maya=g.spawn(1,C.MAYA)
	g.Abilities.boost(g,null,maya,0,2,true)
	maya.life-=1
	hush(g,maya)
	check(maya.life==2)
	# Подготовленный удар будет применён к новым характеристикам.
	g.hand=[C.LOW_BLOW,C.WALK]
	g.Abilities.boost(g,null,maya,0,3)
	check(g.play(0,maya))
	hush(g,maya)
	var predicted=g.forecast()
	check(maya.life==2 and predicted.units.back().life==0)
	check(g.confirm_spells(0) and g.skip_response(1) and g.resolve_next() and maya.life==0)
	check(g.pass_turn(1))
	# Ниже максимума здоровье остаётся прежним.
	maya=g.spawn(1,C.MAYA)
	g.Abilities.boost(g,null,maya,0,2)
	maya.life-=3
	hush(g,maya)
	check(maya.life==1 and g.units.any(func(u): return is_same(u,maya)))
	next_round(g)
	check(maya.life==1)

func abilities():
	# Отсчёт Триады снят, она не погибает.
	var g=fresh()
	var triad=g.spawn(0,C.TRIAD)
	hush(g,triad)
	check(!triad.has("countdown"))
	for i in 4: next_round(g)
	check(triad.life==6 and g.units.any(func(u): return is_same(u,triad)))
	# Ник не создаёт карту, Дерек не отвечает на гибель Майи.
	g=fresh()
	var nick=g.spawn(1,C.NICK)
	var size=g.enemy_hand.size()
	hush(g,nick)
	nick.life=0
	g.Abilities.on_death(g,nick)
	check(g.enemy_hand.size()==size)
	var derek=g.group(0)[1]
	hush(g,derek)
	g.Abilities.on_death(g,{"card_id":C.MAYA,"side":0,"life":0,"silenced":false})
	check(derek.power==1 and derek.life==3 and !g.Abilities.supports(derek))
	# Эфемерный под Безмолвием переживает раунд.
	var guest=g.spawn(1,C.GUESTS)
	hush(g,guest)
	next_round(g)
	check(guest.life==1 and g.units.any(func(u): return is_same(u,guest)))
	# Атака Томми никого не призывает, соседние копии навык сохраняют.
	g=fresh()
	var tommy=g.spawn(0,C.TOMMY)
	var twin=g.spawn(0,C.TOMMY)
	hush(g,tommy)
	check(g.Abilities.has_skill(twin,"Вспыльчивость") and !g.Abilities.has_skill(tommy,"Вспыльчивость"))
	check(g.enter_combat(tommy) and g.declare_attack(0) and g.group(0,true).size()==1)

func combat():
	# В ответ на атаку Безмолвие открывает блок, прогноз совпадает с боем.
	var g=fresh()
	var lily=g.group(0)[0]
	var foe=g.group(1)[1]
	check(g.enter_combat(lily) and g.declare_attack(0) and !g.can_block(foe,0))
	check(lily.power==3)
	g.enemy_hand=[C.WALK]
	check(g.play(0,lily,1) and g.priority==1 and lily.power==2 and lily.lane==0)
	check(g.enter_combat(foe,0) and g.confirm_blocks(1) and g.skip_response(0))
	var expected=g.forecast()
	for pair in g.prepare_combat(): g.hit(pair[0],pair[1])
	g.finish_combat()
	check(lily.life==2 and foe.life==1 and g.hp==expected.hp)
	check(expected.units[0].life==lily.life and expected.units[0].silenced)

	# Вызванный враг освобождается, если навык вызова снят до подтверждения.
	for strip_enemy in [true,false]:
		g=fresh()
		var caller=g.spawn(0,C.NEUTRAL)
		foe=g.group(1)[1]
		if strip_enemy:
			caller=g.group(0)[1]
			g.Abilities.grant_skill(g,null,foe,"Уязвимость")
		check(g.enter_combat(caller) and g.challenge(caller,foe))
		hush(g,foe if strip_enemy else caller)
		check(!foe.forced and foe.lane<0 and caller.lane==0)
	# Другой источник вызова оставляет врага на месте.
	g=fresh()
	var neutral=g.spawn(0,C.NEUTRAL)
	foe=g.group(1)[1]
	check(g.enter_combat(neutral) and g.challenge(neutral,foe))
	hush(g,foe)
	check(foe.forced and foe.lane==0)

func interface():
	var table=load("res://table.tscn").instantiate()
	root.add_child(table)
	Fixture.start(table)
	table.set_process_input(false)
	var field=table.field
	var g=field.game
	field.auto_pass=false
	field.pointer=Vector2(-500,-500)
	g.enemy_hand.clear()
	var lily=g.group(1)[0]
	g.hand[0]=C.WALK
	field.hand[0].setup(C.WALK)
	await create_timer(.6).timeout
	check(field.skill_icons(lily)==["Изворотливость"] and field.status_layer(lily)==field.mist)
	field.spells.cast_burst(0,[lily],0)
	var flew=false
	var stamped=false
	for i in 400:
		await process_frame
		if field.flights.active:
			# До попадания боец выглядит по-прежнему.
			flew=true
			check(!lily.silenced)
		if field.flights.styles.silencing():
			stamped=true
			check(field.busy)
		if stamped and !field.busy: break
	check(flew and stamped and lily.silenced and !field.busy)
	check(field.skill_icons(lily)==["Безмолвие"] and field.status_layer(lily)==null)
	table.open_unit(lily)
	check(table.effects.visible and table.fan.cards[0].silenced)
	table.close_viewer()

func run():
	card()
	strips()
	wounds()
	abilities()
	combat()
	await interface()
	if !failed: print("PASS silence")
	quit(int(failed))
