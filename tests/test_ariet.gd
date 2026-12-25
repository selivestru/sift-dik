extends SceneTree

const Fixture=preload("res://tests/fixture.gd")
const Game=preload("res://core/match/match_state.gd")
const RoundIntro=preload("res://animations/round_intro.gd")
const C=Game.Catalog
var failed=false
var table
var field
var g
var foes=[]

func check(ok):
	if !ok:
		failed=true
		push_error("Ариет ",get_stack())

func advance(game):
	check(game.pass_turn(game.priority) and game.pass_turn(game.priority))

# Раунд 6, у игрока в руке одна Ариет, у обеих сторон Лили и Дерек.
func fresh(kind=C.ARIET):
	var game=Game.new()
	Fixture.round_six(game)
	game.hand=[kind]
	return game

func turns(unit):
	return unit.delayed.map(func(e): return e.turns)

func _initialize(): call_deferred("run")

func rules():
	var data=C.lookup(C.ARIET)
	check(data.energy==2 and data.attack==1 and data.health==1 and data.factions==["hots"])
	check(C.lookup(C.LICE).speed=="Медленное" and C.lookup(C.LICE).energy==1)
	check(C.related_ids(C.ARIET)==[C.ARIET,C.LICE] and C.related_ids(C.LICE)==[C.LICE,C.ARIET])
	for count in 3:
		var game=fresh()
		var foes=game.group(1)
		check(game.play(0,null,0,-1,foes.slice(0,count)) and game.mana[0]==4 and game.priority==1)
		check(game.stack.is_empty() and game.pending.is_empty())
		for i in 2: check(turns(foes[i])==([2] if i<count else []))

	var crowded=fresh()
	foes=crowded.group(1)
	var third=crowded.spawn(1,C.MAYA)
	var dead=crowded.spawn(1,C.MAYA)
	dead.life=0
	for bad in [[foes[0],foes[0]],[crowded.group(0)[0]],[foes[0],foes[1],third],[dead],[1],[foes[0].duplicate(true)]]:
		check(!crowded.play(0,null,0,-1,bad))
	check(crowded.mana[0]==6 and crowded.reserve[0]==2 and crowded.hand==[C.ARIET] and crowded.priority==0)
	check(crowded.units.all(func(u): return u.delayed.is_empty()))
	# Картам без выбора врагов список не нужен.
	crowded.hand=[C.DEREK,C.LICE]
	check(!crowded.play(0,null,0,-1,[foes[0]]) and !crowded.play(1,foes[0],0,-1,[foes[1]]))
	check(crowded.hand.size()==2 and crowded.mana[0]==6 and crowded.pending.is_empty())

	# Прямой призыв без целей никого не заражает.
	var game=fresh()
	check(game.spawn(0,C.ARIET)!=null and game.units.all(func(u): return u.delayed.is_empty()))
	# Без врагов Ариет просто выходит.
	game=fresh()
	game.units=game.group(0)
	check(game.play(0) and game.units.back().card_id==C.ARIET)

func countdowns():
	var game=fresh()
	var derek=game.group(1)[1]
	check(game.play(0,null,0,-1,[derek]) and game.turn==6)
	advance(game)
	check(game.turn==7 and turns(derek)==[1] and derek.life==3)
	advance(game)
	check(game.turn==8 and derek.delayed.is_empty() and derek.life==1)

	# Два наложения в разные раунды идут отдельно.
	game=fresh()
	derek=game.group(1)[1]
	derek.life=10
	check(game.play(0,null,0,-1,[derek]))
	advance(game)
	game.Abilities.delay(game,null,derek,C.LICE)
	check(turns(derek)==[1,2])
	advance(game)
	check(turns(derek)==[1] and derek.life==8)
	advance(game)
	check(derek.delayed.is_empty() and derek.life==6)

	# Стойкость уменьшает каждый удар отдельно.
	game=fresh()
	derek=game.group(1)[1]
	derek.granted.append("Стойкость")
	for i in 2: game.Abilities.delay(game,null,derek,C.LICE)
	advance(game)
	var amounts=[]
	game.damage_dealt.connect(func(_target,amount): amounts.append(amount))
	advance(game)
	check(amounts==[1,1] and derek.life==1)

	# Гибель и ally_death ровно один раз.
	game=fresh()
	derek=game.group(1)[1]
	var maya=game.spawn(1,C.MAYA)
	for i in 2: game.Abilities.delay(game,null,maya,C.LICE)
	advance(game)
	advance(game)
	check(!game.units.any(func(u): return is_same(u,maya)))
	check(derek.power==3 and derek.granted_power==2 and derek.granted_health==1)

	# Погибший от вшей не получает усиление Джози.
	game=fresh()
	var josy=game.spawn(0,C.JOSY)
	var weak=game.spawn(0,C.ARIET)
	game.Abilities.delay(game,null,weak,C.LICE)
	advance(game)
	check(weak.power==2 and weak.life==2)
	weak.life=2
	advance(game)
	check(!game.units.any(func(u): return is_same(u,weak)) and weak.life==0)
	check(game.units.any(func(u): return is_same(u,josy)))

	# Отсчёт Триады и вши не мешают друг другу.
	game=fresh()
	var triad=game.spawn(1,C.TRIAD)
	game.Abilities.delay(game,null,triad,C.LICE)
	advance(game)
	check(triad.countdown==2 and turns(triad)==[1] and triad.life==6)
	advance(game)
	check(triad.countdown==1 and triad.delayed.is_empty() and triad.life==4)
	advance(game)
	check(!game.units.any(func(u): return is_same(u,triad)))

	# Уход с поля снимает эффект.
	game=fresh()
	var ally=game.group(0)[1]
	game.Abilities.delay(game,null,ally,C.LICE)
	game.hand=[]
	check(game.recall(ally) and game.play(0) and game.units.back().delayed.is_empty())

	# Замена на полной скамейке.
	game=fresh()
	for i in 4: game.spawn(0,C.MAYA)
	var old=game.group(0)[2]
	foes=game.group(1)
	check(!game.play(0,null,0,-1,foes) and game.play(0,old,0,-1,foes))
	check(game.group(0).size()==6 and !game.units.any(func(u): return is_same(u,old)))
	check(turns(foes[0])==[2] and turns(foes[1])==[2])

func spell():
	var game=fresh(C.LICE)
	var derek=game.group(1)[1]
	check(game.play(0,game.group(0)[0]) and game.cancel_spell(0) and game.play(0,derek))
	# Прогноз накладывает эффект только на копию и не заглядывает в следующий раунд.
	var expected=game.forecast()
	check(turns(expected.units[3])==[2] and expected.units[3].life==3 and derek.delayed.is_empty())
	check(game.confirm_spells(0) and game.stack.size()==1 and derek.delayed.is_empty())
	check(game.skip_response(1) and game.resolve_next())
	check(turns(derek)==[2] and derek.life==expected.units[3].life and game.hp==expected.hp)
	advance(game)
	expected=game.forecast()
	check(expected.units[3].life==3 and turns(expected.units[3])==[1])
	expected.units[3].delayed[0].turns=9
	expected.units[3].delayed.append({})
	check(turns(derek)==[1])

	# Цель ушла с поля до применения: эффекта нет.
	game=fresh(C.LICE)
	derek=game.group(1)[1]
	check(game.play(0,derek) and game.confirm_spells(0))
	check(game.recall(derek) and game.skip_response(1) and game.resolve_next())
	check(game.units.all(func(u): return u.delayed.is_empty()) and game.mana[0]+game.reserve[0]==7)

func click(p,button=MOUSE_BUTTON_LEFT):
	var e=InputEventMouseButton.new()
	e.button_index=button
	e.position=field.to_global(p)
	e.pressed=true
	table._input(e)
	e.pressed=false
	table._input(e)

func key(code):
	var e=InputEventKey.new()
	e.keycode=code
	e.pressed=true
	table._input(e)

func arrange():
	Fixture.board(field)
	g.hand[0]=C.ARIET
	field.hand[0].setup(C.ARIET)
	field.pointer=Vector2(-500,-500)
	await create_timer(.6).timeout
	foes=g.group(1)

func interface():
	table=load("res://table.tscn").instantiate()
	root.add_child(table)
	Fixture.start(table)
	table.set_process_input(false)
	field=table.field
	g=field.game
	var picker=field.picker

	await arrange()
	var count=g.units.size()
	field.commit_card(field.hand[0],null)
	check(picker.active() and g.hand.size()==8 and g.mana[0]==6 and g.units.size()==count)
	check(field.spells.holds(0) and field.can_cancel() and field.action()=="Без целей")
	check(!field.can_play(field.hand[2]) and field.auto_wait==0)
	click(g.group(0)[0].pos)
	check(picker.targets.is_empty() and picker.active())
	click(foes[0].pos)
	check(picker.targets.size()==1 and field.action()=="Подтвердить")
	click(foes[0].pos)
	check(picker.targets.is_empty())
	key(KEY_ESCAPE)
	check(!picker.active() and g.hand.size()==8 and g.mana[0]==6 and g.priority==0)
	field.commit_card(field.hand[0],null)
	click(foes[0].pos)
	click(Vector2.ZERO,MOUSE_BUTTON_RIGHT)
	check(!picker.active() and g.units.size()==count and foes[0].delayed.is_empty())
	# Одна цель подтверждается центральной кнопкой.
	field.commit_card(field.hand[0],null)
	click(foes[1].pos)
	click(field.BUTTON)
	check(!picker.active() and g.units.back().card_id==C.ARIET and g.mana[0]==4)
	check(turns(foes[1])==[2] and foes[0].delayed.is_empty() and g.priority==1)
	check(field.flights.pending_delay(foes[1].delayed[0]))

	# Вторая цель завершает розыгрыш сама.
	await arrange()
	field.commit_card(field.hand[0],null)
	click(foes[0].pos)
	click(foes[1].pos)
	check(!picker.active() and turns(foes[0])==[2] and turns(foes[1])==[2])

	# Полная скамейка: заменяемый союзник, затем враги, затем падение карты.
	await arrange()
	for i in 4: g.spawn(0,C.MAYA)
	await create_timer(.6).timeout
	var old=g.group(0)[1]
	field.pointer=field.DROP_ZONE.get_center()
	field.play(field.hand[0])
	check(field.replacement==field.hand[0])
	click(old.pos)
	check(picker.active() and is_same(picker.replaced,old) and field.replacement==null and g.hand.size()==8)
	click(foes[0].pos)
	click(foes[1].pos)
	check(field.swap.active() and field.busy and g.hand.size()==8)
	await create_timer(1.0).timeout
	check(!field.swap.active() and !g.units.any(func(u): return is_same(u,old)))
	check(turns(foes[0])==[2] and turns(foes[1])==[2])

	# Значок один: срок одного эффекта или число эффектов.
	await arrange()
	var target=foes[1]
	var source=g.group(0)[0]
	check(field.delay_mark(target.delayed,false)==null)
	g.Abilities.delay(g,source,target,C.LICE)
	field.flights.clear()
	var mark=field.delay_mark(target.delayed,false)
	check(mark.label=="2" and !mark.urgent)
	for i in 2: g.Abilities.delay(g,source,target,C.LICE)
	field.flights.clear()
	target.delayed[0].turns=1
	mark=field.delay_mark(target.delayed,false)
	check(mark.label=="x3" and mark.urgent)
	check(field.skill_tip(field.delay_center(target))==["Отсчёт"])
	check(C.related_ids(C.ARIET).size()==2 and field.Card.Skills.TIPS["Отсчёт"]=="В начале каждого раунда счётчик уменьшается на 1. На нуле срабатывает эффект карты.")

	# Надпись меняется с xN на число вместе с убыванием счётчика, не раньше.
	await arrange()
	var shared=foes[1]
	shared.life=10
	shared.delayed=[{"turns":1,"damage":2,"card":C.LICE},{"turns":2,"damage":2,"card":C.LICE}]
	g.passed=true
	field.set_process(false)
	field.pass_side(0)
	var earlier=field.intro.before(shared).delayed
	while field.intro.elapsed<RoundIntro.LAND-.02: field._process(1.0/60)
	check(field.delay_mark(earlier,true).label=="x2")
	while field.intro.elapsed<RoundIntro.COUNTDOWN_END-.02: field._process(1.0/60)
	check(field.delay_mark(earlier,true).label=="1")
	while field.intro!=null: field._process(1.0/60)
	check(field.delay_mark(shared.delayed,false).label=="1")
	field.set_process(true)

	# При смене раунда урон и гибель не видны до LAND.
	await arrange()
	var lily=foes[0]
	var derek=foes[1]
	lily.delayed=[{"turns":1,"damage":2}]
	derek.delayed=[{"turns":1,"damage":2},{"turns":1,"damage":2}]
	g.passed=true
	field.set_process(false)
	field.pass_side(0)
	var intro=field.intro
	check(intro!=null and lily.life==1 and !g.units.any(func(u): return is_same(u,derek)))
	check(intro.lost(lily)==2 and intro.before(lily).delayed[0].turns==1 and intro.expiring.size()==1)
	while intro.elapsed<RoundIntro.LAND-.05: field._process(1.0/60)
	check(!intro.landed and field.flights.impacts.is_empty() and field.parts.blocks.is_empty())
	while intro.elapsed<RoundIntro.LAND+.02: field._process(1.0/60)
	check(intro.landed and field.flights.impacts.size()==3 and field.flights.impacts[2].row==1)
	while field.intro!=null: field._process(1.0/60)
	check(field.intro==null and lily.life==1)
	field.set_process(true)

func run():
	rules()
	countdowns()
	spell()
	await interface()
	if !failed: print("PASS ariet")
	quit(int(failed))
