extends SceneTree

const Fixture=preload("res://tests/fixture.gd")
const Game=preload("res://core/match/match_state.gd")
const RoundIntro=preload("res://animations/round_intro.gd")
const C=Game.Catalog
var failed=false
var field
var g

func check(ok):
	if !ok:
		failed=true
		push_error("Ник ",get_stack())

# Раунд 6, у обеих сторон на скамейке Лили 2/3 и Дерек 1/3.
func fresh(cards=[]):
	var game=Game.new()
	Fixture.round_six(game)
	game.hand=cards.duplicate()
	return game

func alive(game,unit):
	return game.units.any(func(u): return is_same(u,unit))

func cast(game):
	check(game.play(game.hand.find(C.SECRETS)) and game.confirm_spells(0))
	check(game.skip_response(1) and game.resolve_next())

func _initialize(): call_deferred("run")

func death():
	var data=C.lookup(C.NICK)
	check(data.energy==3 and data.attack==3 and data.health==2 and data.factions==["diks"] and data.rarity=="Обычная")
	check(C.related_ids(C.NICK)==[C.NICK,C.SECRETS] and C.related_ids(C.SECRETS)==[C.SECRETS,C.NICK])

	# Гибель от заклинания: карта создана, колода не тронута.
	var game=fresh([C.SNOW])
	var nick=game.spawn(0,C.NICK)
	nick.life=1
	var deck=game.decks[0].duplicate()
	check(game.play(0,nick) and !alive(game,nick))
	check(game.hand==[C.SECRETS] and game.decks[0]==deck)

	# Карту получает владелец бойца, а не убийца.
	game=fresh([C.SNOW])
	nick=game.spawn(1,C.NICK)
	nick.life=1
	var foe_hand=game.enemy_hand.duplicate()
	check(game.play(0,nick) and game.hand.is_empty() and game.enemy_hand==foe_hand+[C.SECRETS])

	# Щит спасает, карты нет.
	game=fresh([C.SNOW])
	nick=game.spawn(0,C.NICK)
	nick.life=1
	nick.barrier=true
	check(game.play(0,nick) and alive(game,nick) and game.hand.is_empty())

	# Полная рука: созданная карта пропадает.
	game=fresh()
	nick=game.spawn(0,C.NICK)
	for i in game.MAX_HAND: game.hand.append(C.LILY)
	nick.life=0
	game.Abilities.on_death(game,nick)
	check(game.hand.size()==game.MAX_HAND and C.SECRETS not in game.hand)

	# Возврат в руку и замена гибелью не считаются.
	game=fresh()
	nick=game.spawn(0,C.NICK)
	check(game.recall(nick) and game.hand==[C.NICK])
	game=fresh([C.MAYA])
	nick=game.spawn(0,C.NICK)
	for i in 3: game.spawn(0,C.LILY)
	check(game.play(0,nick) and !alive(game,nick) and C.SECRETS not in game.hand)

	# Гибель в бою срабатывает один раз. Прогноз не трогает настоящую руку.
	game=fresh()
	nick=game.spawn(0,C.NICK)
	var wall=game.spawn(1,C.TRIAD)
	check(game.enter_combat(nick) and game.declare_attack(0))
	check(game.enter_combat(wall,0) and game.confirm_blocks(1) and game.skip_response(0))
	var expected=game.forecast()
	check(game.hand.is_empty() and nick.life==2)
	for pair in game.prepare_combat(): game.hit(pair[0],pair[1])
	game.finish_combat()
	check(!alive(game,nick) and wall.life==3 and game.hand==[C.SECRETS] and expected.hp==game.hp)

	# Гибель от отложенного урона в начале раунда.
	game=fresh()
	nick=game.spawn(0,C.NICK)
	nick.delayed=[{"turns":1,"damage":2,"card":C.LICE}]
	check(game.pass_turn(0) and game.pass_turn(1))
	check(!alive(game,nick) and game.hand.size()==2 and game.hand.back()==C.SECRETS)

func everyone():
	var data=C.lookup(C.SECRETS)
	check(data.energy==4 and data.speed=="Медленное" and data.factions==["diks"] and data.rarity=="Эпическая")
	# Щит, Стойкость и большой запас здоровья переживают удар, обе стороны под ударом.
	var game=fresh([C.SECRETS])
	var shielded=game.group(0)[0]
	shielded.barrier=true
	var tough=game.group(1)[1]
	tough.granted.append("Стойкость")
	var triad=game.spawn(1,C.TRIAD)
	var hp=game.hp.duplicate()
	check(game.play(0) and game.mana[0]==4 and game.reserve[0]==0)
	var expected=game.forecast()
	check(game.units.size()==5 and shielded.barrier and triad.life==6)
	check(game.confirm_spells(0) and game.skip_response(1) and game.resolve_next())
	check(shielded.life==3 and !shielded.barrier and tough.life==1 and triad.life==3)
	check(game.units.size()==3 and game.hp==hp and game.priority==1)
	check(expected.units.filter(func(u): return u.life>0).map(func(u): return u.life)==game.units.map(func(u): return u.life))

	# Майя и Дерек погибают вместе при любом порядке, усиления нет.
	for order in [[C.MAYA,C.DEREK],[C.DEREK,C.MAYA]]:
		game=fresh([C.SECRETS])
		game.units=[]
		for id in order: game.spawn(0,id)
		cast(game)
		check(game.units.is_empty())
	# Уцелевший Дерек на гибель Майи отвечает как обычно.
	game=fresh([C.SECRETS])
	var derek=game.group(0)[1]
	derek.barrier=true
	game.spawn(0,C.MAYA)
	cast(game)
	check(alive(game,derek) and derek.power==3 and derek.life==4)

	# Два Ника дают две карты, сыгранная карта к этому времени уже ушла из руки.
	game=fresh([C.SECRETS])
	for i in 2: game.spawn(0,C.NICK)
	cast(game)
	check(game.units.is_empty() and game.hand==[C.SECRETS,C.SECRETS])

	# Боец, выставленный до применения, тоже получает урон. Пустое поле не мешает розыгрышу.
	game=fresh([C.SECRETS])
	check(game.play(0) and game.confirm_spells(0))
	var late=game.spawn(1,C.MAYA)
	check(game.skip_response(1) and game.resolve_next() and !alive(game,late))
	game=fresh([C.SECRETS])
	game.units=[]
	cast(game)
	check(game.phase==game.Phase.ACTION and game.priority==1)
	# В бою медленное заклинание недоступно.
	game=fresh([C.SECRETS])
	check(game.enter_combat(game.group(0)[0]) and !game.play(0))

func wait_idle():
	for i in 900:
		if !field.busy and field.flights.fetches.is_empty(): return
		await process_frame
	check(false)

func interface():
	Engine.time_scale=2
	var table=load("res://table.tscn").instantiate()
	root.add_child(table)
	Fixture.start(table)
	table.set_process_input(false)
	field=table.field
	g=field.game
	var fx=field.flights
	field.auto_pass=false
	field.pointer=Vector2(-500,-500)

	# Заклинание без целей встаёт в очередь сразу. Волна одна, урон виден у всех.
	g.hand[0]=C.SECRETS
	field.hand[0].setup(C.SECRETS)
	g.enemy_hand.clear()
	var nick=g.spawn(0,C.NICK)
	await create_timer(.6).timeout
	field.spells.select_card(0)
	check(g.pending.size()==1 and field.spells.selected<0)
	field.confirm()
	var waves=0
	var hits=0
	var made=false
	var heard=[]
	field.sounds.played.connect(func(kind): heard.append(kind))
	var styles=fx.styles
	# Удар волны приходится на главный удар в записи.
	var flight_time=styles.PACE.shockwave*(fx.HIT-fx.LAUNCH)
	check(is_equal_approx(flight_time,styles.SHOCK_HIT*styles.SHOCK_SLOW))
	check(is_equal_approx(styles.SHOCK_SOUND_DELAY+styles.SHOCK_HIT,flight_time))
	# Эффект гаснет вместе с концом записи.
	check(absf(flight_time+styles.LIFE.shockwave-styles.SHOCK_SOUND_DELAY-field.sounds.SHOCKWAVE.get_length())<.05)
	# Вал разгоняется к удару и не теряет скорость, пройдя скамейки.
	var wave=styles.wave
	var travelled=[]
	for i in 5: travelled.append(wave.front(lerpf(wave.BURST,0,i/4.0)))
	check(travelled[0]==0 and is_equal_approx(travelled[4],wave.REACH))
	for i in range(2,5): check(travelled[i]-travelled[i-1]>travelled[i-1]-travelled[i-2])
	var before_hit=wave.front(0)-wave.front(-.01)
	check(absf((wave.front(.01)-wave.front(0))/before_hit-1)<.1)
	var lens=false
	var thrown=false
	var victims=g.units.duplicate()
	var deck=g.decks[0].size()
	for i in 600:
		await process_frame
		waves=maxi(waves,fx.active.filter(func(f): return f.get("style")=="shockwave").size())
		hits=maxi(hits,fx.impacts.size())
		if wave.active() and wave.time<0: lens=lens or wave.lens.visible
		# Карты отлетают от центра только после удара.
		for u in victims:
			var push=wave.push(u)
			if push==Vector2.ZERO: continue
			thrown=true
			check(wave.time>=0 and push.length()<=wave.PUSH+.01)
		if fx.creating():
			made=true
			check(field.busy)
			check(g.decks[0].size()+fx.leaving_deck(0)==deck)
		elif made: break
	check(heard==["shockwave"] and lens and thrown)
	while wave.active(): await process_frame
	check(!wave.lens.visible and wave.push(victims[0])==Vector2.ZERO)
	check(waves==1 and hits==5 and made and !alive(g,nick) and g.hand.back()==C.SECRETS)
	check(field.hand.size()==g.hand.size() and field.hand.back().card_id==C.SECRETS)

	# Гибель при смене раунда: сначала добор, созданная карта появляется после раздачи.
	Fixture.board(field)
	g.enemy_hand.clear()
	nick=g.spawn(0,C.NICK)
	nick.pos=Vector2(700,668)
	nick.delayed=[{"turns":1,"damage":2,"card":C.LICE}]
	var before=g.hand.size()
	g.passed=true
	field.pass_side(0)
	check(field.intro!=null and g.hand.size()==before+2 and field.away(before+1) and !field.away(before))
	check(field.hand_count()==before+1 and fx.leaving_deck(0)==0)
	while field.intro!=null:
		check(!field.hand[before+1].visible)
		await process_frame
	check(field.settling and fx.creating())
	while fx.creating(): await process_frame
	await process_frame
	check(field.hand_count()==before+2 and field.hand[before+1].visible)

func run():
	death()
	everyone()
	await interface()
	if !failed: print("PASS nick")
	quit(int(failed))
