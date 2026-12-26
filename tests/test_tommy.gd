extends SceneTree

const Fixture=preload("res://tests/fixture.gd")
const Game=preload("res://core/match/match_state.gd")
const AI=preload("res://core/match/opponent.gd")
const RoundIntro=preload("res://animations/round_intro.gd")
const C=Game.Catalog
var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("Томми ",get_stack())

# Раунд 6 с пустым полем, атакует указанная сторона.
func fresh(side=0):
	var g=Game.new()
	Fixture.round_six(g)
	g.units=[]
	g.hand=[]
	g.enemy_hand=[]
	g.round_owner=side
	g.priority=side
	return g

func alive(g,unit):
	return g.units.any(func(u): return is_same(u,unit))

func fight(g):
	for pair in g.prepare_combat(): g.hit(pair[0],pair[1])

func _initialize(): call_deferred("run")

func cards():
	var data=C.lookup(C.TOMMY)
	check(data.energy==5 and data.attack==3 and data.health==4 and data.rarity=="Легендарная" and data.factions==["diks"])
	check(C.related_ids(C.TOMMY)==[C.TOMMY,C.GUESTS,C.GUESTS_ALT,C.JAW_PUNCH] and C.related_ids(C.JAW_PUNCH)==[C.JAW_PUNCH,C.TOMMY])
	for id in [C.GUESTS,C.GUESTS_ALT]:
		var guest=C.lookup(id)
		check(guest.energy==1 and guest.attack==1 and guest.health==1 and guest.keywords==["Эфемерность"])
		check(id not in C.collection_ids() and !C.deck_matches_factions([id],["diks"]))
		check(C.related_ids(id)==[id,C.TOMMY])
	check(C.lookup(C.GUESTS).art!=C.lookup(C.GUESTS_ALT).art)

func summon():
	for side in 2:
		var g=fresh(side)
		var tommy=g.spawn(side,C.TOMMY)
		var lily=g.spawn(side,C.LILY)
		check(g.units.size()==2)
		check(g.enter_combat(tommy) and g.enter_combat(lily))
		# Прогноз учитывает гостей ещё до подтверждения и не трогает партию.
		var expected=g.forecast()
		check(g.units.size()==2 and g.hp[1-side]-expected.hp[1-side]==3+3+1+1)
		check(g.declare_attack(side))
		check(g.group(side,true).map(func(u): return [u.card_id,u.lane])==[[C.TOMMY,0],[C.LILY,1],[C.GUESTS,2],[C.GUESTS_ALT,3]])
		check(g.combat_width==4)
		check(g.confirm_blocks(1-side))
		fight(g)
		check(g.hp==expected.hp)
		g.finish_combat()
		check(g.units.size()==2 and alive(g,tommy) and alive(g,lily))

	# В бою шесть мест: выходит столько гостей, сколько свободно. Бойцы на скамейке не мешают.
	for side in 2:
		for attackers in range(1,7):
			for bench in 7-attackers:
				var g=fresh(side)
				var row=[g.spawn(side,C.TOMMY)]
				for i in attackers-1: row.append(g.spawn(side,C.DEREK))
				for i in bench: g.spawn(side,C.DEREK)
				for u in row: check(g.enter_combat(u))
				check(g.declare_attack(side))
				var guests=mini(2,6-attackers)
				check(g.group(side,true).slice(attackers).map(func(u): return u.card_id)==[C.GUESTS,C.GUESTS_ALT].slice(0,guests))
				check(g.combat_width==attackers+guests and g.group(side).size()==bench)
				# Гости погибают от удара, остальные помещаются на скамейку.
				check(g.confirm_blocks(1-side))
				var expected=g.forecast()
				fight(g)
				check(g.hp==expected.hp)
				g.finish_combat()
				check(g.units.size()==attackers+bench)

	overflow()

	# Без Томми в атаке гостей нет.
	var g=fresh()
	g.spawn(0,C.TOMMY)
	check(g.enter_combat(g.spawn(0,C.LILY)) and g.declare_attack(0) and g.units.size()==2)

# Если гости пережили бой, лишние удаляются без гибели. Томми и скамейка остаются.
func overflow():
	for stunned in [false,true]:
		var g=fresh()
		var tommy=g.spawn(0,C.TOMMY)
		var bench=[]
		for i in 4: bench.append(g.spawn(0,C.DEREK))
		check(g.enter_combat(tommy) and g.declare_attack(0) and g.units.size()==7)
		var guests=g.group(0,true).slice(1)
		var fallen=[]
		g.perished.connect(func(u): fallen.append(u))
		for guest in guests:
			if stunned: g.Abilities.stun(g,null,guest)
			else: guest.power=0
		check(g.confirm_blocks(1))
		fight(g)
		g.finish_combat()
		check(g.units.size()==6 and alive(g,tommy) and bench.all(func(u): return alive(g,u)))
		check(alive(g,guests[0]) and !alive(g,guests[1]) and fallen.is_empty())
		check(g.units.all(func(u): return u.lane==-1))

func brash():
	var g=fresh()
	var tommy=g.spawn(0,C.TOMMY)
	var weak=g.spawn(1,C.MAYA)
	var wounded=g.spawn(1,C.DEREK)
	wounded.life=2
	var strong=g.spawn(1,C.DEREK)
	check(g.enter_combat(tommy) and g.declare_attack(0))
	check(!g.enter_combat(weak,0) and !g.enter_combat(wounded,0) and g.enter_combat(strong,0))
	# Гостей может блокировать любой, но поменяться с ним местами нельзя.
	check(g.enter_combat(weak,1) and !g.enter_combat(weak,0) and !g.enter_combat(strong,1))

	# Принудительный блок здоровье не проверяет.
	g=fresh()
	tommy=g.spawn(0,C.TOMMY)
	weak=g.spawn(1,C.MAYA)
	weak.granted.append("Уязвимость")
	check(g.enter_combat(tommy) and g.challenge(tommy,weak) and g.declare_attack(0) and weak.lane==0)

	# Соперник бережёт подходящего защитника для Томми.
	g=fresh()
	var lily=g.spawn(0,C.DEREK)
	tommy=g.spawn(0,C.TOMMY)
	strong=g.spawn(1,C.DEREK)
	weak=g.spawn(1,C.MAYA)
	check(g.enter_combat(lily) and g.enter_combat(tommy) and g.declare_attack(0))
	AI.block(g)
	check(strong.lane==1 and weak.lane==0)

	# Единственная Лили с 3 здоровья подходит для обеих позиций.
	# Другой защитник может закрыть только одного из двух атакующих.
	for tommy_first in [true,false]:
		g=fresh()
		tommy=g.spawn(0,C.TOMMY)
		lily=g.spawn(0,C.LILY)
		var flexible=g.spawn(1,C.LILY)
		var specialist=g.spawn(1,C.DEREK if tommy_first else C.LILY)
		if !tommy_first: specialist.life=2
		check(g.enter_combat(tommy if tommy_first else lily))
		check(g.enter_combat(lily if tommy_first else tommy) and g.declare_attack(0))
		AI.block(g)
		check(specialist.lane==0 and flexible.lane==1)

func ephemeral():
	# Гость погибает от своего удара даже под Щитом, блокирующий получает урон.
	var g=fresh()
	var guest=g.spawn(0,C.GUESTS)
	guest.barrier=true
	var wall=g.spawn(1,C.DEREK)
	check(g.enter_combat(guest) and g.declare_attack(0) and g.enter_combat(wall,0))
	check(g.confirm_blocks(1) and g.skip_response(0))
	var expected=g.forecast()
	fight(g)
	check(guest.life==0 and wall.life==2 and expected.units[0].life==0 and expected.units[1].life==2)

	# При нулевой атаке удара нет. Эфемерность ждёт конца раунда.
	g=fresh()
	guest=g.spawn(0,C.GUESTS)
	guest.power=0
	check(g.enter_combat(guest) and g.declare_attack(0) and g.confirm_blocks(1))
	expected=g.forecast()
	fight(g)
	g.finish_combat()
	check(alive(g,guest) and guest.life==1 and expected.units[0].life==1 and expected.hp==g.hp)
	check(g.pass_turn(1) and g.pass_turn(0) and !alive(g,guest))

	# Нулевая атака не отменяет встречный удар защитника.
	g=fresh()
	guest=g.spawn(0,C.GUESTS)
	guest.power=0
	guest.barrier=true
	wall=g.spawn(1,C.DEREK)
	check(g.enter_combat(guest) and g.declare_attack(0) and g.enter_combat(wall,0))
	check(g.confirm_blocks(1) and g.skip_response(0))
	fight(g)
	check(!guest.barrier and guest.life==1 and wall.life==3)

	# В защите — тоже после удара. Реакция на гибель одна.
	g=fresh(1)
	guest=g.spawn(0,C.GUESTS)
	guest.life=5
	var nick=g.spawn(0,C.NICK)
	nick.granted.append("Эфемерность")
	var foe=g.spawn(1,C.DEREK)
	var other=g.spawn(1,C.DEREK)
	check(g.enter_combat(foe) and g.enter_combat(other) and g.declare_attack(1))
	check(g.enter_combat(guest,0) and g.enter_combat(nick,1) and g.confirm_blocks(0) and g.skip_response(1))
	fight(g)
	check(guest.life==0 and foe.life==2 and nick.life==0 and g.hand==[C.SECRETS])

	# Быстрая атака: погибший от своего удара ответа уже не получает.
	g=fresh()
	var quick=g.spawn(0,C.DIK)
	quick.granted.append("Эфемерность")
	wall=g.spawn(1,C.TRIAD)
	check(g.enter_combat(quick) and g.declare_attack(0) and g.enter_combat(wall,0))
	check(g.confirm_blocks(1) and g.skip_response(0))
	fight(g)
	check(quick.life==0 and wall.life==1)

	# Не ударивший гость доживает до конца раунда.
	g=fresh()
	guest=g.spawn(0,C.GUESTS)
	nick=g.spawn(1,C.NICK)
	nick.granted.append("Эфемерность")
	check(g.pass_turn(0) and alive(g,guest))
	var intro=RoundIntro.new(g)
	check(g.pass_turn(1) and !alive(g,guest) and !alive(g,nick) and C.SECRETS in g.enemy_hand)
	intro.settle(g,[])
	# Гибель показываем в начале перехода, отдельно от погибших по отсчёту.
	check(intro.fading.map(func(u): return u.life)==[1,2] and intro.expiring.is_empty())

	# Оглушённый гость не ударил, но до следующего раунда тоже не доживает.
	g=fresh()
	guest=g.spawn(0,C.GUESTS)
	guest.life=5
	check(g.enter_combat(guest) and g.declare_attack(0))
	g.Abilities.stun(g,null,guest)
	check(g.confirm_blocks(1))
	fight(g)
	g.finish_combat()
	check(alive(g,guest) and guest.lane==-1)
	check(g.pass_turn(1) and g.pass_turn(0) and !alive(g,guest))

func tip():
	check(preload("res://ui/cards/skills.gd").TIPS["Эфемерность"]=="Этот боец умирает к концу раунда или когда наносит удар.")

func punch():
	var data=C.lookup(C.JAW_PUNCH)
	check(data.energy==3 and data.speed=="Быстрое" and data.rarity=="Редкая" and data.factions==["diks"])
	var g=fresh()
	g.hand=[C.JAW_PUNCH]
	var ally=g.spawn(0,C.TOMMY)
	var foe=g.spawn(1,C.TRIAD)
	check(g.play(0,ally) and g.cancel_spell(0) and !g.play(0,1) and g.play(0,foe))
	var expected=g.forecast()
	check(g.confirm_spells(0) and g.skip_response(1) and g.resolve_next())
	check(foe.life==3 and !foe.stunned and expected.units[1].life==3)
	for guard in ["Щит","Стойкость",""]:
		g=fresh()
		g.hand=[C.JAW_PUNCH]
		foe=g.spawn(1,C.DEREK)
		foe.barrier=guard=="Щит"
		if guard=="Стойкость": foe.granted.append(guard)
		check(g.play(0,foe) and g.confirm_spells(0) and g.skip_response(1) and g.resolve_next())
		check(foe.life=={"Щит":3,"Стойкость":1,"":0}[guard] and alive(g,foe)==(guard!=""))

func interface():
	Engine.time_scale=2
	var table=load("res://table.tscn").instantiate()
	root.add_child(table)
	Fixture.start(table)
	table.set_process_input(false)
	var field=table.field
	var g=field.game
	field.auto_pass=false
	field.pointer=Vector2(-500,-500)
	g.units=[]
	g.enemy_hand.clear()
	var tommy=g.spawn(0,C.TOMMY)
	tommy.pos=Vector2(640,668)
	check(g.enter_combat(tommy))
	await create_timer(.6).timeout
	var start=tommy.pos
	var hp=g.hp[1]
	field.confirm()
	var guests=g.group(0,true).slice(1)
	# Гости ждут своей очереди и появляются сразу на местах в ряду.
	check(guests.size()==2 and guests.all(func(u): return field.entrance.hidden(u) and u.wide==1.0))
	check(field.busy and field.entrance.blocking() and g.hp[1]==hp)
	check(guests.all(func(u): return field.portraits.has(u.card_id)))
	for i in 900:
		await process_frame
		if g.group(0,true).is_empty(): break
	check(g.hp[1]==hp-5 and g.units.size()==1 and is_same(g.units[0],tommy))

func run():
	cards()
	summon()
	brash()
	ephemeral()
	tip()
	punch()
	await interface()
	if !failed: print("PASS tommy")
	quit(int(failed))
