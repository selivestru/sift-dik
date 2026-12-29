extends SceneTree

const Game=preload("res://core/match/match_state.gd")
const C=Game.Catalog
const Fixture=preload("res://tests/fixture.gd")
var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("Леон ",get_stack())

func advance(g):
	check(g.pass_turn(g.priority))
	check(g.pass_turn(g.priority))

func fresh():
	var g=Game.new()
	Fixture.round_six(g)
	return g

func leon():
	# Розыгрыш вытягивает одного Джейми. Без него в колоде добора нет.
	var g=fresh()
	g.decks[0]=[C.LILY,C.JAMIE,C.JAMIE,C.DEREK]
	g.hand=[C.LEON]
	check(g.play(0) and g.hand==[C.JAMIE] and g.decks[0]==[C.LILY,C.JAMIE,C.DEREK] and g.mana[0]==2)
	var unit=g.units.back()
	check(unit.power==3 and unit.life==3 and g.Abilities.has_skill(unit,"Выбор противника"))
	g=fresh()
	g.hand=[C.LEON]
	check(g.play(0) and g.hand.is_empty() and !g.ending)
	# Прямой призыв никого не вытягивает.
	g=fresh()
	g.decks[0]=[C.JAMIE]
	g.hand=[]
	g.spawn(0,C.LEON)
	check(g.hand.is_empty())

	# Майя лечит на 2, прибавка всё равно +1. Вражеский Леон не откликается.
	g=fresh()
	unit=g.spawn(0,C.LEON)
	var enemy=g.spawn(1,C.LEON)
	g.hp=[10,20]
	g.hand=[C.MAYA]
	check(g.play(0) and g.hp[0]==12 and unit.power==4 and unit.life==3 and enemy.power==3)
	# Лечение соперника усиливает только его Леона.
	g.heal_reputation(1,1)
	check(unit.power==4 and enemy.power==4)
	advance(g)
	check(unit.power==3 and enemy.power==3 and !unit.effects)

	# Каждое лечение считается отдельно, полная Репутация не мешает. Прибавка держится один раунд.
	g=fresh()
	unit=g.spawn(0,C.LEON)
	var second=g.spawn(0,C.LEON)
	for i in 2: g.spawn(0,C.JAMIE)
	g.hp=[20,20]
	for i in 2:
		advance(g)
		check(g.hp[0]==20 and unit.power==5 and second.power==5 and unit.effects.size()==2)
	# Безмолвие отключает отклик.
	g.Abilities.silence(g,null,unit)
	advance(g)
	check(unit.power==3 and second.power==5)
	# Погибший не откликается.
	second.life=0
	g.heal_reputation(0,1)
	check(second.power==5)

func help_bro():
	var g=fresh()
	g.hand=[C.HELP_BRO]
	var row=g.group(0)
	var before=row.map(func(u): return [u.power,u.life])
	check(!g.play(0,[row[0]]) and !g.play(0,[row[0],row[0]]) and !g.play(0,[row[0],g.group(1)[0]]))
	check(g.play(0,row.slice(0,2)) and g.priority==0 and !g.stack and g.hand.is_empty())
	for i in 2: check([row[i].power,row[i].life]==[before[i][0]+1,before[i][1]+1])
	advance(g)
	for i in 2: check([row[i].power,row[i].life]==before[i])

# Число Леона меняется только после удара жетона.
func shown():
	var table=load("res://table.tscn").instantiate()
	table.menu.library.path="user://test_leon_%d.cfg" % OS.get_process_id()
	table.menu.audio_path=table.menu.library.path+".audio"
	root.add_child(table)
	Fixture.start(table)
	var field=table.field
	var g=field.game
	var fx=field.flights
	var unit=g.spawn(0,C.LEON)
	for i in 2: g.spawn(0,C.JAMIE)
	g.hp=[10,20]
	field.pass_side(g.priority)
	field.pass_side(g.priority)
	check(field.intro!=null and unit.power==5)
	var power=func(u): return fx.visible_stats(u,Vector2i(u.power,u.life)).x
	field.set_process(false)
	var seen=[]
	while field.intro or fx.active:
		field._process(1.0/60)
		var now=[fx.visible_reputation(0,g.hp[0]),power.call(unit)]
		if !seen or seen.back()!=now: seen.append(now)
	check(seen.front()==[10,3] and seen.back()==[12,5])
	# Прибавка никогда не опережает Репутацию.
	check(seen.all(func(s): return s[1]-3<=s[0]-10))
	check(seen.any(func(s): return s[1]==4))
	# Разыгранная Майя: сначала добор и жетон, затем прибавка.
	field.set_process(true)
	Fixture.board(field)
	g.units=[]
	unit=g.spawn(0,C.LEON)
	g.hp=[10,20]
	g.mana=[10,10]
	g.hand[0]=C.MAYA
	field.hand[0].setup(C.MAYA)
	field.pointer=Vector2(-500,-500)
	await create_timer(.6).timeout
	field.set_process(false)
	field.commit_card(field.hand[0],null)
	# Боец выходит после перелёта карты через центр.
	for i in 300:
		if g.hp[0]>10: break
		field._process(1.0/60)
		await process_frame
	check(unit.power==4 and g.hp[0]==12)
	seen=[]
	while fx.active or fx.fetches:
		field._process(1.0/60)
		var now=[fx.visible_reputation(0,g.hp[0]),power.call(unit)]
		if !seen or seen.back()!=now: seen.append(now)
	check(seen==[[10,3],[12,3],[12,4]])
	field.set_process(true)
	table.queue_free()
	await process_frame

func run():
	leon()
	help_bro()
	await shown()
	if !failed: print("PASS leon")
	quit(int(failed))

func _initialize():
	check(C.related_ids(C.LEON)==[C.LEON,C.HELP_BRO,C.JAMIE] and C.related_ids(C.HELP_BRO)==[C.HELP_BRO,C.LEON,C.JAMIE])
	for id in [C.LEON,C.HELP_BRO]:
		check(C.deck_matches_factions([id],["diks"]) and !C.deck_matches_factions([id],["hots"]))
	run.call_deferred()
