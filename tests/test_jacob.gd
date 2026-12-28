extends SceneTree

const Game=preload("res://core/match/match_state.gd")
const C=Game.Catalog
const Fixture=preload("res://tests/fixture.gd")
var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("Джейкоб ",get_stack())

# Раунд 6, указанная сторона атакует. Первые count бойцов из списка в бою, остальные на скамейке.
func line(ids,count=ids.size(),side=0,g=Game.new()):
	Fixture.round_six(g)
	g.units=[]
	g.enemy_hand=[]
	g.hand=[C.DEFEND]
	g.round_owner=side
	g.priority=side
	var row=[]
	for id in ids: row.append(g.spawn(side,id))
	for i in count: check(g.enter_combat(row[i]))
	return [g,row]

func lanes(row): return row.map(func(u): return u.lane)

func order(g,side): return g.group(side).map(func(u): return u.card_id)

func fighter():
	for side in 2:
		var made=line([C.JACOB,C.MAYA,C.NICK],3,side)
		var g=made[0]
		var row=made[1]
		check(row[0].barrier and !row[1].barrier)
		check(g.declare_attack(side) and lanes(row)==[0,1,2] and row[1].barrier and !row[2].barrier)
		check(row[1].effects[0].source==C.JACOB and row[1].effects[0].temporary)
	# Свой Щит поглощает один удар и сам не возвращается.
	var g=line([C.JACOB,C.JACOB],0)[0]
	var hurt=g.units[0]
	var whole=g.units[1]
	check(g.Abilities.damage(hurt,2,g)==0 and !hurt.barrier and g.Abilities.damage(hurt,2,g)==2 and hurt.life==2)
	check(whole.barrier and g.pass_turn(0) and g.pass_turn(1) and !whole.barrier and !hurt.barrier)
	# Безмолвие снимает Щит и отключает Поддержку.
	var made=line([C.JACOB,C.MAYA])
	g=made[0]
	g.Abilities.silence(g,null,made[1][0])
	check(!made[1][0].barrier and g.declare_attack(0) and !made[1][1].barrier)

func swapping():
	# Оба на скамейке: меняется порядок. Своего и врага вместе выбрать нельзя.
	var made=line([C.MAYA,C.NICK,C.JOSY],0)
	var g=made[0]
	var row=made[1]
	var foe=g.spawn(1,C.DEREK)
	check(!g.play(0,[row[0]]) and !g.play(0,[row[0],row[0]]) and !g.play(0,[row[0],foe]))
	check(g.play(0,[row[0],row[2]]) and order(g,0)==[C.JOSY,C.NICK,C.MAYA])
	check(row[0].barrier and !row[1].barrier and row[2].barrier and g.priority==0 and g.mana[0]+g.reserve[0]==4)
	# Одного союзника мало.
	made=line([C.MAYA],0)
	check(!made[0].can_play(C.lookup(C.DEFEND),0))
	# До подтверждения: вызванный враг остаётся на позиции.
	made=line([C.NEUTRAL,C.MAYA])
	g=made[0]
	row=made[1]
	foe=g.spawn(1,C.TOMMY)
	check(g.challenge(row[0],foe) and g.play(0,row.duplicate()))
	check(lanes(row)==[1,0] and foe.lane==0 and foe.forced)
	var expected=g.forecast()
	check(g.declare_attack(0) and g.confirm_blocks(1))
	for pair in g.prepare_combat(): g.hit(pair[0],pair[1])
	check(row[1].life==2 and !row[1].barrier and foe.life==2 and expected.hp==g.hp)
	for i in g.units.size(): check(expected.units[i].life==g.units[i].life)
	g.finish_combat()
	check(order(g,0)==[C.MAYA,C.NEUTRAL])
	# После подтверждения атакующего подменяет боец со скамейки, его «Атака» не срабатывает.
	made=line([C.MAYA,C.NICK,C.LILY],2)
	g=made[0]
	row=made[1]
	foe=g.spawn(1,C.DEREK)
	check(g.declare_attack(0) and g.enter_combat(foe,0) and g.confirm_blocks(1) and g.priority==0)
	check(g.play(0,[row[0],row[2]]) and lanes(row)==[-1,1,0] and row[2].power==2 and foe.lane==0)
	check(g.priority==0 and g.skip_response(0) and g.priority==1)

# Защитника подменяют вместе с принудительным блоком.
func defending():
	var g=Game.new()
	Fixture.round_six(g)
	g.units=[]
	g.enemy_hand=[]
	g.hand=[C.DEFEND]
	g.round_owner=1
	g.priority=1
	var enemy=g.spawn(1,C.NEUTRAL)
	var called=g.spawn(0,C.MAYA)
	var fresh=g.spawn(0,C.DEREK)
	check(g.enter_combat(enemy) and g.challenge(enemy,called) and g.declare_attack(1))
	check(g.play(0,[called,fresh]) and called.lane==-1 and !called.forced and fresh.lane==0 and fresh.forced)
	check(!g.return_to_bench(fresh))
	# Оглушённый со скамейки в бой не входит, Щит получают оба.
	g.hand=[C.DEFEND]
	g.reserve[0]=5
	called.stunned=true
	called.barrier=false
	check(g.play(0,[called,fresh]) and called.lane==-1 and fresh.lane==0 and called.barrier and fresh.barrier)

# Лишними после боя остаются гости, даже если гостя поменяли со своим бойцом.
func overflow():
	var made=line([C.TOMMY,C.MAYA,C.MAYA,C.MAYA,C.MAYA,C.MAYA],1)
	var g=made[0]
	check(g.declare_attack(0) and g.units.size()==8)
	var guest=g.units[7]
	check(g.confirm_blocks(1))
	g.swap_places(guest,made[1][1])
	check(guest.lane==-1 and made[1][1].lane==2 and g.units.size()==8)
	for pair in g.prepare_combat(): g.hit(pair[0],pair[1])
	g.finish_combat()
	check(g.units.size()==6 and made[1].all(func(u): return g.units.any(func(v): return is_same(u,v))))

func shown():
	var table=load("res://table.tscn").instantiate()
	table.menu.library.path="user://test_jacob_%d.cfg" % OS.get_process_id()
	table.menu.audio_path=table.menu.library.path+".audio"
	root.add_child(table)
	Fixture.start(table)
	table.set_process_input(false)
	var f=table.field
	f.auto_pass=false
	# Потраченный Щит не остаётся значком навыка.
	var jacob=f.game.spawn(0,C.JACOB)
	check(f.skill_icons(jacob)==["Щит"])
	jacob.barrier=false
	check(f.skill_icons(jacob).is_empty())
	# В бою, на скамейке и между ними.
	for pair in [[0,1],[2,3],[0,2]]:
		f.clear_board()
		var made=line([C.JACOB,C.MAYA,C.NICK,C.JOSY],2,0,f.game)
		var g=made[0]
		var row=made[1]
		g.hand=[]
		f.hand.clear()
		g.add_to_hand(0,C.DEFEND,"draw")
		for i in 60: await process_frame
		var a=row[pair[0]]
		var b=row[pair[1]]
		var before=[a.pos,b.pos]
		f.spells.select_card(0)
		f.spells.targets.append_array([a,b])
		f.spells.complete()
		while !f.places.blocking(): await process_frame
		await process_frame
		# Карты не прыгают на новые места, а начинают со старых.
		check(a.pos.distance_to(before[0])<2 and b.pos.distance_to(before[1])<2 and f.busy)
		while f.places.blocking():
			check(f.busy)
			await process_frame
		while f.busy: await process_frame
		for i in 30: await process_frame
		check(a.pos.distance_to(before[1])<2 and b.pos.distance_to(before[0])<2)
		check(is_equal_approx(a.wide,1.0 if a.lane>=0 else 0.0) or absf(a.wide-(1.0 if a.lane>=0 else 0.0))<.01)
	f.places.add(f.game.units[0],f.game.units[1])
	f.clear_board()
	check(!f.places.blocking())
	f.game.units.clear()
	table.queue_free()
	await process_frame

func _initialize(): call_deferred("run")

func run():
	check(C.related_ids(C.JACOB)==[C.JACOB,C.DEFEND] and C.related_ids(C.DEFEND)==[C.DEFEND,C.JACOB])
	fighter()
	swapping()
	defending()
	overflow()
	await shown()
	if !failed: print("PASS jacob")
	quit(int(failed))
