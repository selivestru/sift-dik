extends SceneTree

const Fixture=preload("res://tests/fixture.gd")
const C=preload("res://cards/catalog.gd")
const OWN="draw_player"
const FOE="draw_opponent"

var failed=false
var f
var heard=[]

func check(ok):
	if !ok:
		failed=true
		push_error("card sounds ",heard," ",get_stack())

func _initialize(): call_deferred("run")

func until(done):
	for i in 600:
		if done.call(): return
		await process_frame
	check(false)

func wait_stage(stage):
	await until(func(): return f.mulligan.stage==stage)

func board():
	Fixture.board(f)
	f.pointer=Vector2(-500,-500)
	await create_timer(.4).timeout
	heard.clear()

func new_round():
	f.game.pass_turn(f.game.priority)
	f.pass_side(f.game.priority)
	await until(func(): return f.intro==null)

func opening():
	var screen=f.mulligan
	heard.clear()
	f.reset()
	# Первая карта вылетает сразу, остальные по очереди.
	check(heard==[OWN])
	await wait_stage(screen.Stage.CHOOSE)
	check(heard==[OWN,OWN,OWN,OWN])
	screen.toggle(1)
	screen.toggle(3)
	screen.confirm()
	await wait_stage(screen.Stage.DRAW)
	check(heard.size()==4)
	await wait_stage(screen.Stage.HOLD)
	check(heard.size()==6)
	# Первый раунд: сначала добирает соперник, затем игрок.
	await until(func(): return !screen.visible and f.intro==null)
	check(heard.slice(4)==[OWN,OWN,FOE,OWN])

func rounds():
	await board()
	await new_round()
	check(heard==[FOE,OWN])
	# Лишняя карта тоже выходит из колоды.
	await board()
	for side in 2:
		var cards=f.game.enemy_hand if side else f.game.hand
		while cards.size()<f.game.MAX_HAND: f.game.add_to_hand(side,C.SNOW,"draw")
	await new_round()
	check(heard==[FOE,OWN])

func fetching():
	for side in 2:
		var sound=FOE if side else OWN
		for place in [0,1]:
			# Есть место для обеих карт, затем только для одной: вторая сгорает.
			await board()
			var cards=f.game.enemy_hand if side else f.game.hand
			if place:
				while cards.size()<f.game.MAX_HAND-1: f.game.add_to_hand(side,C.SNOW,"draw")
			var spell={"side":side,"kind":C.BEING_A_DIK,"speed":"Медленное"}
			for kind in [C.TREMOLO,C.DEREK]: f.game.draw_card(side,kind,spell)
			check(heard.is_empty() and f.hand_burn.active.size()==place)
			await until(func(): return heard.size()==1)
			await create_timer(.2).timeout
			check(heard==[sound])
			await until(func(): return !f.flights.fetches and !f.hand_burn.active)
			check(heard==[sound,sound])
		# Созданная карта появляется на поле, а не из колоды.
		await board()
		f.game.create_card(side,C.SECRETS,f.game.group(side)[0])
		await until(func(): return !f.flights.fetches)
		check(heard.is_empty())
	# Майя вытягивает Дерека.
	await board()
	check(f.game.play(f.game.hand.find(C.MAYA)))
	await until(func(): return !f.flights.fetches)
	check(heard==[OWN])

func grabbing():
	await board()
	var enemies=f.game.group(1)
	var attackers=f.game.group(0)
	var hook=f.game.spawn(0,C.NEUTRAL)
	check(f.game.enter_combat(hook) and f.game.can_challenge(hook))
	f.fight_slot=hook.lane
	f.pointer=f.FOE_FIGHT.get_center()
	f.place(enemies[0])
	check(enemies[0].forced and heard==["card_grab"])
	# Возврат врага и неудачная попытка не звучат.
	f.pointer=f.FOE_BENCH.get_center()
	f.place(enemies[0])
	check(!enemies[0].forced and heard.size()==1)
	check(f.game.return_to_bench(hook) and f.game.enter_combat(attackers[1]))
	f.fight_slot=attackers[1].lane
	f.pointer=f.FOE_FIGHT.get_center()
	f.place(enemies[1])
	check(!enemies[1].forced and heard.size()==1)
	# Уязвимого врага захватывает и обычный боец.
	enemies[1].granted=["Уязвимость"]
	f.place(enemies[1])
	check(enemies[1].forced and heard==["card_grab","card_grab"])
	f.fight_slot=-1
	# Соперник захватывает бойцов при своей атаке.
	await board()
	var row=[f.game.spawn(1,C.NEUTRAL),f.game.spawn(1,C.NEUTRAL)]
	var prey=f.game.group(0)
	f.game.round_owner=1
	f.game.priority=1
	f.game.attack_available=true
	for i in 2: check(f.game.enter_combat(row[i]) and f.game.challenge(row[i],prey[i]))
	await f.animate_opponent_formation(row)
	check(heard==["card_grab","card_grab"])

# Пополнение резерва звучит один раз на каждого бойца, даже если резерв полон.
func attuning():
	for side in 2:
		for before in [0,3]:
			await board()
			f.game.reserve[side]=before
			f.game.spawn(side,C.JOSY)
			check(heard.is_empty())
			await until(func(): return !f.flights.active)
			check(heard==["attune"])
	await board()
	for i in 2: f.game.spawn(0,C.JOSY)
	await until(func(): return !f.flights.active)
	check(heard==["attune","attune"])

# Щелчок один на все счётчики. На нуле его заменяют гибель или урон.
func counting():
	for side in 2:
		await board()
		for i in 2: f.game.spawn(side,C.TRIAD)
		await new_round()
		check(heard==[FOE,OWN,"countdown"])
		await board()
		f.game.spawn(side,C.TRIAD).countdown=1
		await new_round()
		check(heard==[FOE,OWN,"ephemeral_death"])
		await board()
		var target=f.game.group(side)[0]
		target.life=9
		f.game.Abilities.delay(f.game,f.game.group(1-side)[0],target,C.LICE)
		await until(func(): return !f.flights.active)
		await new_round()
		check(heard==[FOE,OWN,"countdown"])
		heard.clear()
		await new_round()
		check(heard==[FOE,OWN,"unit"])
	# Один счётчик дошёл до нуля, другой ещё идёт.
	await board()
	f.game.spawn(0,C.TRIAD).countdown=1
	f.game.spawn(1,C.TRIAD)
	await new_round()
	check(heard==[FOE,OWN,"ephemeral_death","countdown"])

func mouse(point,pressed=null):
	var e
	if pressed==null: e=InputEventMouseMotion.new()
	else:
		e=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=pressed
	e.position=f.to_global(point)
	f.handle(e)

# Берёт карту из руки мышью и отпускает в указанной точке.
func drag_card(kind,drop):
	var index=f.game.hand.find(kind)
	await create_timer(.6).timeout
	f.pointer=Vector2(f.hand_x(index,false),f.area.end.y-20)
	f.update_focus()
	f.hover=index
	mouse(f.pointer,true)
	mouse(drop)
	mouse(drop,false)

# Взятие из руки, розыгрыш и приземление. Возвращённая в руку карта не разыгрывается.
func playing():
	await board()
	await drag_card(C.LILY,Vector2(640,f.area.end.y-20))
	check(heard==["hand_grab"])
	heard.clear()
	await drag_card(C.LILY,f.DROP_ZONE.get_center())
	check(heard==["hand_grab","card_play"])
	await until(func(): return !f.deployment.active())
	check(heard==["hand_grab","card_play","unit_land"])
	# Заклинание звучит короче бойца.
	await board()
	await drag_card(C.SNOW,f.DROP_ZONE.get_center())
	check(heard==["hand_grab","spell_play"])
	f.spells.clear_selection()
	# Боец соперника без перелёта карты только приземляется.
	await board()
	f.game.priority=1
	f.game.enemy_hand[0]=C.LILY
	f.enemy_summon_round=-1
	f.opponent_action()
	check(heard==["unit_land"])

func run():
	Engine.time_scale=4
	var table=load("res://table.tscn").instantiate()
	root.add_child(table)
	table.set_process_input(false)
	Fixture.start(table)
	f=table.field
	f.sounds.played.connect(func(kind): heard.append(kind))
	await opening()
	await rounds()
	await fetching()
	await grabbing()
	await attuning()
	await counting()
	await playing()
	if !failed: print("PASS card_sounds")
	quit(int(failed))
