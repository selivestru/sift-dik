extends SceneTree

# Просмотр по ПКМ и наведение во время эффектов, свои бойцы как цели и слой рамок.
const Fixture=preload("res://tests/fixture.gd")
const Game=preload("res://core/match/match_state.gd")
const C=Game.Catalog
var failed=false
var table
var field
var g

func check(ok):
	if !ok:
		failed=true
		push_error("Просмотр ",get_stack())

func _initialize(): call_deferred("run")

func click(point,button=MOUSE_BUTTON_LEFT):
	for pressed in [true,false]:
		var e=InputEventMouseButton.new()
		e.button_index=button
		e.pressed=pressed
		e.position=field.to_global(point)
		table._input(e)

func fresh(cards):
	var game=Game.new()
	Fixture.round_six(game)
	game.hand=cards
	return game

func own_targets():
	for id in [C.LOW_BLOW,C.LICE,C.JAW_PUNCH]:
		var game=fresh([id])
		var lily=game.group(0)[0]
		check(!game.play(0,0) and !game.play(0,1) and game.play(0,lily))
		var expected=game.forecast()
		check(game.confirm_spells(0) and game.skip_response(1) and game.resolve_next())
		check(lily.life==expected.units[0].life and lily.life=={C.LOW_BLOW:1,C.LICE:3,C.JAW_PUNCH:0}[id])
		check(lily.stunned==(id==C.LOW_BLOW) and lily.delayed.size()==int(id==C.LICE))
		check(game.units.size()==(3 if id==C.JAW_PUNCH else 4))
		# Врагов нет, но свои есть: карта доступна. На пустом поле — нет.
		game=fresh([id])
		game.units=game.group(0)
		check(game.can_play(C.lookup(id)))
		game.units=[]
		check(!game.can_play(C.lookup(id)))

	# Свой атакующий в окне ответа: прогноз совпадает с боем.
	var game=fresh([C.LOW_BLOW])
	var mine=game.group(0)[1]
	var foe=game.group(1)[1]
	check(game.enter_combat(mine) and game.declare_attack(0) and game.enter_combat(foe,0) and game.confirm_blocks(1))
	check(game.play(0,mine))
	var expected=game.forecast()
	check(game.confirm_spells(0) and game.skip_response(1) and game.resolve_next())
	for pair in game.prepare_combat(): game.hit(pair[0],pair[1])
	game.finish_combat()
	check(mine.stunned and mine.lane==-1 and mine.life==1 and foe.life==3 and expected.units[1].life==1 and expected.hp==game.hp)

# Пока открыт просмотр, игра идёт дальше.
func look(point,id):
	click(point,MOUSE_BUTTON_RIGHT)
	check(table.viewing==id and !paused)
	click(point,MOUSE_BUTTON_RIGHT)
	check(table.viewing==-1 and !paused)

# Наведение на руку работает и тогда, когда игрок только смотрит на эффекты.
func hover_hand(index):
	var e=InputEventMouseMotion.new()
	e.position=field.to_global(Vector2(field.hand_x(index,false,field.laid_count()),field.area.end.y-20))
	table._input(e)
	check(field.busy and !field.waiting_for_opponent() and field.hover==index)
	e.position=field.to_global(Vector2(640,100))
	table._input(e)
	check(field.hover==-1)

func interface():
	Engine.time_scale=2
	table=load("res://table.tscn").instantiate()
	root.add_child(table)
	Fixture.start(table)
	table.set_process_input(false)
	field=table.field
	g=field.game
	await create_timer(.8).timeout

	# Рамка и луч лежат под плашкой навыков.
	for layer in [field.spells.frames,field.spells.beams]:
		check(!layer.z_as_relative and layer.z_index<field.badges.z_index and layer.z_index>0)

	# Без карт соперник не отвечает на заклинание.
	g.enemy_hand.clear()
	# Своего бойца выбирают щелчком.
	var own=g.group(0)[0]
	field.spells.select_card(g.hand.find(C.LOW_BLOW))
	check(field.spells.accepts(own) and field.spells.accepts(g.group(1)[0]))
	click(field.reputation_pos(1))
	check(g.pending.is_empty())
	click(own.pos)
	check(g.pending.size()==1 and is_same(g.pending[0].targets[0],own))

	# Применение заклинания.
	field.confirm()
	while field.spells.resolving_spell==null: await process_frame
	hover_hand(0)
	var icon=field.spells.icon_pos(0)
	look(icon,C.LOW_BLOW)
	look(own.pos,own.card_id)
	var card=field.hand[0]
	look(card.position,card.card_id)
	while field.busy and field.spells.resolving_spell!=null: await process_frame
	check(own.life==1 and own.stunned)

	# Начало раунда: усиление Джози ещё не раскрыто.
	Fixture.board(field)
	g.enemy_hand.clear()
	var josy=g.spawn(0,C.JOSY)
	g.units=[josy]
	josy.pos=Vector2(640,600)
	g.passed=true
	field.pass_side(0)
	check(field.intro!=null and josy.power==2)
	while field.intro.elapsed<.5: await process_frame
	click(josy.pos,MOUSE_BUTTON_RIGHT)
	table.update_effects()
	check(table.fan.cards[0].current==Vector2i(1,1) and !table.effects.visible)
	click(josy.pos,MOUSE_BUTTON_RIGHT)
	# Смена раунда не останавливается за открытым просмотром.
	click(josy.pos,MOUSE_BUTTON_RIGHT)
	var elapsed=field.intro.elapsed
	for i in 5: await process_frame
	check(table.viewing==C.JOSY and field.intro.elapsed>elapsed)
	click(josy.pos,MOUSE_BUTTON_RIGHT)
	# Карта, летящая из колоды, открывается, когда перевернулась лицом.
	card=field.hand.back()
	while field.intro!=null and (field.intro.draw_progress(0)<.3 or card.face_down): await process_frame
	check(field.intro.draw_progress(0)<1)
	look(card.position,card.card_id)
	hover_hand(0)
	while field.intro!=null: await process_frame

	# Удар в бою.
	Fixture.board(field)
	g.enemy_hand.clear()
	g.units=g.group(0)
	var attacker=g.group(0)[1]
	check(g.enter_combat(attacker))
	await create_timer(.6).timeout
	field.confirm()
	while field.striker==null: await process_frame
	var hp=g.hp[1]
	look(attacker.pos,attacker.card_id)
	# В момент удара боец находится далеко от исходного места.
	while field.striker!=null and field.strike_offset.y>-100: await process_frame
	check(field.striker!=null)
	click(field.unit_center(attacker),MOUSE_BUTTON_RIGHT)
	check(table.viewing==attacker.card_id and !paused)
	# Удар доходит до цели под открытым просмотром.
	while field.striker!=null: await process_frame
	check(table.viewing==attacker.card_id and g.hp[1]==hp-attacker.power)

func run():
	own_targets()
	await interface()
	if !failed: print("PASS live_view")
	quit(int(failed))
