extends SceneTree

const Fixture=preload("res://tests/fixture.gd")
const C=preload("res://cards/catalog.gd")

var failed=false
var f
var heard=[]

func check(ok):
	if !ok:
		failed=true
		push_error("ephemeral break ",heard," ",get_stack())

func _initialize(): call_deferred("run")

func death_sounds():
	return heard.count("ephemeral_death")

func finished():
	while f.crumble.active(): await process_frame

func run():
	var table=load("res://table.tscn").instantiate()
	table.menu.audio_path="user://test_ephemeral_break_%s.cfg" % OS.get_process_id()
	root.add_child(table)
	table.set_process_input(false)
	Fixture.start(table)
	f=table.field
	f.sounds.played.connect(func(kind): heard.append(kind))
	var crumble=f.crumble
	# Соседние осколки должны вместе покрыть весь портрет.
	crumble.rng.seed=42
	for size in [Vector2(101,120),Vector2(134,140),Vector2(210,140)]:
		var area=0.0
		for cell in crumble.cells(size):
			for i in cell.size(): area+=cell[i-1].cross(cell[i])*.5
		check(is_equal_approx(area,size.x*size.y))
	# Раскол совпадает с ударом в записи, осколки исчезают вместе со звуком.
	check(absf(crumble.DURATION-f.sounds.players.ephemeral_death.stream.get_length())<.05)

	# После удара карта сначала трескается целиком и только потом разлетается.
	var guest=f.game.spawn(0,C.GUESTS)
	guest.lane=0
	await create_timer(.3).timeout
	await f.strike(guest,null)
	check(guest.life==0 and death_sounds()==1)
	var entry=crumble.find(guest)
	check(entry!=null and entry.cells.size()>60 and entry.cracks.size()>120)
	check(entry.cracks.all(func(c): return c.from>=0 and c.to<=1 and c.from<c.to))
	while crumble.holding(guest):
		check(entry.pieces.is_empty())
		await process_frame
	check(entry.pieces.size()>=entry.cells.size() and f.impact_pending())
	# Осколки вместе занимают всю карту, без дыр и наложений.
	var area=0.0
	for piece in entry.pieces:
		for i in range(1,piece.points.size()-1):
			area+=absf((piece.points[i]-piece.points[0]).cross(piece.points[i+1]-piece.points[0]))*.5
	check(absf(area/entry.rect.get_area()-1)<.01)
	await finished()

	# Обычный боец гибнет по-прежнему, прогноз анимацию не запускает.
	heard.clear()
	Fixture.board(f)
	guest=f.game.spawn(0,C.GUESTS)
	f.game.Abilities.on_death(f.game,f.game.group(1)[0])
	f.game.forecast()
	check(!crumble.active() and death_sounds()==0)

	# Убитый заклинанием уже ушёл из модели, но карта ещё трескается на своём месте.
	f.game.Abilities.damage(guest,2,f.game)
	f.game.Abilities.on_death(f.game,guest)
	f.game.units=f.game.units.filter(func(u): return !is_same(u,guest))
	var place=guest.pos
	await create_timer(.3).timeout
	check(crumble.holding(guest) and guest.pos==place)
	await finished()
	check(death_sounds()==1)
	heard.clear()
	f.game.spawn(0,C.GUESTS)

	# В конце раунда двое гибнут вместе: звук один, карты с прежним здоровьем.
	f.game.spawn(1,C.GUESTS_ALT)
	var snapshot=f.RoundIntro.new(f.game)
	f.game.Abilities.expire_ephemeral(f.game)
	f.start_intro(snapshot)
	check(crumble.entries.size()==2 and crumble.entries.all(func(e): return e.unit.life==1))
	await finished()
	check(death_sounds()==1)

	# Раскол звучит и у Триады, и при гибели от вшей. У вшей перед ним слышен удар.
	var shatter=f.RoundIntro.Shatter
	check(is_equal_approx(shatter.SPLIT,crumble.SPLIT) and is_equal_approx(shatter.CRUMBLE,crumble.CRUMBLE))
	check(shatter.DURATION<=f.sounds.players.ephemeral_death.stream.get_length())
	for own in [true,false]:
		Fixture.board(f)
		var doomed=f.game.spawn(0,C.TRIAD if own else C.MAYA)
		if own: doomed.countdown=1
		else:
			doomed.life=1
			doomed.delayed.append({"turns":1,"damage":2,"card":C.LICE})
		f.round_hits.clear()
		snapshot=f.RoundIntro.new(f.game)
		f.game.Abilities.advance_countdowns(f.game)
		check(doomed.life<=0)
		heard.clear()
		f.start_intro(snapshot)
		while !f.intro.landed:
			check(heard.is_empty())
			await process_frame
		check(heard==(["ephemeral_death"] if own else ["unit","ephemeral_death"]))

	# Новая партия не наследует осколки.
	crumble.start(f.game.units[0])
	Fixture.board(f)
	check(!crumble.active())
	DirAccess.remove_absolute(table.menu.audio_path)
	if !failed: print("PASS ephemeral_break")
	quit(int(failed))
