extends SceneTree

const Game=preload("res://core/match/match_state.gd")
const C=Game.Catalog
const Fixture=preload("res://tests/fixture.gd")
var failed=false
var table

func check(ok):
	if !ok:
		failed=true
		push_error("Монета Томми ",get_stack())

func fresh():
	var g=Game.new()
	Fixture.round_six(g)
	g.hand=[C.COIN]
	return g

func stats(u):
	return [u.power,u.life]

# Разыгрывает карту и применяет её с заданной стороной. landed=-1 — честный бросок.
func cast(g,unit,choice,landed=-1):
	check(g.play(0,unit,0,choice) and g.confirm_spells(0))
	if landed>=0: g.stack[0].landed=landed
	var entry=g.stack[0]
	check(g.skip_response(1) and g.resolve_next())
	return entry

func rules():
	var g=fresh()
	var ally=g.group(0)[0]
	# Нужны и союзник, и сторона монеты.
	check(!g.play(0,ally) and !g.play(0,ally,0,C.CHICK) and !g.play(0,g.group(1)[0],0,C.DEER) and !g.play(0,null,0,C.DEER))
	check(g.play(0,ally,0,C.DEER) and g.hand==[C.COIN] and g.mana[0]+g.reserve[0]==6)
	# До подтверждения можно сменить и цель, и сторону.
	var other=g.group(0)[1]
	check(!g.retarget(0,[other],C.CHICK) and g.pending[0].choice==C.DEER and is_same(g.pending[0].targets[0],ally))
	check(g.retarget(0,[other],C.BEE) and g.pending[0].choice==C.BEE and is_same(g.pending[0].targets[0],other))
	check(g.cancel_spell(0) and g.mana[0]+g.reserve[0]==8)
	# Медленное: не играется после расстановки атакующих.
	check(g.enter_combat(ally) and !g.play(0,ally,0,C.DEER))

	for side in C.COIN_SIDES:
		for landed in C.COIN_SIDES:
			g=fresh()
			ally=g.group(0)[0]
			var before=stats(ally)
			cast(g,ally,side,landed)
			if side==landed: check(stats(ally)==[before[0]+3,before[1]+2])
			else: check(stats(ally)==[before[0],before[1]-2])
			check(g.hand.is_empty() and g.priority==1)
			while g.turn==6: check(g.pass_turn(g.priority))
			check(stats(ally)==(before if side==landed else [before[0],before[1]-2]))

	# Щит поглощает урон, Стойкость снижает его на 1, раненый погибает.
	g=fresh()
	ally=g.group(0)[0]
	ally.barrier=true
	var life=ally.life
	cast(g,ally,C.DEER,C.BEE)
	check(ally.life==life and !ally.barrier)
	g=fresh()
	ally=g.spawn(0,C.CHICK)
	cast(g,ally,C.DEER,C.BEE)
	check(ally.life==3)
	g=fresh()
	ally=g.group(0)[0]
	ally.life=2
	cast(g,ally,C.DEER,C.BEE)
	check(ally.life==0 and !g.units.any(func(u): return is_same(u,ally)))

	# Союзник исчез: монету не подбрасывают.
	g=fresh()
	ally=g.group(0)[0]
	check(g.play(0,ally,0,C.DEER) and g.confirm_spells(0))
	ally.life=0
	var entry=g.stack[0]
	check(g.skip_response(1) and g.resolve_next() and !entry.has("landed"))

	# Стороны выпадают примерно поровну и не зависят от выбора.
	var guessed=0
	seed(7)
	for i in 2000:
		var toss={"kind":C.COIN,"choice":C.COIN_SIDES[i%2]}
		guessed+=int(g.flip_coin(toss))
		check(g.flip_coin(toss)==(toss.landed==toss.choice))
	check(guessed>900 and guessed<1100)

func forecast():
	var g=fresh()
	var ally=g.group(0)[0]
	var before=stats(ally)
	check(g.play(0,ally,0,C.DEER))
	for step in 2:
		var sim=g.forecast()
		var i=g.units.find_custom(func(u): return is_same(u,ally))
		# Прогноз не угадывает исход и не трогает партию.
		check(stats(sim.units[i])==before and sim.units[i].uncertain)
		check(sim.units.filter(func(u): return u.get("uncertain",false)).size()==1)
		check(!ally.has("uncertain") and !(g.pending+g.stack)[0].has("landed"))
		if step==0: check(g.confirm_spells(0))
	check(g.skip_response(1) and g.resolve_next() and stats(ally)!=before)

func click(p,button=MOUSE_BUTTON_LEFT):
	for down in [true,false]:
		var e=InputEventMouseButton.new()
		e.position=table.to_global(p)
		e.button_index=button
		e.pressed=down
		table._input(e)

func choose(f,option):
	check(f.choice.visible and f.choice.spell and f.busy and f.choice.cards.map(func(c): return c.card_id)==C.COIN_SIDES)
	f.choice.advance(f.choice.arrival())
	f.choice.leave(option)
	f.choice.advance(f.choice.LEAVE_TIME)
	check(!f.choice.visible and !f.busy and f.spells.choosing==null)

func board(f):
	Fixture.board(f)
	f.game.enemy_hand=[]
	f.game.hand[0]=C.COIN
	f.hand[0].setup(C.COIN)
	f.pointer=Vector2(640,400)

func ui():
	table=load("res://table.tscn").instantiate()
	table.menu.library.path="user://test_coin_%d.cfg" % OS.get_process_id()
	table.menu.audio_path=table.menu.library.path+".audio"
	root.add_child(table)
	Fixture.start(table)
	table.set_process_input(false)
	var f=table.field
	var g=f.game
	board(f)
	var ally=g.group(0)[1]
	var energy=g.mana[0]+g.reserve[0]
	await create_timer(.4).timeout
	# Отмена выбора возвращает карту в руку.
	f.spells.select_card(0)
	click(ally.pos)
	choose(f,-1)
	check(!g.pending and g.hand[0]==C.COIN and !f.spells.queue() and !f.spells.holds(0) and g.mana[0]+g.reserve[0]==energy)
	# Выбранная сторона видна в очереди. Соседи на скамейке не расступаются.
	f.spells.select_card(0)
	click(ally.pos)
	var place=f.destination(ally)
	check(f.spells.queue().size()==1 and f.spells.holds(0))
	choose(f,C.DEER)
	check(g.pending.size()==1 and g.pending[0].choice==C.DEER and is_same(g.pending[0].targets[0],ally))
	check(f.spells.shown_kind(g.pending[0])==C.DEER and f.destination(ally)==place)
	# Повторный выбор цели снова спрашивает сторону, отмена оставляет прежнюю.
	var other=g.group(0)[0]
	for option in [-1,C.BEE]:
		f.spells.select_card(0,0)
		click(other.pos)
		choose(f,option)
		check(g.pending[0].choice==(C.DEER if option<0 else C.BEE) and is_same(g.pending[0].targets[0],ally if option<0 else other))

	# Звук у броска один и доигрывает до того, как исход подействует.
	var heard=[]
	f.sounds.played.connect(func(kind): heard.append(kind))
	var length=f.sounds.players.coin_toss.stream.get_length()
	check(length>f.toss.VERDICT and length<f.toss.WON)
	# Характеристики меняются только в момент исхода, у обеих сторон.
	for side in 2:
		for won in [true,false]:
			board(f)
			ally=g.group(side)[1]
			var before=stats(ally)
			var entry={"kind":C.COIN,"index":0,"side":side,"speed":"Медленное","targets":[ally],"choice":C.DEER,"landed":C.DEER if won else C.BEE}
			g.stack=[entry]
			g.phase=g.Phase.RESOLVING
			g.initiator=side
			heard.clear()
			f.continue_exchange()
			var tossed=false
			var early=false
			var hit_early=false
			for i in 400:
				await process_frame
				if f.toss.blocking():
					tossed=true
					if stats(ally)!=before or g.stack.is_empty(): early=true
					if "low_blow" in heard: hit_early=true
					if f.toss.age>f.toss.VERDICT and f.toss.age<f.toss.WINDUP-.25:
						# Монета лежит неподвижно выпавшей стороной вверх.
						check(f.toss.rotation_at(f.toss.age).z.z>.99)
				elif tossed and f.spells.resolving_spell==null: break
			check(tossed and !early and !hit_early and heard==(["coin_toss","buff"] if won else ["coin_toss","low_blow"]))
			check(stats(ally)==([before[0]+3,before[1]+2] if won else [before[0],before[1]-2]))

	# Сдача обрывает бросок.
	board(f)
	ally=g.group(0)[1]
	f.toss.start({"kind":C.COIN,"side":0,"targets":[ally],"speed":"Медленное","choice":C.DEER,"landed":C.BEE},Vector2(640,400),false)
	check(f.toss.blocking())
	f.surrender()
	check(!f.toss.blocking() and !f.toss.view.visible)
	table.queue_free()
	await process_frame

func run():
	rules()
	forecast()
	Engine.time_scale=2
	await ui()
	if !failed: print("PASS coin")
	quit(int(failed))

func _initialize():
	check(C.related_ids(C.COIN)==[C.COIN,C.TOMMY,C.DEER,C.BEE])
	for id in C.COIN_SIDES:
		check(C.related_ids(id)==[id,C.COIN] and !C.collectible(id) and !C.deck_matches_factions([id],["diks"]))
	check(C.deck_matches_factions([C.COIN],["diks"]) and !C.deck_matches_factions([C.COIN],["hots"]))
	run.call_deferred()
