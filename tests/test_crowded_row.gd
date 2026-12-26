extends SceneTree

const Fixture=preload("res://tests/fixture.gd")
const C=preload("res://cards/catalog.gd")
var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("crowded row ",get_stack())

func _initialize(): call_deferred("run")

func run():
	var table=load("res://table.tscn").instantiate()
	table.menu.audio_path="user://test_crowded_row_%s.cfg" % OS.get_process_id()
	root.add_child(table)
	Fixture.start(table)
	table.set_process_input(false)
	var f=table.field
	f.auto_pass=false
	Engine.time_scale=4
	# Второй набор — будущая карта, которая зовёт трёх бойцов: двух обычных и эфемерного.
	for called in [[],[C.DEREK,C.GUESTS,C.MAYA]]:
		for side in 2:
			for attackers in [5,6]:
				Fixture.board(f)
				f.busy=true
				var g=f.game
				g.units.clear()
				g.round_owner=side
				g.priority=side
				var row=[g.spawn(side,C.DEREK if called else C.TOMMY)]
				for i in attackers-1: row.append(g.spawn(side,C.DEREK))
				for u in row: check(g.enter_combat(u))
				for i in 30: await process_frame
				var fallen=[]
				g.perished.connect(func(u): fallen.append(u))
				check(g.declare_attack(side))
				if called: g.summon_attackers(row[0],called)
				# В модели лишних гостей нет, на экране они есть.
				check(g.units.size()==6 and g.combat_width==6 and f.crowd.entries.size()==attackers-6+(called.size() if called else 2))
				var ghosts=f.crowd.entries.map(func(e): return e.unit)
				check(f.crowd.blocking() and ghosts.map(func(u): return u.card_id)==(called if called else [C.GUESTS,C.GUESTS_ALT]).slice(6-attackers))
				var cracked=[]
				var cut=[]
				var places=[]
				while f.entrance.blocking() or f.crowd.blocking():
					await process_frame
					for u in ghosts:
						if f.crumble.find(u)!=null and u not in cracked: cracked.append(u)
						if f.unit_cut.active.any(func(e): return is_same(e.unit,u)) and u not in cut: cut.append(u)
					places=ghosts.map(func(u): return u.pos.x)
				# Каждый исчезает своей анимацией и над своей картой ряда.
				check(cracked==ghosts.filter(func(u): return g.Abilities.has_skill(u,"Эфемерность")))
				check(cut==ghosts.filter(func(u): return !g.Abilities.has_skill(u,"Эфемерность")))
				for i in places.size(): check(absf(places[i]-f.lane_x(6-places.size()+i))<1)
				check(await f.await_entrance())
				check(!f.entrance.blocking() and !f.crowd.blocking() and fallen.is_empty())
				for i in 60: await process_frame
				check(f.crowd.entries.is_empty())
				# Ряд вернулся на прежние места.
				for u in g.group(side,true): check(u.pos.distance_to(f.destination(u))<1)
				check(g.units.size()==6 and !g.units.any(func(u): return ghosts.any(func(v): return is_same(u,v))))

	# Больше шести лишних: волнами, без наложения и не дольше четырёх секунд.
	for count in [7,12,14,42]:
		Fixture.board(f)
		f.busy=true
		var g=f.game
		g.units.clear()
		var row=[]
		for i in 6: row.append(g.spawn(0,C.DEREK))
		for u in row: check(g.enter_combat(u))
		for i in 30: await process_frame
		check(g.declare_attack(0))
		for i in count: g.summon_attackers(row[i%6],[C.GUESTS if i%2 else C.MAYA])
		check(f.crowd.entries.size()==count and g.units.size()==6)
		var crowd=f.crowd
		var seconds=0.0
		var highest=0
		while crowd.blocking():
			await process_frame
			seconds+=root.get_process_delta_time()
			# На каждом месте видна не больше чем одна целая карта.
			var taken=[]
			for e in crowd.entries:
				var falling=!e.hit and e.age-e.delay>=crowd.APPEAR
				if falling or f.crumble.holding(e.unit) or f.unit_cut.active.any(func(c): return is_same(c.unit,e.unit) and c.age<f.unit_cut.CUT+f.unit_cut.BURN):
					taken.append(crowd.slot(e))
			taken.sort()
			for i in range(1,taken.size()): check(taken[i]!=taken[i-1])
			highest=maxi(highest,taken.size())
			if failed: break
		check(highest>1 and seconds<=crowd.LONGEST+.15)
		for i in 60: await process_frame
		check(crowd.entries.is_empty())

	# Сдача посреди эффекта прекращает ожидание.
	Fixture.board(f)
	f.busy=true
	f.game.units.clear()
	for id in [C.TOMMY,C.DEREK,C.DEREK,C.DEREK,C.DEREK,C.DEREK]: f.game.enter_combat(f.game.spawn(0,id))
	check(f.game.declare_attack(0))
	var result=[]
	var wait=func(): result.append(await f.await_entrance())
	wait.call()
	while !f.crumble.active() and !f.unit_cut.active: await process_frame
	f.surrender()
	for i in 3: await process_frame
	check(result==[false] and f.crowd.entries.is_empty())
	DirAccess.remove_absolute(table.menu.audio_path)
	if !failed: print("PASS crowded_row")
	quit(int(failed))
