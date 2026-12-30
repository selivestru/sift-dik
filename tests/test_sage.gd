extends SceneTree

const Game=preload("res://core/match/match_state.gd")
const C=Game.Catalog
const Fixture=preload("res://tests/fixture.gd")
const Rows=preload("res://ui/cards/effect_rows.gd")
var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("Сейдж ",get_stack())

func fresh():
	var g=Game.new()
	Fixture.round_six(g)
	g.units=[]
	g.hand=[]
	g.hand_grants=[[],[]]
	g.mana=[10,10]
	return g

func advance(g):
	check(g.pass_turn(g.priority))
	check(g.pass_turn(g.priority))

func stats(u):
	return [u.power,u.life]

# Подтверждённая атака до ударов. Прогноз сверяется с результатом.
func fight(g):
	var expected=g.forecast()
	check(g.confirm_blocks(1))
	if g.phase==Game.Phase.RESPONSE: check(g.skip_response(0))
	var units=g.units.duplicate()
	for pair in g.prepare_combat(): g.hit(pair[0],pair[1])
	for i in units.size(): check(stats(units[i])==stats(expected.units[i]))
	check(g.hp==expected.hp)
	g.finish_combat()

func growth():
	var g=fresh()
	var sage=g.spawn(0,C.SAGE)
	var foe=g.spawn(1,C.SAGE)
	check(stats(sage)==[6,5] and g.Abilities.has_skill(sage,"Ярость"))
	# Подходит и боец с двумя фракциями. ДИК и прямой призыв не подходят, соперник не растёт.
	for step in [[C.MAYA,[7,6]],[C.TRIAD,[8,7]],[C.JAMIE,[8,7]]]:
		g.hand=[step[0]]
		g.mana=[10,10]
		g.priority=0
		check(g.play(0) and stats(sage)==step[1])
	g.spawn(0,C.MAYA)
	check(stats(sage)==[8,7] and stats(foe)==[6,5])
	# Прибавка постоянная. Сама Сейдж при розыгрыше растит только другую Сейдж.
	advance(g)
	check(stats(sage)==[8,7])
	g=fresh()
	sage=g.spawn(0,C.SAGE)
	g.hand=[C.SAGE]
	check(g.play(0) and stats(sage)==[7,6] and stats(g.units.back())==[6,5])
	g.Abilities.silence(g,null,sage)
	g.hand=[C.MAYA]
	g.priority=0
	check(g.play(0) and stats(sage)==[6,5])

func alone():
	var g=fresh()
	var sage=g.spawn(0,C.SAGE)
	var foe=g.spawn(1,C.TRIAD)
	check(g.enter_combat(sage) and g.declare_attack(0))
	check(g.Abilities.has_skill(sage,"Быстрая атака") and Rows.build(sage)[0].text=="Быстрая атака до конца раунда")
	check(g.enter_combat(foe,0))
	# Триада 6/6 погибает до ответного удара, Ярость срабатывает один раз.
	fight(g)
	check(stats(sage)==[7,6] and g.units==[sage])
	advance(g)
	check(!g.Abilities.has_skill(sage,"Быстрая атака") and stats(sage)==[7,6] and sage.effects.size()==1)
	# Вдвоём навыка нет.
	g=fresh()
	sage=g.spawn(0,C.SAGE)
	var other=g.spawn(0,C.MAYA)
	check(g.enter_combat(sage) and g.enter_combat(other) and g.declare_attack(0))
	check(!g.Abilities.has_skill(sage,"Быстрая атака"))
	# Безмолвие снимает уже полученный навык.
	g=fresh()
	sage=g.spawn(0,C.SAGE)
	check(g.enter_combat(sage) and g.declare_attack(0))
	g.Abilities.silence(g,null,sage)
	check(!g.Abilities.has_skill(sage,"Быстрая атака"))

func fury():
	# В защите Ярость тоже работает. Погибшая Сейдж ничего не получает.
	for life in [5,1]:
		var g=fresh()
		var foe=g.spawn(1,C.SAGE)
		foe.life=life
		var maya=g.spawn(0,C.MAYA)
		check(g.enter_combat(maya) and g.declare_attack(0) and g.enter_combat(foe,0))
		fight(g)
		check(!g.units.has(maya))
		check(stats(foe)==([7,4] if life==5 else [6,0]))
	# Щит спас врага: убийства нет.
	var g=fresh()
	var sage=g.spawn(0,C.SAGE)
	var foe=g.spawn(1,C.MAYA)
	foe.barrier=true
	check(g.enter_combat(sage) and g.declare_attack(0) and g.enter_combat(foe,0))
	fight(g)
	check(stats(sage)==[6,3] and foe.life==2)
	# Эфемерный за Щитом гибнет от собственного удара, а не от Сейдж.
	g=fresh()
	sage=g.spawn(0,C.SAGE)
	foe=g.spawn(1,C.GUESTS)
	foe.barrier=true
	check(g.enter_combat(sage) and g.declare_attack(0) and g.enter_combat(foe,0))
	sage.round_granted.clear()
	fight(g)
	check(stats(sage)==[6,4] and foe.life==0)

func barrage():
	# Выживший теряет 3 здоровья и оглушён, своих и мёртвых выбрать нельзя.
	var g=fresh()
	var ally=g.spawn(0,C.MAYA)
	var weak=g.spawn(1,C.JAMIE)
	var triad=g.spawn(1,C.TRIAD)
	g.hand=[C.BARRAGE,C.BARRAGE,C.BARRAGE]
	check(!g.valid_target(ally,g.target_side(C.lookup(C.BARRAGE),0)) and !g.play(0,ally))
	check(g.play(0,triad))
	var expected=g.forecast()
	check(expected.units.map(stats)==[[2,2],[1,1],[6,3]] and expected.units[2].stunned)
	check(g.confirm_spells(0) and g.skip_response(1) and g.resolve_next())
	check(stats(triad)==[6,3] and triad.stunned and !weak.stunned and g.mana[0]+g.reserve[0]==9)
	check(Rows.build(triad).any(func(row): return "Оглушение" in row.skills))
	advance(g)
	check(!triad.stunned and triad.life==3)
	# Погибшего не оглушают.
	g=fresh()
	weak=g.spawn(1,C.JAMIE)
	var shielded=g.spawn(1,C.MAYA)
	shielded.barrier=true
	g.hand=[C.BARRAGE,C.BARRAGE]
	check(g.play(0,weak) and g.confirm_spells(0) and g.skip_response(1) and g.resolve_next())
	check(!g.units.has(weak) and !weak.stunned)
	# Щит гасит урон, но боец выжил, поэтому оглушён.
	g.priority=0
	check(g.play(0,shielded) and g.confirm_spells(0) and g.skip_response(1) and g.resolve_next())
	check(shielded.life==2 and !shielded.barrier and shielded.stunned)
	# Без врагов разыграть нельзя.
	g=fresh()
	g.spawn(0,C.MAYA)
	g.hand=[C.BARRAGE]
	check(!g.can_play(C.lookup(C.BARRAGE)))
	# Быстрым заклинанием можно ответить на атаку: оглушённый выходит из боя.
	g=fresh()
	var attacker=g.spawn(1,C.TRIAD)
	g.round_owner=1
	g.attack_available=true
	g.priority=1
	g.hand=[C.BARRAGE]
	check(g.enter_combat(attacker) and g.declare_attack(1))
	check(g.play(0,attacker) and g.confirm_blocks(0) and g.skip_response(1))
	while g.stack: g.resolve_next()
	check(attacker.stunned and attacker.lane<0 and attacker.life==3 and g.hp[0]==18)

# Удары видны до урона, числа и Оглушение приходят с последним.
func shown():
	var table=load("res://table.tscn").instantiate()
	table.menu.library.path="user://test_sage_%d.cfg" % OS.get_process_id()
	table.menu.audio_path=table.menu.library.path+".audio"
	root.add_child(table)
	Fixture.start(table)
	var f=table.field
	var g=f.game
	g.units=[]
	var foe=g.spawn(1,C.TRIAD)
	var other=g.spawn(1,C.MAYA)
	g.hand[0]=C.BARRAGE
	f.hand[0].setup(C.BARRAGE)
	g.mana=[10,10]
	var heard=[]
	f.sounds.played.connect(func(kind): heard.append(kind))
	check(g.play(0,foe))
	f.confirm()
	var flurry=f.flights.styles.flurry
	var pushed=false
	for i in 600:
		await process_frame
		if flurry.runs and foe.life==6 and flurry.push(foe).length()>1: pushed=true
		if foe.life==3: break
		check(!foe.stunned)
	check(pushed and flurry.runs.size()==1 and foe.stunned and stats(foe)==[6,3])
	check(flurry.push(other)==Vector2.ZERO and heard.count("flurry")==1)
	for i in 300:
		if !flurry.runs and f.spells.resolving_spell==null: break
		await process_frame
	check(flurry.runs.is_empty() and f.spells.resolving_spell==null)
	table.queue_free()
	await process_frame

# Числа меняются на взрыве морды, следующая пара ждёт.
func rage():
	for side in 2:
		var table=load("res://table.tscn").instantiate()
		table.menu.library.path="user://test_sage_%d.cfg" % OS.get_process_id()
		table.menu.audio_path=table.menu.library.path+".audio"
		root.add_child(table)
		Fixture.start(table)
		var f=table.field
		var g=f.game
		g.units=[]
		var sage=g.spawn(side,C.SAGE)
		var prey=g.spawn(1-side,C.MAYA)
		var next=[g.spawn(0,C.TRIAD),g.spawn(1,C.TRIAD)]
		check(g.enter_combat(sage if side==0 else prey) and g.enter_combat(next[0]) and g.declare_attack(0))
		check(g.enter_combat(prey if side==0 else sage,0) and g.enter_combat(next[1],1))
		var heard=[]
		f.sounds.played.connect(func(kind): heard.append(kind))
		check(g.confirm_blocks(1))
		if g.phase==g.Phase.RESPONSE: check(g.skip_response(0))
		f.continue_exchange()
		for i in 300:
			if f.fury.active: break
			await process_frame
		check(f.fury.active.size()==1 and stats(sage)==[7,4])
		if f.fury.active.is_empty(): return
		var rage=f.fury.active[0]
		var shaken=false
		while f.fury.blocking():
			var seen=f.flights.visible_stats(sage,Vector2i(sage.power,sage.life))
			if rage.time<f.fury.SOUND-.03: check(!heard.has("fury"))
			if rage.time<f.fury.HIT-.03: check(seen==Vector2i(6,3))
			if rage.time>f.fury.HIT+.03: check(seen==Vector2i(7,4))
			if f.fury.push(sage).length()>1: shaken=true
			check(f.fury.push(prey)==Vector2.ZERO and next[1].life==6)
			await process_frame
		check(shaken and heard.count("fury")==1 and !heard.has("buff"))
		# Сдача сразу убирает эффект.
		f.surrender()
		check(f.fury.active.is_empty())
		table.queue_free()
		await process_frame

func run():
	growth()
	alone()
	fury()
	barrage()
	await shown()
	await rage()
	if !failed: print("PASS sage")
	quit(int(failed))

func _initialize():
	check(C.related_ids(C.SAGE)==[C.SAGE,C.BARRAGE] and C.related_ids(C.BARRAGE)==[C.BARRAGE,C.SAGE])
	run.call_deferred()
