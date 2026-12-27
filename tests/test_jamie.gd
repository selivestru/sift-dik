extends SceneTree

const Game=preload("res://core/match/match_state.gd")
const C=Game.Catalog
const Fixture=preload("res://tests/fixture.gd")
var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("Джейми ",get_stack())

func advance(g):
	check(g.pass_turn(g.priority))
	check(g.pass_turn(g.priority))

# Подтверждённое заклинание проходит очередь, соперник не отвечает.
func resolve(g):
	check(g.confirm_spells(0) and g.skip_response(1) and g.resolve_next())

# Лечение в начале раунда переживает заставку: число меняется только после полёта.
func shown_heal():
	var table=load("res://table.tscn").instantiate()
	table.menu.library.path="user://test_jamie_%d.cfg" % OS.get_process_id()
	table.menu.audio_path=table.menu.library.path+".audio"
	root.add_child(table)
	Fixture.start(table)
	var field=table.field
	var g=field.game
	field.auto_pass=false
	g.spawn(0,C.JAMIE)
	g.hp=[10,20]
	field.pass_side(g.priority)
	field.pass_side(g.priority)
	check(field.intro!=null and g.hp[0]==11 and field.flights.visible_reputation(0,11)==10)
	Engine.time_scale=8
	while field.intro or field.flights.active: await process_frame
	Engine.time_scale=1
	check(field.flights.visible_reputation(0,11)==11)
	# При полной Репутации эффект тоже летит.
	g.hp=[20,20]
	field.pass_side(g.priority)
	field.pass_side(g.priority)
	check(g.hp[0]==20 and field.flights.active.any(func(f): return f.kind==field.flights.Kind.HEAL and f.amount==0))
	table.queue_free()
	await process_frame

func _initialize():
	check(C.related_ids(C.JAMIE)==[C.JAMIE,C.WATERING,C.LEMON])
	check(C.related_ids(C.WATERING)==[C.WATERING,C.JAMIE] and C.related_ids(C.LEMON)==[C.LEMON,C.JAMIE])
	for id in [C.JAMIE,C.WATERING,C.LEMON]:
		check(C.deck_matches_factions([id],["diks"]) and !C.deck_matches_factions([id],["hots"]))

	# Джейми лечит только в начале раунда, не выше 20.
	var g=Game.new()
	Fixture.round_six(g)
	g.hand=[C.JAMIE]
	check(g.play(0) and g.hp[0]==18 and g.mana[0]==5)
	var jamie=g.units.back()
	check(jamie.power==1 and jamie.life==1)
	g.spawn(0,C.JAMIE)
	g.priority=0
	advance(g)
	check(g.hp==[20,20])
	advance(g)
	check(g.hp[0]==20)
	# Безмолвие отключает лечение.
	g.hp[0]=10
	g.Abilities.silence(g,null,jamie)
	advance(g)
	check(g.hp[0]==11)

	# Полив взрывной: здоровье растёт сразу и держится до конца раунда.
	Fixture.round_six(g)
	g.hand=[C.WATERING]
	var ally=g.group(0)[0]
	var foe=g.group(1)[0]
	var power=ally.power
	var life=ally.life
	check(!g.play(0,foe) and g.play(0,ally))
	check(ally.power==power and ally.life==life+3 and g.priority==0 and g.hand.is_empty() and !g.stack)
	advance(g)
	check(ally.power==power and ally.life==life)

	# Лимон быстрый: идёт в очередь и прогноз совпадает с результатом.
	Fixture.round_six(g)
	g.hand=[C.LEMON]
	ally=g.group(0)[0]
	power=ally.power
	life=ally.life
	check(!g.play(0,g.group(1)[0]) and g.play(0,ally) and ally.power==power)
	var expected=g.forecast()
	resolve(g)
	check(ally.power==power+2 and ally.life==life+2)
	check(expected.units[0].power==ally.power and expected.units[0].life==ally.life)
	advance(g)
	check(ally.power==power and ally.life==life)

	# Цель исчезла до разрешения: эффекта нет.
	Fixture.round_six(g)
	g.hand=[C.LEMON]
	ally=g.group(0)[0]
	power=ally.power
	check(g.play(0,ally))
	g.units=g.units.filter(func(u): return !is_same(u,ally))
	resolve(g)
	check(ally.power==power)
	run.call_deferred()

func run():
	await shown_heal()
	if !failed: print("PASS jamie")
	quit(int(failed))
