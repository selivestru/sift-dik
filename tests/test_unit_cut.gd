extends SceneTree

const Fixture=preload("res://tests/fixture.gd")
const C=preload("res://cards/catalog.gd")
var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("unit cut ",get_stack())

func _initialize(): call_deferred("run")

func run():
	var table=load("res://table.tscn").instantiate()
	table.menu.audio_path="user://test_unit_cut_%s.cfg" % OS.get_process_id()
	root.add_child(table)
	Fixture.start(table)
	table.set_process_input(false)
	var f=table.field
	f.auto_pass=false
	Engine.time_scale=2
	# Лишний эфемерный гость раскалывается своей анимацией, гостя под Безмолвием рассекает на месте.
	for side in 2:
		for silenced in [false,true]:
			Fixture.board(f)
			f.busy=true
			var g=f.game
			g.units.clear()
			g.round_owner=side
			g.priority=side
			var tommy=g.spawn(side,C.TOMMY)
			for i in 5: g.spawn(side,C.DEREK)
			check(g.enter_combat(tommy) and g.declare_attack(side))
			var guests=g.group(side,true).slice(1)
			for guest in guests:
				if silenced: g.Abilities.silence(g,null,guest)
				guest.power=0
			while f.entrance.blocking(): await process_frame
			for i in 30: await process_frame
			var places=guests.map(func(u): return u.pos)
			check(g.confirm_blocks(1-side))
			f.continue_exchange()
			for i in 600:
				await process_frame
				if g.units.size()==6: break
			var cut=f.unit_cut.active.duplicate()
			check(cut.size()==(2 if silenced else 0) and f.crumble.entries.size()==(0 if silenced else 2))
			check(f.hand_burn.active.is_empty())
			# Пока эффект идёт, ряд стоит на месте, а бой не закончен.
			while f.crumble.blocking() or f.unit_cut.blocking():
				check(f.busy and g.phase==g.Phase.STRIKES and tommy.lane==0)
				for i in cut.size(): check(cut[i].pos.distance_to(places[i])<1)
				await process_frame
			for i in 5: await process_frame
			check(g.phase==g.Phase.ACTION and g.units.size()==6 and tommy.lane==-1)
			check(cut.all(func(e): return e.halves.is_empty()))
			for i in 120: await process_frame
			check(f.unit_cut.active.is_empty() and f.unit_cut.get_child_count()==1)

	# Новая партия не наследует эффект.
	f.unit_cut.start(f.game.units[0])
	Fixture.board(f)
	await process_frame
	check(f.unit_cut.active.is_empty() and f.unit_cut.get_child_count()==1)
	DirAccess.remove_absolute(table.menu.audio_path)
	if !failed: print("PASS unit_cut")
	quit(int(failed))
