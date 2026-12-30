extends Node2D
signal inspect(index,stats,grants)
# Просмотр бойца с поля: вместе с картой видны его эффекты.
signal inspect_unit(unit)
signal leave_requested
const Card=preload("res://ui/cards/card.gd")
const Lang=Card.Lang
const GOLD=Color("dbba7b")
const SKY=Color("65ddf1")
const ROSE=Color("ff818b")
const WHITE=Color("f8eed9")
const INK=Color("0b1322")
# Число на золоте Стойкости обведено тёмным, поэтому сниженное здоровье светлее обычного красного.
const ARMOR_LOWERED=Color("ff7f6b")
const ARMOR_PLATE=preload("res://art/frames/armor_plate.png")
const EDGE=Color("40546b")
const EYE=Vector2(111,400)
var tab_held=false
var prediction=null
var active_side=-1
var pulse=0.0
var initiative_light=Node2D.new()
# Центр правого блока: от него считаются Энергия и жетон атаки.
const BUTTON=Vector2(1168,400)
# Промежуток между соседними картами: кованые скобы двух Щитов не должны налезать друг на друга.
const LANE_GAP=24
const HAND_HOVER_HEIGHT=236
const BENCH=Rect2(240,598,800,140)
const FIGHT=Rect2(198,429,884,160)
const FOE_BENCH=Rect2(240,62,800,140)
# Both fighter gestures use the space between benches, including the centre line.
const DROP_ZONE=Rect2(FIGHT.position.x-24,FOE_BENCH.end.y,
	FIGHT.size.x+42,BENCH.position.y-FOE_BENCH.end.y)
const MatchState=preload("res://core/match/match_state.gd")
const Strike=preload("res://animations/strike.gd")
const RoundIntro=preload("res://animations/round_intro.gd")
var card_draw=preload("res://animations/card_draw.gd").new()
var hand_burn=preload("res://animations/hand_burn.gd").new()
var prices=preload("res://animations/price_drop.gd").new()
var deck_boost=preload("res://animations/deck_boost.gd").new()
const PRESENTATION_DURATION_SCALE=1.2
const FORMATION_MOVE=.20*PRESENTATION_DURATION_SCALE
const SPELL_HIGHLIGHT=.48*PRESENTATION_DURATION_SCALE
var intro: RoundIntro
var opponent_wait=0.0
# Ход не продолжается, пока эффекты разыгранного бойца не показаны по очереди.
var settling=false
var formation_motion:Tween
var strike_motion:Tween
var formation_units=[]
var replacement=null
var swap=preload("res://ui/board/replacement.gd").new()
# Карта над полем, но свободного места нет: отпускание начнёт замену.
var swap_ready=false
const Opponent=preload("res://core/match/opponent.gd")
var choice=preload("res://ui/board/path_choice.gd").new()
var deployment=preload("res://ui/board/deploy_flight.gd").new()
var picker=preload("res://ui/board/target_picker.gd").new()
# Отложенный урон, пришедший при смене раунда: показываем его позже.
var round_hits=[]
# Мимолётные карты, которые ещё растворяются над рукой.
const FADE=.55
var fading_cards=[]
# При каком удорожании и числе подготовленных карт показаны цены в руке.
var price_state=[0,0]
var mulligan=preload("res://ui/board/mulligan.gd").new()
var mutual=false
var overflow_hit=0
var sounds=preload("res://audio/hit_sounds.gd").new()
var end_screen=preload("res://animations/match_end.gd").new()
var game=MatchState.new()
var player_deck=null
var shuffle_cards=true
var spells=preload("res://ui/board/spell_controls.gd").new()
var enemy_summon_round=-1
var area=Rect2(0,0,1280,800)
# После сдачи поле замирает, движется только экран итога.
var surrendered=false
var hand=[]
var pointer=Vector2(-500,-500)
var hover=-1
var drag=null
var portraits={}
const FOE_FIGHT=Rect2(198,211,884,160)
const ZONE_RADIUS=16
const GLOW_MARGIN=18
const ZONE_PAD=10.0
const RIM=3.0
const UNIT_RADIUS=5
const UNIT_BORDER=2
const INNER_RADIUS=maxi(0,UNIT_RADIUS-UNIT_BORDER)
const BENCH_HEIGHT=BENCH.size.y-2*(ZONE_PAD+RIM)
const BATTLE_HEIGHT=FIGHT.size.y-2*(ZONE_PAD+RIM)
var halos=Node2D.new()
var mist=Node2D.new()
# Кованые скобы Щита: посадка, разрушение ударом, снятие.
var shield=preload("res://animations/shield_brackets.gd").new()
# Гибель эфемерных бойцов: трещины, затем мелкие осколки.
var crumble=preload("res://animations/ephemeral_break.gd").new()
var unit_cut=preload("res://animations/unit_cut.gd").new()
var fizzle=preload("res://animations/spell_fizzle.gd").new()
var heals=preload("res://animations/unit_heal.gd").new()
var fury=preload("res://animations/fury.gd").new()
# Таран: трещина от удара до круга Репутации.
var ram=preload("res://animations/ram.gd").new()
var toss=preload("res://animations/coin_toss.gd").new()
var parts=preload("res://ui/board/skill_effects.gd").new()
var chains=preload("res://animations/chain_grab.gd").new()
var flights=preload("res://animations/skill_flights.gd").new()
var badges=Node2D.new()
var zone_light=ColorRect.new()
var zone_shader=ShaderMaterial.new()
var zone_age=0.0
var zone_fade=0.0
var zone_mode=0
var zone_accept=0.0
var white_pixel:Texture2D
var styles={}
var intro_style=StyleBoxFlat.new()
var unit_effect=StyleBoxFlat.new()
var dirty=true
var focus=null
var hint=""
var timeout=0.0
var busy=false
const PartyEntrance=preload("res://animations/party_entrance.gd")
var entrance=PartyEntrance.new()
var places=preload("res://animations/place_swap.gd").new()
var recalls=preload("res://animations/recall_throw.gd").new()
# Бойцы, которых возвращают в руку: модель их уже убрала, на поле они ждут удара блокирующего.
# Если рука полна, боец без удара складывается в карту и сгорает (hand_burn.gd).
const LEAVE_PAUSE=.35
const LEAVE_FOLD=.16
# Бойцы поединка на миг замирают друг напротив друга.
const DUEL_PAUSE=.30
var departing=[]
var crowd=preload("res://animations/crowded_row.gd").new()
var striker=null
var victim=null
var strike_offset=Vector2.ZERO
# Поединок от заклинания: эти двое стоят в боевых рядах, хотя для модели они на скамейке.
var duelists=[]
var strike_direction=Vector2.ZERO
var contact=Vector2.ZERO
var impact_age=1.0
var trail=0.0
const IMPACT_TIME=.43
# Во сколько раз луч Пробивания летит быстрее, чем гаснет вспышка удара.
signal struck(lane, target_side, direct)

var bench_slot=-1
var fight_slot=-1
var warning=Label.new()
var fade:Tween

func reject(message):
	if fade: fade.kill()
	warning.text=message
	warning.size=Vector2(510,46)
	warning.position=Vector2(clampf(pointer.x,270,1010)-255,clampf(pointer.y-128,300,478))
	warning.modulate.a=1
	fade=create_tween().set_parallel()
	fade.tween_property(warning,"position:y",warning.position.y-37,1.6)
	fade.tween_property(warning,"modulate:a",0.0,.45).set_delay(1.15)


func setup_zone_light():
	zone_shader.shader=preload("res://shaders/drag_zone.gdshader")
	var battle=FOE_FIGHT.merge(FIGHT)
	zone_shader.set_shader_parameter("battle_size",battle.size)
	zone_shader.set_shader_parameter("bench_size",BENCH.size)
	zone_shader.set_shader_parameter("bench_y",BENCH.position.y-battle.position.y)
	zone_shader.set_shader_parameter("corner_radius",float(ZONE_RADIUS))
	zone_shader.set_shader_parameter("margin",float(GLOW_MARGIN))
	zone_light.material=zone_shader
	zone_light.position=battle.position-Vector2.ONE*GLOW_MARGIN
	zone_light.mouse_filter=Control.MOUSE_FILTER_IGNORE
	zone_light.show_behind_parent=true
	zone_light.hide()
	add_child(zone_light)

func animate_zone(delta):
	var mode=0
	if drag is Card and can_play(drag): mode=1
	elif drag is Dictionary and game.can_arrange(drag): mode=2
	if mode==0 and zone_fade==0: return
	if mode!=0 and zone_mode!=mode:
		zone_mode=mode
		zone_age=0
		zone_fade=0
		zone_accept=0
		var bounds=FOE_FIGHT.merge(FIGHT)
		if mode==1: bounds=bounds.merge(BENCH)
		zone_light.size=bounds.grow(GLOW_MARGIN).size
		zone_shader.set_shader_parameter("extent",zone_light.size)
		zone_shader.set_shader_parameter("combat",mode==2)
	zone_age+=delta
	zone_fade=move_toward(zone_fade,1.0 if mode else 0.0,delta/.2)
	zone_accept=move_toward(zone_accept,1.0 if bench_slot>=0 or fight_slot>=0 or swap_ready or spells.over_board() else 0.0,delta/.15)
	zone_light.visible=zone_fade>0
	if !zone_light.visible: zone_mode=0
	zone_shader.set_shader_parameter("strength",smoothstep(0.0,1.0,zone_fade))
	zone_shader.set_shader_parameter("accepted",zone_accept)
	zone_shader.set_shader_parameter("elapsed",zone_age)

var stun_fx=preload("res://ui/board/stun_effect.gd").new()

func _ready():
	setup_zone_light()
	initiative_light.show_behind_parent=true
	initiative_light.draw.connect(draw_initiative_light)
	add_child(initiative_light)
	var pixel=Image.create(1,1,false,Image.FORMAT_RGBA8)
	pixel.fill(Color.WHITE)
	white_pixel=ImageTexture.create_from_image(pixel)
	halos.material=ShaderMaterial.new()
	halos.material.shader=preload("res://shaders/aura.gdshader")
	halos.show_behind_parent=true
	halos.draw.connect(draw_halos)
	add_child(halos)
	mist.material=ShaderMaterial.new()
	mist.material.shader=preload("res://shaders/elusive.gdshader")
	mist.draw.connect(draw_mist)
	add_child(mist)
	shield.field=self
	add_child(shield)
	game.barrier_broken.connect(shield.shatter)
	crumble.field=self
	game.perished.connect(on_perished)
	add_child(parts)
	chains.field=self
	add_child(chains)
	add_child(stun_fx)
	game.stun_applied.connect(stun_fx.start)
	game.damage_dealt.connect(flights.impact)
	badges.draw.connect(draw_badges)
	add_child(badges)
	add_child(flights)
	parts.plate.field=self
	parts.plate.z_index=flights.z_index
	add_child(parts.plate)
	var wave=flights.styles.wave
	add_child(wave)
	var crystal=flights.crystal
	crystal.field=self
	add_child(crystal)
	add_child(crystal.ground)
	move_child(crystal.ground,0)
	var coin=flights.coin
	coin.field=self
	add_child(coin)
	add_child(coin.ground)
	move_child(coin.ground,0)
	heals.field=self
	add_child(heals)
	fury.field=self
	add_child(fury)
	ram.field=self
	add_child(ram)
	add_child(ram.ground)
	move_child(ram.ground,0)
	add_child(wave.ground)
	move_child(wave.ground,0)
	unit_cut.field=self
	unit_cut.z_index=flights.z_index
	add_child(unit_cut)
	places.field=self
	game.places_swapped.connect(places.add)
	game.returning.connect(on_returning)
	recalls.field=self
	# Над картами руки: летящая карта ложится поверх них.
	recalls.z_index=101
	add_child(recalls)
	entrance.field=self
	entrance.z_index=flights.z_index
	add_child(entrance)
	crowd.field=self
	crowd.z_index=flights.z_index
	add_child(crowd)
	badges.z_index=flights.z_index+2
	game.unit_boosted.connect(flights.boost)
	game.enraged.connect(fury.start)
	game.rammed.connect(ram.start)
	game.reputation_restored.connect(flights.heal)
	game.unit_restored.connect(heals.start)
	game.responded.connect(flights.respond)
	game.healing_answered.connect(flights.answer_heal)
	game.attuned.connect(flights.attune)
	game.vulnerability_applied.connect(flights.mark)
	warning.mouse_filter=Control.MOUSE_FILTER_IGNORE
	warning.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	warning.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	warning.add_theme_color_override("font_color",Color("ff9b9b"))
	warning.add_theme_font_override("font",Card.Fonts.body)
	warning.add_theme_font_size_override("font_size",19)
	var panel=StyleBoxFlat.new()
	panel.bg_color=Color("300f1af5")
	panel.border_color=ROSE
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(10)
	warning.add_theme_stylebox_override("normal",panel)
	warning.modulate.a=0
	warning.z_index=90
	add_child(warning)
	end_screen.field=self
	end_screen.z_index=120
	add_child(end_screen)
	game.spawned.connect(on_spawn)
	game.reinforced.connect(on_reinforced)
	game.crowded_out.connect(on_crowded_out)
	game.toughness_blocked.connect(parts.block_damage)
	game.toughness_gained.connect(parts.armor.bind(.5))
	game.unit_weakened.connect(flights.weaken)
	game.drawn.connect(on_draw)
	game.card_fetched.connect(flights.fetch)
	game.card_created.connect(flights.create)
	game.card_removed.connect(on_remove)
	game.card_expired.connect(on_expire)
	add_child(sounds)
	add_child(card_draw)
	add_child(hand_burn)
	add_child(prices)
	prices.changed.connect(func(): sounds.play("countdown"))
	game.card_burned.connect(hand_burn.start)
	add_child(spells)
	for scene in flights.styles.scenes.values():
		scene.field=self
		add_child(scene)
	fizzle.field=self
	# Осколки летят под соседними значками и подписью. Слой очереди известен только после её добавления.
	fizzle.z_index=spells.z_index-1
	add_child(fizzle)
	toss.field=self
	toss.z_index=spells.z_index+1
	add_child(toss)
	add_child(swap)
	add_child(picker)
	game.defected.connect(on_defected)
	game.turned_away.connect(dismiss)
	add_child(deployment)
	game.delayed_applied.connect(flights.delayed)
	game.delayed_struck.connect(func(unit,amount): round_hits.append({"unit":unit,"amount":amount}))
	add_child(choice)
	choice.decided.connect(finish_choice)
	add_child(mulligan)
	mulligan.confirmed.connect(swap_cards)
	mulligan.finished.connect(start_first_round)
	game.card_swapped.connect(on_swap)
	add_child(deck_boost)
	game.deck_strengthened.connect(deck_boost.start)
	game.surcharged.connect(deck_boost.surcharge)
	game.strengthened.connect(on_strengthened)

func reset():
	clear_board()
	game.prepare(shuffle_cards,-1,player_deck)
	busy=true
	mulligan.open()

func swap_cards(indices):
	game.mulligan(0,indices)
	game.mulligan(1,Opponent.mulligan(game))
	dirty=true

func on_swap(index,kind):
	hand[index].setup(kind)
	hand[index].queue_redraw()

func start_first_round():
	game.begin()
	start_intro(RoundIntro.new(game,true))

func stop_combat_motion():
	if formation_motion!=null: formation_motion.kill()
	formation_motion=null
	formation_units.clear()
	# Удар наносит урон из tween_callback даже при остановленном _process.
	if strike_motion!=null: strike_motion.kill()
	strike_motion=null
	striker=null
	victim=null
	strike_offset=Vector2.ZERO
	trail=0.0
	duelists.clear()

func clear_board():
	surrendered=false
	settling=false
	tab_held=false
	end_screen.close()
	stop_combat_motion()
	spells.clear()
	swap.clear()
	round_hits.clear()
	shield.clear()
	crumble.clear()
	unit_cut.clear()
	fizzle.clear()
	toss.clear()
	stun_fx.clear()
	chains.clear()
	parts.plate.clear()
	flights.clear()
	heals.clear()
	fury.clear()
	ram.clear()
	deck_boost.clear()
	hand_burn.clear()
	prices.clear()
	entrance.clear()
	places.clear()
	crowd.clear()
	departing.clear()
	recalls.clear()
	deployment.clear()
	if choice.visible: choice.finish(-1)
	mulligan.close()
	prediction=null
	active_side=-1
	busy=false
	intro=null
	card_draw.clear()
	opponent_wait=0.0
	dirty=true
	warning.modulate.a=0
	cancel()
	for c in hand: c.queue_free()
	hand=[]
	for c in fading_cards: c.queue_free()
	fading_cards.clear()
	enemy_summon_round=-1
	portraits.clear()

func on_perished(unit):
	if game.Abilities.has_skill(unit,"Эфемерность"): crumble.start(unit)

# Бойцу не хватило места в боевом ряду или после боя. Эфемерный раскалывается как обычно, остальных рассекает на месте.
func dismiss(unit,rate=1.0):
	if game.Abilities.has_skill(unit,"Эфемерность"): crumble.start(unit,rate)
	else: unit_cut.start(unit,rate)
	dirty=true

# Короткая пауза, чтобы было видно, до какой пары дошла очередь.
func on_returning(unit):
	departing.append({"unit":unit,"wait":LEAVE_PAUSE})
	dirty=true

func departure(unit):
	for item in departing:
		if is_same(item.unit,unit): return item
	return null

# Сколько карте ждать, пока боец ещё стоит на поле.
func departure_wait(unit):
	var item=departure(unit)
	return flights.CREATE_WAIT if item==null else item.wait

func fold(unit):
	var item=departure(unit)
	return 1.0 if item==null else lerpf(1.0,.35,smoothstep(0,LEAVE_FOLD,-item.wait))

func advance_departing(delta):
	if !departing: return
	for item in departing:
		item.wait-=delta
	# Отлетающего дальше рисует recalls.
	departing=departing.filter(func(item): return item.wait>(-LEAVE_FOLD if hand_burn.running(item.unit) else 0.0))
	dirty=true

func start_intro(snapshot):
	cancel()
	intro=snapshot
	intro.settle(game,round_hits.duplicate())
	round_hits.clear()
	# Погибших в конце раунда показываем с прежними характеристиками.
	crumble.clear()
	for unit in intro.fading: crumble.start(unit)
	flights.begin_round()
	heals.begin_round()
	flights.queue_time=maxf(flights.queue_time,hand_burn.field_hold())
	busy=true
	timeout=0
	prices.clear()
	if hand.size()>intro.hands[0]:
		hand[intro.hands[0]].hide()
		if prices.prepare(hand[intro.hands[0]]): intro.pause=prices.HOLD

func pass_side(side):
	var snapshot=RoundIntro.new(game) if game.passed else null
	round_hits.clear()
	if !game.pass_turn(side): return
	if snapshot and !game.ending:
		start_intro(snapshot)
		if side: tell(Lang.t("Соперник завершает раунд"))
	elif !game.ending:
		if side: tell(Lang.t("Соперник пасует"))
		schedule_turn()

func update_turn(delta):
	if choice.visible:
		choice.advance(delta)
		return
	if mulligan.visible:
		mulligan.advance(delta)
		return
	if intro:
		dirty=true
		var finished=intro.advance(delta)
		if !intro.landed and intro.elapsed>=RoundIntro.LAND: land_round()
		if !intro.ticked and intro.elapsed>=RoundIntro.TICK:
			intro.ticked=true
			if intro.ticking(): sounds.play("countdown")
		if finished:
			intro=null
			card_draw.clear()
			busy=false
			if hand: hand.back().show()
			if game.can_act(0): tell(Lang.t("Ваш ход"))
			schedule_turn()
	elif settling:
		if flights.queue_time<=0:
			settling=false
			busy=false
			schedule_turn()
	elif opponent_wait>0:
		opponent_wait=maxf(0.0,opponent_wait-delta)
		if opponent_wait==0:
			busy=false
			dirty=true
			opponent_action()

# Отложенный урон становится виден вместе с убыванием счётчиков.
func land_round():
	intro.landed=true
	var rows=[]
	for hit in intro.hits:
		if game.Abilities.has_skill(hit.unit,"Стойкость"): parts.block_damage(hit.unit)
		if hit.amount<=0: continue
		flights.impact(hit.unit,hit.amount)
		# Погибший раскалывается сам, а числа нескольких ударов не слипаются.
		flights.impacts.back().ghost=false
		flights.impacts.back().row=rows.filter(func(u): return is_same(u,hit.unit)).size()
		rows.append(hit.unit)
	if rows: sounds.play("unit")
	# Карта раскалывается позже удара, поэтому у раскола свой звук при любой причине гибели.
	if intro.expiring: sounds.play("ephemeral_death")

# Временный сценарий до этапа решений соперника. Каждый ход проходит через модель.
func schedule_turn():
	dirty=true
	if flights.queue_time>0:
		busy=true
		settling=true
		return
	if game.phase==MatchState.Phase.RESPONSE: return
	if game.can_act(1):
		busy=true
		opponent_wait=.65
		tell(Lang.t("Ход соперника"))

func first_affordable_fighter():
	for i in game.enemy_hand.size():
		var data=game.hand_data(i,1)
		if !data.has("speed") and game.can_play(data,1): return i
	return -1

func opponent_action():
	var enemies=game.group(1)
	var snow=game.enemy_hand.find(Card.Catalog.SNOW)
	var snow_goal=Opponent.snow_target(game)
	if snow>=0 and snow_goal!=null and game.can_play(game.hand_data(snow,1),1):
		spells.cast_burst(snow,[snow_goal],1)
		return
	var deal=game.enemy_hand.find(Card.Catalog.DEAL)
	var partner=Opponent.deal_target(game)
	if deal>=0 and partner!=null and game.play(deal,partner,1):
		await open_opponent_spell()
		return
	if game.can_attack(1) and enemies.any(game.can_enter):
		Opponent.arrange(game)
		await animate_opponent_formation(enemies)
		game.declare_attack(1)
		if !await await_entrance(): return
		busy=false
		tell(Lang.t("Поставьте защитников напротив атакующих"))
		return
	if enemy_summon_round!=game.turn:
		var target=null
		if game.needs_replacement(1):
			var most_damage=0
			for unit in enemies:
				var damage=game.card_data(unit.card_id).health+unit.granted_health+unit.round_health-unit.life
				if damage>most_damage:
					most_damage=damage
					target=unit
		var index=first_affordable_fighter()
		if index>=0 and (!game.needs_replacement(1) or target!=null):
			var options=game.Abilities.choices(game.card_data(game.enemy_hand[index]))
			if options:
				busy=true
				sounds.play("card_play")
				choice.open(index,target,1,options,Opponent.choose(game,options))
				return
			if target!=null:
				busy=true
				sounds.play("card_play")
				swap.open(index,1,target)
				swap.chosen=Opponent.choose_allies(game,game.card_data(game.enemy_hand[index]),target)
				return
		if game.play(index,target,1,-1,Opponent.choose_allies(game,game.card_data(game.enemy_hand[index]) if index>=0 else {})):
			sounds.play("unit_land")
			enemy_summon_round=game.turn
			tell(Lang.t("Ваш ход"))
			schedule_turn()
			return
	pass_side(1)

# Соперник начинает очередь сам: карту показываем так же, как его взрывное, затем игрок может ответить.
func open_opponent_spell():
	busy=true
	var entry=game.pending.back()
	game.confirm_spells(1)
	sounds.play("spell_play")
	spells.show_preview(entry.kind,Vector2(930,390),entry.grants)
	dirty=true
	await get_tree().create_timer(spells.OPPONENT_HOLD,false).timeout
	if surrendered or !game.stack.any(func(e): return is_same(e,entry)): return
	spells.preview.hide()
	await continue_exchange()

func on_defected(unit):
	places.cross(unit)
	sounds.play("card_grab")
	dirty=true

func animate_opponent_formation(previous_bench):
	var entering=previous_bench.filter(func(u): return u.lane>=0)
	if entering.is_empty(): return
	entering.sort_custom(func(a,b): return a.lane<b.lane)
	busy=true
	formation_motion=create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for unit in entering:
		queue_formation_move(formation_motion,unit)
		if game.attacker()==1:
			var defender=game.unit_at_lane(0,unit.lane)
			if defender!=null and defender.forced:
				formation_motion.parallel().tween_callback(grab.bind(defender))
				queue_formation_move(formation_motion.parallel(),defender)
	await formation_motion.finished
	formation_motion=null
	formation_units.clear()
	dirty=true

func grab(target):
	sounds.play("card_grab")
	chains.capture(target)

func queue_formation_move(motion,unit):
	formation_units.append(unit)
	motion.tween_method(move_formation_unit.bind(unit,unit.pos,destination(unit),unit.wide),
		0.0,1.0,FORMATION_MOVE)

func move_formation_unit(progress,unit,start,dest,start_width):
	unit.pos=start.lerp(dest,progress)
	unit.wide=lerpf(start_width,1.0,progress)
	dirty=true

func tell(s):
	dirty=true
	hint=s
	timeout=3.0

func load_portrait(u):
	if !portraits.has(u.card_id):
		portraits[u.card_id]=load("res://art/"+game.card_data(u.card_id).art+".webp")

func on_crowded_out(source,unit):
	load_portrait(unit)
	crowd.add(source,unit)

func on_spawn(u):
	flights.landing(u)
	load_portrait(u)
	dirty=true
	var covered=choice.landing!=null or deployment.landing!=null
	if game.Abilities.has_skill(u,"Стойкость"): parts.armor(u,deployment.ARMOR_DELAY if covered else 0.0)
	u.wide=0.0
	u.aura=0.0
	u.pos=Vector2(1020,120) if u.side else pointer
	if choice.landing!=null: u.pos=choice.landing
	elif deployment.landing!=null: u.pos=deployment.landing
	elif swap.landing!=null: u.pos=swap.landing

# Призванный в атаку спускается сразу на своё место в ряду.
func on_reinforced(source,unit):
	unit.wide=1.0
	unit.pos=destination(unit)
	entrance.add(source,unit)

# Ждём выхода призванных. false, если партию за это время убрали.
func await_entrance():
	var run=entrance.run
	while run==entrance.run and (entrance.blocking() or crowd.blocking()):
		busy=true
		await get_tree().process_frame
	return run==entrance.run

func hand_layer(index):
	return badges.z_index+1+index

func on_draw(kind):
	dirty=true
	var c=Card.new()
	c.setup(kind)
	c.show_grants(game,hand.size())
	c.z_index=hand_layer(hand.size())
	c.position=Vector2(183,655)
	c.scale=Vector2.ONE*.22
	add_child(c)
	hand.append(c)

# Усиленные карты вспыхивают, новые числа на них становятся зелёными.
# Удар в записи стоит на 0,5 с и совпадает со вспышками, поэтому звук начинается вместе с искрами.
func on_strengthened(side):
	sounds.play("being_a_dik")
	if side: return
	for i in hand.size():
		var before=hand[i].current
		hand[i].show_grants(game,i)
		if hand[i].current==before: continue
		hand[i].self_modulate=Color(2.2,1.9,1.3)
		hand[i].create_tween().tween_property(hand[i],"self_modulate",Color.WHITE,.7)

func on_remove(index):
	hand.pop_at(index).queue_free()
	hover=-1
	dirty=true

# Мимолётная карта поднимается над рукой и растворяется.
func on_expire(index):
	var c=hand.pop_at(index)
	hover=-1
	dirty=true
	fading_cards.append(c)
	var motion=c.create_tween().set_parallel()
	motion.tween_property(c,"modulate",Color(1.3,.8,1.6,0),FADE)
	motion.tween_property(c,"position",c.position+Vector2(0,-110),FADE).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	motion.chain().tween_callback(func():
		fading_cards.erase(c)
		c.queue_free())

func update_prices():
	var state=[game.surcharges[0].size(),game.pending.size()]
	if state==price_state: return
	price_state=state
	dirty=true
	for i in mini(hand.size(),game.hand.size()): hand[i].show_grants(game,i)

func lane_count():
	var count=game.combat_width
	if !count:
		for u in game.units:
			if u.side==game.round_owner and u.lane>=0: count+=1
	if fight_slot>=0 and !game.defending and drag is Dictionary and !drag.side and drag.lane<0: count+=1
	return count

func spacing(n):
	return minf(170,(FIGHT.size.x-12)/maxi(1,n))

func lane_x(i):
	var n=lane_count()
	return 640+(i-(n-1)*.5)*spacing(n)

# Оглушённые гости могут временно оказаться на скамейке седьмыми, тогда ряд сжимается.
func bench_x(i,n):
	return 640+(i-(n-1)*.5)*minf(95+LANE_GAP,714.0/maxi(1,n))

func update_slots():
	bench_slot=-1
	fight_slot=-1
	swap_ready=false
	if drag is Card and !drag.spell and can_play(drag):
		if DROP_ZONE.has_point(pointer):
			if game.needs_replacement(0): swap_ready=true
			else: bench_slot=game.group(0).size()
	if drag is Dictionary:
		if drag.side:
			if FOE_FIGHT.has_point(pointer): fight_slot=nearest_lane()
			return
		if drag.lane>=0 and BENCH.has_point(pointer):
			bench_slot=game.bench_index(drag)
		if !DROP_ZONE.has_point(pointer) or !game.can_arrange(drag): return
		var n=maxi(game.combat_width,game.group(game.attacker(),true).size())
		if drag.lane<0 and !game.defending:
			if can_enter(drag): fight_slot=n
		elif n>0:
			var nearest=roundi((pointer.x-640)/spacing(n)+(n-1)*.5)
			fight_slot=clampi(nearest,0,n-1)

func nearest_lane():
	var n=game.group(0,true).size()
	if !n: return -1
	var lane=roundi((pointer.x-640)/spacing(n)+(n-1)*.5)
	return lane if lane>=0 and lane<n and absf(pointer.x-lane_x(lane))<spacing(n)*.5 else -1

func destination(u):
	if in_duel(u): return Vector2(640,(FOE_FIGHT if u.side else FIGHT).get_center().y)
	if u.lane>=0:
		return Vector2(lane_x(u.lane),(FOE_FIGHT if u.side else FIGHT).get_center().y)
	var row=game.group(u.side)
	var index=game.bench_index(u)
	if duelists:
		row=row.filter(func(v): return !in_duel(v))
		index=row.find_custom(func(v): return is_same(u,v))
	var count=row.size()
	if !u.side and bench_slot>=0:
		count+=1
		if index>=bench_slot: index+=1
	# Соседи освобождают место, пока выбранная форма ещё летит на скамейку.
	if choice.landing!=null and choice.target==null and u.side==choice.side: count+=1
	if deployment.active() and !u.side: count+=1
	return Vector2(bench_x(index,count),132 if u.side else BENCH.get_center().y)

func card_width(u):
	var width=lerpf(95,spacing(lane_count())-LANE_GAP,u.wide) if u.wide>0.0 else 95.0
	return width*flights.styles.squash(u).x*flights.crystal.squash(u)*flights.coin.squash(u)*heals.squash(u)*fury.squash(u)*entrance.scale_of(u).x*places.scale_of(u)*crowd.scale_of(u).x*shield.squash(u)*parts.plate.squash(u)*fold(u)

func unit_height(u):
	return lerpf(BENCH_HEIGHT,BATTLE_HEIGHT,u.wide)*flights.styles.squash(u).y*flights.crystal.squash(u)*flights.coin.squash(u)*heals.squash(u)*fury.squash(u)*entrance.scale_of(u).y*places.scale_of(u)*crowd.scale_of(u).y*shield.squash(u)*parts.plate.squash(u)*fold(u)

func can_enter(u):
	return !busy and u.side==0 and game.can_enter(u)

func at(p,side=-1):
	for u in game.units:
		if side!=-1 and side!=u.side: continue
		if entrance.hidden(u): continue
		# При ударе бойца можно открыть по ПКМ там, где он сейчас виден.
		var center=unit_center(u) if busy else u.pos
		var d=(p-center).abs()
		if d.x<card_width(u)*.5+2 and d.y<unit_height(u)*.5+3: return u
		if badge_at(u,u,p,center)>=0: return u
	return null

# Карта в руке модели, но на экране ещё в очереди заклинаний или в колоде.
func away(i):
	return spells.holds(i) or flights.undrawn(hand[i])

# Заклинания из очереди временно покидают руку, остальные карты смыкаются.
func hand_slot(i):
	var slot=i
	for j in i:
		if away(j): slot-=1
	return slot

func hand_count():
	return hand_slot(hand.size())

func hand_x(i,open,count=hand_count()):
	return slot_x(hand_slot(i),open,count)

func slot_x(slot,open,count):
	var spacing=minf(127 if open else 110,690.0/maxi(count-1,1))
	return 640+(slot-(count-1)*.5)*spacing

# При смене раунда до добора рука лежит прежним веером.
func laid_count():
	return intro.hands[0] if intro and !intro.draw_started(0) else hand_count()

func pick_hand(p):
	if hover>=0 and hover<hand.size() and !away(hover) and p.y<area.end.y-161:
		var dx=p.x-hand_x(hover,true,laid_count())
		if absf(dx)<119 and p.y>=area.end.y-HAND_HOVER_HEIGHT: return hover
		# Над обычной границей удерживаем карту только на пути к щитку.
		var badge=hand[hover].badge_center(0)*.72
		var height=area.end.y-189-p.y
		if dx>=maxf(12,height*.45-18) and dx<=badge.x+18 and height<=-badge.y+18:
			return hover
	if p.y<area.end.y-(161 if hover>=0 else 56): return -1
	var nearest=-1
	var dist=130.0 if hover>=0 else 69.0
	var count=laid_count()
	var slot=0
	for i in hand.size():
		# Ещё летящая из колоды карта не выбирается.
		if away(i) or (intro and i>=intro.hands[0] and intro.draw_progress(0)<1): continue
		var dx=absf(p.x-slot_x(slot,hover>=0,count))
		slot+=1
		if dx<dist:
			dist=dx
			nearest=i
	return nearest

# Карта руки там, где она сейчас нарисована, в том числе на лету из колоды.
func drawn_card(p):
	var top=null
	for c in hand:
		if !c.visible or c.face_down or (top!=null and c.z_index<top.z_index): continue
		if Rect2(-173,-250,346,504).has_point(c.to_local(to_global(p))): top=c
	return top

# Просмотр во время эффектов: ищем карту по тому, что видно на экране.
func inspect_at(p):
	var shown=[swap.card_at(to_global(p)) if swap.active() else null,deployment.card_at(to_global(p)),hand_burn.card_at(to_global(p)),drawn_card(p)]
	if spells.preview.visible and Rect2(-173,-250,346,504).has_point(spells.preview.to_local(to_global(p))): shown.push_front(spells.preview)
	for c in shown:
		if c!=null and !c.face_down:
			inspect.emit(c.card_id,c.current,c.grants)
			return
	var unit=at(p)
	if unit!=null:
		inspect_unit.emit(unit)
		return
	var icon=spells.icon_at(p)
	if icon>=0:
		inspect.emit(spells.shown_kind(spells.queue()[icon]),null,spells.queue()[icon].get("grants",[]))
		return
	var flung=recalls.unit_at(p)
	if flung!=null:
		inspect_unit.emit(flung)
		return
	for item in departing:
		var d=(p-item.unit.pos).abs()
		if d.x<card_width(item.unit)*.5 and d.y<unit_height(item.unit)*.5:
			inspect_unit.emit(item.unit)
			return
	var leaving=unit_cut.unit_at(p)
	if leaving!=null:
		inspect_unit.emit(leaving)
		return
	# Погибшие уже ушли из модели, но ещё видны.
	var fallen=crumble.entries.map(func(e): return e.unit)
	if intro and intro.elapsed<RoundIntro.BREAK_END: fallen=fallen+intro.expiring
	for old in fallen:
		var d=(p-old.pos).abs()
		if d.x<card_width(old)*.5 and d.y<unit_height(old)*.5:
			inspect.emit(old.card_id)
			return

func update_focus():
	var previous=hover
	hover=-1 if drag!=null or replacement!=null or picker.active() or choice.visible or mulligan.visible or game.ending else pick_hand(pointer)
	if previous!=hover: dirty=true
	focus=at(pointer) if hover<0 and drag==null and replacement==null and !picker.active() and (!busy or waiting_for_opponent()) else null

func waiting_for_opponent():
	return busy and !intro and game.priority==1 and (settling or opponent_wait>0 or formation_motion!=null or game.phase==MatchState.Phase.RESPONSE)

func update_indicators(delta):
	var side=game.priority if !game.ending and (!busy or waiting_for_opponent()) else -1
	if side!=active_side:
		active_side=side
		pulse=.55 if side>=0 else 0.0
		dirty=true
	if pulse>0:
		pulse=maxf(0,pulse-delta)
		# В ритме пульса меняется только прозрачность двух ореолов.
		initiative_light.self_modulate.a=.28+.48*sin(PI*pulse/.55)
	var show_result=!busy and !game.ending and (tab_held or pointer.distance_to(EYE)<33)
	spells.preview.modulate.a=0.0 if show_result else 1.0
	swap.modulate.a=spells.preview.modulate.a
	picker.modulate.a=spells.preview.modulate.a
	deployment.modulate.a=spells.preview.modulate.a
	if show_result and (dirty or prediction==null):
		prediction=game.forecast()
		dirty=true
	elif !show_result and prediction!=null:
		prediction=null
		dirty=true

func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		tab_held=false
		pointer=Vector2(-500,-500)
		dirty=true

func _process(delta):
	if surrendered:
		end_screen.advance(delta)
		return
	flights.advance(delta)
	shield.advance(delta)
	flights.crystal.advance()
	flights.coin.advance()
	heals.advance(delta)
	fury.advance(delta)
	ram.advance(delta)
	deck_boost.advance(delta)
	hand_burn.advance(delta)
	prices.advance(delta)
	entrance.advance(delta)
	places.advance(delta)
	recalls.advance(delta)
	advance_departing(delta)
	crowd.advance(delta)
	chains.advance(delta)
	crumble.advance(delta)
	unit_cut.advance(delta)
	fizzle.advance(delta)
	toss.advance(delta)
	update_turn(delta)
	update_prices()
	# Рука отзывается и во время эффектов, даже если мышь стоит на месте.
	if busy:
		update_focus()
		# Очередь двигается сама, поэтому значок под неподвижной мышью проверяем заново.
		if spells.selected<0 and spells.casting==null: spells.hover(pointer)
	swap.advance(delta)
	picker.advance(delta)
	deployment.advance(delta)
	update_indicators(delta)
	stun_fx.advance(delta)
	animate_zone(delta)
	if striker!=null:
		impact_age+=delta
		dirty=true
	if timeout>0 and timeout<=delta: dirty=true
	timeout-=delta
	var k=1-exp(-delta*20)
	# Считаем веер один раз. У карт в очереди и ещё не вышедших из колоды места нет.
	var count=0 if mulligan.visible else laid_count()
	var slot=-1
	var opened=hover>=0 and prediction==null
	for i in 0 if mulligan.visible else hand.size():
		var c=hand[i]
		c.playable=can_play(c) and !game.reserved(i)
		if flights.undrawn(c):
			c.hide()
			continue
		if spells.holds(i):
			# Вернувшись, карта вылетит в руку из своего значка.
			c.hide()
			c.aura=0.0
			c.position=Vector2(640,400)
			c.scale=Vector2.ONE*.15
			continue
		if !intro: c.show()
		c.modulate.a=1.0-spells.morph if is_same(drag,c) else 1.0
		var old_aura=c.aura
		c.aura=Card.fade_aura(c.aura,c.playable,delta)
		if intro and !intro.draw_started(0) and i>=count: continue
		slot+=1
		var a=(slot-(count-1)*.5)/maxf(1,count*.5)
		var shift=signi(i-hover)*53 if opened else 0
		var dest=Vector2(slot_x(slot,opened,count)+shift,area.end.y+38+a*a*10)
		var angle=a*.068
		var zoom=.38
		c.z_index=hand_layer(i)
		if intro and i>=intro.hands[0]:
			var progress=intro.draw_progress(0)
			if progress<1:
				c.z_index=card_draw.z_index+1
				card_draw.place(c,0,progress,DECK_POS[0],dest,angle,zoom)
				if progress>=card_draw.PAUSE-.001: prices.begin(c)
				continue
			card_draw.finish(c,0)
		var fetched=flights.fetch_of(c)
		if fetched!=null and fetched.cheaper:
			var progress=flights.cheap_progress(fetched)
			c.z_index=card_draw.z_index+1
			card_draw.place(c,0,progress,DECK_POS[0],dest,angle,zoom,fetched)
			if progress>=card_draw.PAUSE-.001: prices.begin(c)
			halos.queue_redraw()
			continue
		if fetched!=null:
			c.position=flights.fetch_pos(fetched,dest)
			c.scale=Vector2.ONE*flights.fetch_zoom(fetched,zoom)
			c.rotation=lerpf(0.0 if fetched.has("from") else -.16,angle,flights.fetch_progress(fetched))
			halos.queue_redraw()
			continue
		# Полёт через центр могли прервать на рубашке, например сдачей.
		if c.face_down:
			c.face_down=false
			c.skew=0.0
		if opened:
			angle=a*.19
			dest.y=area.end.y-46+a*a*50
			zoom=.47
		if (opened and hover==i) or is_same(drag,c):
			dest=pointer if is_same(drag,c) else Vector2(slot_x(slot,true,count),area.end.y-189)
			zoom=.53 if is_same(drag,c) else .72
			angle=0
			c.z_index=60
		if old_aura!=c.aura or c.position.distance_squared_to(dest)>.001 or absf(c.rotation-angle)>.0001 or absf(c.scale.x-zoom)>.0001:
			halos.queue_redraw()
		c.position=c.position.lerp(dest,k)
		c.rotation=lerpf(c.rotation,angle,k)
		c.scale=c.scale.lerp(Vector2.ONE*zoom,k)
	if intro: animate_enemy_draw()
	for u in game.units:
		var old_aura=u.aura
		var highlight=u.side==0 and u.lane<0 if replacement!=null else can_enter(u) and !is_same(drag,u)
		if spells.selected>=0: highlight=spells.accepts(u)
		if picker.active(): highlight=picker.accepts(u)
		u.aura=Card.fade_aura(u.aura,highlight,delta)
		if old_aura!=u.aura: halos.queue_redraw()
		if stun_fx.holding(u): continue
		if formation_motion!=null and formation_units.any(func(unit): return is_same(unit,u)): continue
		if intro and intro.expiring and intro.elapsed<RoundIntro.BREAK_END: continue
		if (crumble.blocking() or unit_cut.blocking()) and !is_same(drag,u): continue
		if places.move(u): continue
		var dest=pointer if is_same(drag,u) else destination(u)
		var wide=1.0 if u.lane>=0 or in_duel(u) or (is_same(drag,u) and DROP_ZONE.has_point(pointer)) else 0.0
		if u.pos.distance_squared_to(dest)>.001 or absf(u.wide-wide)>.0001: dirty=true
		u.pos=u.pos.lerp(dest,k)
		u.wide=lerpf(u.wide,wide,k)
	if dirty:
		queue_redraw()
		initiative_light.queue_redraw()
		mist.queue_redraw()
		shield.refresh()
		parts.plate.refresh()
		parts.queue_redraw()
		badges.queue_redraw()
		spells.queue_redraw()
		halos.queue_redraw()
		dirty=false
	update_end_screen(delta)

# Итог показываем только после того, как доиграли удары и эффекты.
func update_end_screen(delta):
	if !game.ending:
		if end_screen.visible: end_screen.close()
	elif end_screen.visible:
		end_screen.advance(delta)
	elif !busy and !intro and striker==null and spells.resolving_spell==null and spells.casting==null and !impact_pending():
		cancel()
		warning.modulate.a=0
		end_screen.open(game.ending)

# Сдаться можно в любой момент: незаконченные анимации обрываются, сразу виден итог.
func surrender():
	if game.ending: return
	surrendered=true
	stop_combat_motion()
	card_draw.clear()
	cancel()
	spells.clear()
	flights.clear()
	heals.clear()
	fury.clear()
	ram.clear()
	deck_boost.clear()
	hand_burn.clear()
	prices.clear()
	unit_cut.clear()
	fizzle.clear()
	toss.clear()
	entrance.clear()
	places.clear()
	crowd.clear()
	departing.clear()
	recalls.clear()
	swap.clear()
	deployment.clear()
	choice.hide()
	if mulligan.visible:
		mulligan.hide()
		for c in hand: c.hide()
	intro=null
	busy=false
	prediction=null
	active_side=-1
	opponent_wait=0.0
	warning.modulate.a=0
	game.finish("Поражение")
	end_screen.open(game.ending)
	queue_redraw()

# Есть ли у игрока начатое действие, которое отменяет Esc.
func can_cancel():
	if choice.visible: return choice.can_cancel()
	if busy or mulligan.visible or game.ending: return false
	return drag!=null or replacement!=null or picker.active() or spells.selected>=0 or spells.pressed>=0 or !game.pending.is_empty()

func handle_end_screen(e):
	if e is InputEventKey:
		if e.keycode==KEY_TAB and !e.pressed: tab_held=false
		if e.keycode==KEY_SPACE and e.pressed and !e.echo and end_screen.finished():
			leave_requested.emit()
	elif e is InputEventMouse:
		end_screen.pointer=to_local(e.position)

func cancel():
	dirty=true
	spells.clear_selection()
	swap.close()
	picker.close()
	swap_ready=false
	replacement=null
	bench_slot=-1
	fight_slot=-1
	drag=null
	hover=-1
	focus=null

func can_play(c):
	return !busy and !picker.active() and (replacement==null or c==replacement) and game.can_play(c.data)

func play(c):
	if !DROP_ZONE.has_point(pointer): return
	if c.spell:
		var slot=hand.find(c)
		if !spells.can_pick(slot): return
		sounds.play("spell_play")
		spells.select_card(slot)
		return
	if !game.affordable(c.data):
		tell(Lang.t("Недостаточно энергии"))
		return
	if game.needs_replacement(0) and can_play(c):
		replacement=c
		sounds.play("card_play")
		swap.open(hand.find(c))
		dirty=true
		return
	if bench_slot>=0 and can_play(c):
		sounds.play("card_play")
		commit_card(c,null)

func finish_choice(index,target,side,form):
	busy=false
	cancel()
	if spells.choosing!=null:
		spells.finish_choice(form)
		return
	if form>=0: deploy(index,target,side,form)

# Боец выходит на поле. При замене прежний раскалывается на том же месте.
func deploy(index,target,side,form=-1,chosen=[]):
	busy=false
	cancel()
	swap.landing=target.pos if target!=null else null
	var played=game.play(index,target,side,form,chosen)
	swap.landing=null
	if played:
		if target!=null: swap.destroy(target)
		if side: enemy_summon_round=game.turn
		if form>=0: tell(Lang.t("Соперник выбрал %s" if side else "Выбран %s")%Card.Catalog.title(game.card_data(form)))
		else: tell(Lang.t("Соперник заменил бойца" if side else "Боец заменён"))
	elif side:
		pass_side(1)
		return
	schedule_turn()

func commit_card(c,target):
	var options=game.Abilities.choices(c.data)
	if options and can_play(c):
		busy=true
		cancel()
		choice.open(hand.find(c),target,0,options)
		return
	var rule=game.Abilities.chosen_rule(c.data)
	if rule!=null and can_play(c) and game.chosen_options(rule,0,target):
		var index=hand.find(c)
		cancel()
		picker.open(index,target,rule)
		return
	if target!=null:
		busy=true
		swap.drop(target)
		return
	if !can_play(c): return
	# Карта сначала показывается в центре, боец выходит после перелёта.
	var index=hand.find(c)
	cancel()
	busy=true
	deployment.open(index)

# Цели выбраны: боец выходит на поле, на полной скамейке — через замену.
func finish_pick(index,target,chosen):
	cancel()
	if target!=null:
		busy=true
		swap.open(index)
		swap.chosen=chosen
		swap.drop(target)
		return
	swap.landing=picker.CENTER
	var played=game.play(index,null,0,-1,chosen)
	swap.landing=null
	if played:
		sounds.play("unit_land")
		schedule_turn()

func place(u):
	if u.side:
		if FOE_BENCH.has_point(pointer) and u.forced:
			game.challenge(game.unit_at_lane(0,u.lane),null)
		elif fight_slot>=0 and !u.forced:
			if game.challenge(game.unit_at_lane(0,fight_slot),u): grab(u)
			else: reject(Lang.t("Нужна Уязвимость или Выбор противника"))
		return
	if BENCH.has_point(pointer) and u.lane>=0:
		game.return_to_bench(u)
	elif fight_slot>=0:
		if !game.enter_combat(u,fight_slot):
			reject(Lang.t("Этот боец не может занять выбранную позицию"))

func action():
	if busy: return "Ход соперника" if waiting_for_opponent() else "…"
	if game.ending: return "В меню"
	if picker.active():
		if picker.targets: return "Подтвердить"
		return "Выбрать цель" if picker.ally else "Без целей"
	if replacement!=null or spells.selected>=0: return "Выбрать цель"
	if spells.over_board(): return "Играть"
	if game.phase==MatchState.Phase.RESPONSE:
		if game.pending or game.burst_response: return "Подтвердить"
		if game.in_combat() and game.priority==game.round_owner and (!game.stack or game.stack.back().side==0): return "Начать бой"
		return "Пропустить"
	if game.defending:
		if game.group(0,true): return "Блокировать"
		return "Подтвердить" if game.pending else "Не блокировать"
	if game.group(0,true): return "Атаковать"
	if game.pending: return "Подтвердить"
	return "Завершить раунд" if game.passed else "Пас"

func status_text():
	if spells.resolving_spell!=null: return Lang.t("Применение заклинания")
	if waiting_for_opponent(): return Lang.t("Ход соперника")
	if hover>=0 and hand[hover].spell and !game.enough_targets(hand[hover].data,0):
		return Lang.t("Нет подходящих целей")
	if game.phase==MatchState.Phase.RESPONSE: return Lang.t("Ход соперника" if busy else "Можно ответить быстрым или взрывным заклинанием")
	if drag is Dictionary and drag.side:
		if drag.forced: return Lang.t("Верните врага на скамейку, чтобы снять блок")
		if game.Abilities.has_skill(drag,"Уязвимость"): return Lang.t("Поставьте уязвимого врага напротив любого атакующего")
		return Lang.t("Поставьте врага напротив бойца с выбором противника")
	if fight_slot>=0 and drag is Dictionary:
		if game.defending and !game.valid_block_slot(drag,fight_slot): return Lang.t("Этот блок недоступен")
		var occupant=game.unit_at_lane(0,fight_slot)
		if occupant!=null and !is_same(occupant,drag):
			return Lang.t("Поменять местами" if drag.lane>=0 else "Позиция уже занята")
		if game.defending: return Lang.t("Блок против атакующего № %d")%(fight_slot+1)
	if swap_ready: return Lang.t("Скамейка заполнена • Отпустите карту, чтобы заменить бойца")
	if striker!=null: return Lang.t("Бой")
	if game.can_attack(0) and game.group(0,true) and game.group(1).any(func(u): return game.Abilities.has_skill(u,"Уязвимость")):
		return Lang.t("Перетащите уязвимого врага напротив любого атакующего")
	if game.group(0,true).any(game.can_challenge): return Lang.t("Перетащите врага напротив бойца с выбором противника")
	if timeout>0: return hint
	if game.defending: return Lang.t("Атака соперника")
	if !game.attack_available: return Lang.t("Ваша инициатива • Жетон атаки потрачен")
	return Lang.t("Ваша инициатива • Атакует соперник" if game.round_owner else "Ваша инициатива • Ваша атака")

func reputation_pos(side):
	return Vector2(111,300 if side else 500)

func recoil():
	var decay=exp(-impact_age*16.0)
	return strike_direction*(12.0*sin(impact_age*39.0)*decay)+strike_direction.orthogonal()*(5.0*sin(impact_age*117.0)*decay)

func apply_hit():
	impact_age=0.0
	trail=0
	dirty=true
	# В поединке заклинание срабатывает в момент касания.
	if duelists:
		overflow_hit=0
		sounds.play("unit")
		game.resolve_next()
		return
	var target_side=1-striker.side
	var before=game.displayed_hp(target_side)
	game.Combat.impact(game,striker,victim,mutual)
	overflow_hit=before-game.displayed_hp(target_side)-ram.fresh() if victim!=null else 0
	# Удар с излишком Пробивания звучит одной записью: и по бойцу, и по Репутации.
	sounds.play("nexus" if victim==null else "overwhelm" if overflow_hit>0 else "unit")
	struck.emit(striker.lane,target_side,victim==null)
	dirty=true

func in_duel(u):
	return duelists.any(func(v): return is_same(u,v))

# Тот же бой, но один на один: бойцы по очереди выходят в ряды и бьют друг друга.
func duel(ally,enemy):
	# Скамейка смыкается, только когда её боец уже выходит.
	for unit in [ally,enemy]:
		duelists.append(unit)
		formation_motion=create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		queue_formation_move(formation_motion,unit)
		await formation_motion.finished
	formation_motion=null
	formation_units.clear()
	await get_tree().create_timer(DUEL_PAUSE,false).timeout
	if surrendered or !in_duel(ally): return
	if ally.power>0 or enemy.power>0: await strike(ally,enemy)
	else: game.resolve_next()

# Выжившие возвращаются на скамейку, как после обычного боя.
func end_duel():
	duelists.clear()
	dirty=true

# Дальний край ряда соперника напротив бойца: сюда приходит удар по Репутации.
func far_rail(u):
	return Vector2(destination(u).x,FIGHT.end.y if u.side else FOE_FIGHT.position.y)

func strike(u,opponent,both=true):
	mutual=both
	striker=u
	victim=opponent
	impact_age=1.0
	var start=destination(u)
	strike_direction=Vector2.DOWN if u.side else Vector2.UP
	var reach=BATTLE_HEIGHT*.5+RIM
	if opponent==null:
		# Stay in the game.attacker's lane and strike the far rail of the opposing row.
		contact=far_rail(u)
	else:
		contact=start.lerp(destination(opponent),.5)
	var travel=contact-start-strike_direction*reach
	if opponent!=null and !mutual: travel*=2
	strike_motion=Strike.animate(self,travel,opponent==null)
	await strike_motion.finished
	strike_motion=null
	striker=null
	victim=null
	dirty=true

func draw_impact():
	if striker==null or impact_age>=IMPACT_TIME: return
	draw_burst(contact,victim==null)
	# Излишек Пробивания бьёт по краю ряда так же, как удар без защитника.
	if victim!=null and overflow_hit>0: draw_burst(far_rail(striker),true)

func draw_burst(point,direct):
	var t=impact_age/IMPACT_TIME
	var fade=1.0-t
	var light=Color("ffd478")
	var radius=1.0-fade*fade
	if direct:
		var span=Vector2(32+65*radius,0)
		draw_line(point-span,point+span,Color(light,fade*.38),12*fade,true)
		draw_line(point-span,point+span,Color(WHITE,fade),3,true)
	draw_circle(point,37*fade,Color(WHITE,fade*fade*.77),true,-1,true)
	draw_arc(point,8+75*radius,0,TAU,48,Color(light,fade*fade),3,true)
	for i in 20:
		var axis=Vector2.from_angle(i*2.39996+strike_direction.angle())
		var pos=point+axis*(10+radius*(40+i%5*13))+Vector2.DOWN*24*t*t
		draw_line(pos,pos+axis*fade*(9+i%4*5),Color(WHITE if i%3==0 else light,fade),2.6*fade,true)

func impact_pending():
	return flights.creating() or !flights.impacts.is_empty() or shield.blocking() or crumble.active() or parts.plate.blocking() or !stun_fx.hits.is_empty() or !heals.active.is_empty() or fury.blocking() or ram.blocking() or flights.styles.silencing() or flights.styles.blocking()

func confirm():
	if busy or replacement!=null or spells.selected>=0: return
	if picker.active():
		picker.confirm()
		return
	dirty=true
	if game.ending:
		leave_requested.emit()
		return
	spells.clear_selection()
	if game.phase==MatchState.Phase.RESPONSE:
		if game.pending: game.confirm_spells(0)
		else: game.skip_response(0)
	elif game.phase==MatchState.Phase.BLOCK:
		game.confirm_blocks(0)
	elif game.phase==MatchState.Phase.ACTION:
		if !game.group(0,true):
			if !game.pending:
				pass_side(0)
				return
			game.confirm_spells(0)
		else:
			if !game.declare_attack(0): return
			if !await await_entrance(): return
			var defenders=game.group(1)
			Opponent.block(game)
			await animate_opponent_formation(defenders)
			enemy_spell_response()
			game.confirm_blocks(1)
	await continue_exchange()

func enemy_spell_response():
	if !game.stack or game.stack.back().side!=0: return
	var targets=game.group(0,true)+game.group(0)
	for target in targets:
		if target.life>0 and !target.stunned:
			if game.play(game.enemy_hand.find(Card.Catalog.LOW_BLOW),target,1): sounds.play("spell_play")
			return

func continue_exchange():
	busy=true
	if game.phase==MatchState.Phase.RESPONSE and game.priority==1:
		await get_tree().create_timer(.65,false).timeout
		if surrendered: return
		enemy_spell_response()
		if game.pending: game.confirm_spells(1)
		else: game.skip_response(1)
		dirty=true
	if game.phase==MatchState.Phase.RESPONSE:
		busy=false
		tell(Lang.t("Ваш ответ"))
		return
	while game.phase==MatchState.Phase.RESOLVING and !game.ending:
		var entry=game.stack.back()
		spells.resolving_spell=entry
		dirty=true
		if game.fizzles(entry):
			fizzle.start(entry,spells.damage_origin(entry))
			while fizzle.blocking():
				await get_tree().process_frame
				if !is_same(spells.resolving_spell,entry): return
			game.resolve_next()
			spells.resolving_spell=null
			dirty=true
			continue
		await get_tree().create_timer(SPELL_HIGHLIGHT,false).timeout
		if !is_same(spells.resolving_spell,entry): return
		if game.card_data(entry.kind).has("coin"):
			toss.start(entry,spells.damage_origin(entry),game.flip_coin(entry))
			while toss.blocking():
				await get_tree().process_frame
				if !is_same(spells.resolving_spell,entry): return
		if game.awaiting_offer(entry):
			var decision=-1
			if !entry.side: decision=Card.Catalog.ACCEPT if Opponent.accepts(game,entry,enemy_summon_round==game.turn) else Card.Catalog.REFUSE
			choice.open_offer(entry,decision)
			while choice.visible:
				await get_tree().process_frame
				if !is_same(spells.resolving_spell,entry): return
		spells.launch_damage(entry)
		while flights.has_effects_from(entry):
			await flights.damage_arrived
			if !is_same(spells.resolving_spell,entry): return
		var pair=game.affected(entry) if game.card_data(entry.kind).has("duel") else []
		if pair:
			await duel(pair[0],pair[1])
			if !is_same(spells.resolving_spell,entry): return
		else: game.resolve_next()
		dirty=true
		while flights.has_effects_from(entry) or impact_pending() or places.blocking() or unit_cut.blocking():
			await get_tree().process_frame
			if !is_same(spells.resolving_spell,entry): return
		if duelists:
			end_duel()
			await get_tree().create_timer(.36,false).timeout
			if !is_same(spells.resolving_spell,entry): return
		spells.resolving_spell=null
		dirty=true
	if game.ending:
		busy=false
		return
	if game.phase!=MatchState.Phase.LOCKED:
		busy=false
		tell(Lang.t("Очередь разыграна"))
		schedule_turn()
		return
	var pairs=game.prepare_combat()
	if game.phase==MatchState.Phase.STRIKES:
		busy=true
		await get_tree().create_timer(.30,false).timeout
		for pair in pairs:
			if surrendered: return
			if !game.engage(pair[0],pair[1]):
				# Атакующего вернули в руку: следующая пара ждёт конца полёта.
				while flights.creating() and !surrendered: await get_tree().process_frame
				continue
			for step in game.Combat.steps(pair[0],pair[1]):
				if surrendered: return
				if game.Combat.can_strike(step): await strike(step[0],step[1],step[2])
				while (fury.blocking() or ram.blocking()) and !surrendered: await get_tree().process_frame
				while flights.creating() and !game.ending: await get_tree().process_frame
		# Keep lane indices stable even when an earlier pair was defeated.
		if game.units.any(func(u): return u.life<=0):
			await get_tree().create_timer(.24,false).timeout
		while crumble.active() and !surrendered: await get_tree().process_frame
		if surrendered: return
		for unit in game.remove_overflow(): dismiss(unit)
		while (crumble.blocking() or unit_cut.blocking()) and !surrendered: await get_tree().process_frame
		if surrendered: return
		game.finish_combat()
		dirty=true
		await get_tree().create_timer(.36,false).timeout
		busy=false
		dirty=true
		if game.ending: return
	schedule_turn()

func hovered_control(p):
	if p.distance_to(BUTTON)<66: return 1
	if p.distance_to(DECK_POS[1])<50: return 2
	if p.distance_to(DECK_POS[0])<50: return 3
	return 0

func activate_button():
	if busy or drag!=null or spells.pressed>=0: return
	if picker.active():
		picker.confirm()
		return
	if spells.selected>=0 or replacement!=null: return
	cancel()
	confirm()

func handle(e):
	if choice.visible:
		if e is InputEventKey and e.keycode==KEY_TAB and !e.pressed: tab_held=false
		if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_RIGHT:
			var shown=choice.card_at(e.position)
			if shown!=null and !shown.face_down: inspect.emit(shown.card_id,shown.current,shown.grants)
			return
		choice.handle(e)
		return
	if mulligan.visible:
		mulligan.handle(e)
		return
	if end_screen.visible:
		handle_end_screen(e)
		return
	if e is InputEventKey and e.keycode==KEY_TAB:
		tab_held=e.pressed
		return
	if busy:
		if !(e is InputEventMouse): return
		var next_point=to_local(e.position)
		if hovered_control(pointer)!=hovered_control(next_point): dirty=true
		pointer=next_point
		update_focus()
		if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_RIGHT:
			if hover>=0: inspect.emit(hand[hover].card_id,hand[hover].current,hand[hover].grants)
			else: inspect_at(to_local(e.position))
		return
	if picker.active():
		handle_picker(e)
		return
	if e is InputEventKey and e.pressed and !e.echo:
		if e.keycode==KEY_SPACE:
			activate_button()
			return
		if e.keycode==KEY_ESCAPE and spells.escape(): return
		if e.keycode==KEY_ESCAPE: cancel()
		if game.can_attack(0) and drag==null and replacement==null and spells.selected<0:
			if e.physical_keycode==KEY_A:
				for u in game.group(0): game.enter_combat(u)
				dirty=true
			if e.physical_keycode==KEY_S:
				for u in game.group(0,true): game.return_to_bench(u)
				dirty=true
		return
	if !(e is InputEventMouse): return
	var next=to_local(e.position)
	if e is InputEventMouseButton or hovered_control(pointer)!=hovered_control(next):
		dirty=true
	# Значок рисует spell_controls. На поле меняется только надпись «Играть».
	if spells.dragging() and DROP_ZONE.has_point(pointer)!=DROP_ZONE.has_point(next):
		dirty=true
	pointer=next
	if replacement==null and drag==null and spells.handle(e): return
	if replacement!=null:
		if e is InputEventMouseButton and e.pressed:
			if e.button_index==MOUSE_BUTTON_RIGHT: cancel()
			elif e.button_index==MOUSE_BUTTON_LEFT:
				# Щелчок по самой карте возвращает её в руку, промах ничего не меняет.
				var target=swap.pick(pointer)
				if target!=null: commit_card(replacement,target)
				elif swap.hit(pointer): cancel()
		return
	var old_bench=bench_slot
	var old_fight=fight_slot
	var old_swap=swap_ready
	update_slots()
	if old_bench!=bench_slot or old_fight!=fight_slot or old_swap!=swap_ready: dirty=true
	update_focus()
	if !(e is InputEventMouseButton): return
	if e.button_index==MOUSE_BUTTON_RIGHT and e.pressed:
		if drag!=null: cancel()
		elif hover>=0: inspect.emit(hand[hover].card_id,hand[hover].current,hand[hover].grants)
		elif focus!=null: inspect_unit.emit(focus)
		return
	if e.button_index!=MOUSE_BUTTON_LEFT: return
	if e.pressed:
		if pointer.distance_to(BUTTON)<66:
			activate_button()
			return
		if game.ending: return
		if hover>=0:
			var c=hand[hover]
			if c.spell:
				if !spells.can_pick(hover): return
				drag=c
				sounds.play("hand_grab")
				update_focus()
				return
			if game.phase!=MatchState.Phase.ACTION or game.pending or game.group(0,true):
				reject(Lang.t("Сначала завершите текущее действие"))
				return
			drag=c
			sounds.play("hand_grab")
		elif focus!=null and focus.side==1 and game.can_attack(0) and (focus.forced or game.group(0,true).any(func(a): return game.can_force(a,focus))):
			drag=focus
		elif focus!=null and focus.side==0:
			if game.phase==MatchState.Phase.RESPONSE:
				reject(Lang.t("Расстановка уже подтверждена"))
				return
			if game.pending and game.pending[0].speed=="Медленное":
				reject(Lang.t("Сначала разыграйте или отмените медленное заклинание"))
				return
			if focus.stunned:
				reject(Lang.t("Боец оглушён до конца раунда"))
				return
			if focus.lane>=0 and !game.can_arrange(focus): return
			if focus.lane<0 and !can_enter(focus):
				if !game.defending and !game.can_attack(0):
					reject(Lang.t("Жетон атаки недоступен"))
					return
				reject(Lang.t("Нет доступных позиций для блока" if game.defending else "Зона боя заполнена"))
				return
			drag=focus
	else:
		if drag is Card: play(drag)
		elif drag is Dictionary: place(drag)
		drag=null
	update_slots()
	update_focus()


# Пока выбирают цели, остальные действия недоступны.
func handle_picker(e):
	if e is InputEventKey:
		if e.pressed and !e.echo:
			if e.keycode==KEY_SPACE: activate_button()
			elif e.keycode==KEY_ESCAPE: cancel()
		return
	if !(e is InputEventMouse): return
	var next=to_local(e.position)
	if e is InputEventMouseButton or hovered_control(pointer)!=hovered_control(next):
		dirty=true
	pointer=next
	update_focus()
	if !(e is InputEventMouseButton) or !e.pressed: return
	if e.button_index==MOUSE_BUTTON_RIGHT: cancel()
	elif e.button_index==MOUSE_BUTTON_LEFT:
		if pointer.distance_to(BUTTON)<66:
			activate_button()
			return
		var target=picker.pick(pointer)
		if target!=null: picker.toggle(target)
		elif picker.hit(pointer): cancel()

func txt(s,x,y,n=16,c=WHITE,accent=false):
	var font=Card.Fonts.display if accent or s is int else Card.Fonts.body
	draw_string(font,Vector2(x-300,y+(font.get_ascent(n)-font.get_descent(n))*.5),str(s),HORIZONTAL_ALIGNMENT_CENTER,600,n,c)

func box(rect,fill,edge,r=8,w=1,animated=false):
	# Прозрачность при смене раунда зависит от длительности кадра.
	# Не сохраняем отдельный стиль для каждого промежуточного оттенка.
	var style=intro_style
	if !animated:
		var key=[fill,edge,r,w]
		if styles.has(key):
			draw_style_box(styles[key],rect)
			return
		style=StyleBoxFlat.new()
		styles[key]=style
	style.bg_color=fill
	style.border_color=edge
	style.set_corner_radius_all(r)
	style.set_border_width_all(w)
	draw_style_box(style,rect)

func ring(p,r,fill,edge,w=2):
	draw_circle(p,r,fill,true,-1,true)
	draw_circle(p,r,edge,false,w,true)

func back(p,zoom,angle=0.0):
	draw_set_transform(p,angle,Vector2.ONE*zoom)
	box(Rect2(-50,-71,100,142),INK,GOLD,8,2)
	box(Rect2(-44,-65,88,130),Color("193348"),Color("887858"),5)
	for size in [36,27,15]:
		draw_polyline([Vector2(0,-size*1.45),Vector2(size,0),Vector2(0,size*1.45),Vector2(-size,0),Vector2(0,-size*1.45)],GOLD,1.4,true)
	ring(Vector2.ZERO,16,INK,GOLD)
	txt("S",0,0,21,GOLD,true)
	draw_set_transform(Vector2.ZERO)

const DECK_POS=[Vector2(188,673),Vector2(1092,127)]
const DECK_BADGE=40

func deck_badge_center(side,index):
	var offset=index-(game.deck_factions[side].size()-1)*.5
	return DECK_POS[side]+Vector2(77 if side else -77,offset*48)

func deck_faction_at(point):
	for side in 2:
		for i in game.deck_factions[side].size():
			if point.distance_to(deck_badge_center(side,i))<=DECK_BADGE*.5:
				return game.deck_factions[side][i]
	return ""

func deck(side):
	var p=DECK_POS[side]
	var size=Vector2.ONE*DECK_BADGE
	for i in game.deck_factions[side].size():
		var icon=Card.Catalog.Factions.icon(game.deck_factions[side][i])
		draw_texture_rect(icon,Rect2(deck_badge_center(side,i)-size*.5,size),false)
	var count=intro.decks[side] if intro and !intro.draw_started(side) else game.decks[side].size()+flights.leaving_deck(side)
	# Колода светится, пока из неё выходит карта.
	var glow=sin(PI*clampf(intro.draw_progress(side)*2,0,1)) if intro else 0.0
	if glow>0: box(Rect2(p-Vector2(40,56),Vector2(80,112)).grow(6),Color.TRANSPARENT,Color(ROSE if side else SKY,glow),10,4,true)
	for j in range(0,count,8): back(p+Vector2(j*.15,j*.20),.78)
	box(Rect2(p.x-18,p.y+39,36,26),INK,GOLD)
	txt(count,p.x,p.y+52,16)
	if pointer.distance_to(p)<50: txt(Lang.t("В колоде"),p.x,p.y-71,14,GOLD)

func reserve_center(side,index):
	return Vector2(BUTTON.x-2+index*19,400+(-127 if side else 127))

func reputation_look(side):
	var value=prediction.displayed_hp[side] if prediction!=null else flights.visible_reputation(side,game.displayed_hp(side))
	return {"value":value,"size":30 if value<=-100 else 36,"tint":ROSE if side or value<=0 else SKY}

func resources(side):
	var dir=-1 if side else 1
	var y=400+dir*100
	var color=ROSE if side else SKY
	var p=reputation_pos(side)+flights.shake(side)+flights.coin.jolt(side)+ram.jolt(side)
	if striker!=null and (victim==null or overflow_hit>0) and side!=striker.side and impact_age<IMPACT_TIME:
		ring(p,52+impact_age*60,Color(ROSE,.4*(1-impact_age/IMPACT_TIME)),Color(ROSE,1-impact_age/IMPACT_TIME))
	ring(p,49,Color("122235"),color if active_side==side else EDGE,2)
	ring(p,43,INK,EDGE,1)
	var current=game.displayed_hp(side)
	var look=reputation_look(side)
	var health=look.value
	# Над тающим жетоном число рисует reputation_coin.gd.
	if flights.coin.landed(side)==null: txt(health,p.x,p.y,look.size,look.tint)
	var change=health-current if prediction!=null else 0
	if change:
		var tint=SKY if change>0 else ROSE
		box(Rect2(161,y-15,35,30),INK,tint,10)
		txt("%+d"%change,178.5,y,17,tint)
	txt(Lang.t("РЕПУТАЦИЯ"),111,y+dir*70,13,WHITE)
	txt(Lang.t("СОПЕРНИК" if side else "ВЫ"),111,y+dir*91,12,color)
	var spend=0
	var saved=0
	var paying=drag if drag is Card else null
	if spells.selected>=0 and spells.editing<0: paying=hand[spells.selected]
	elif spells.casting!=null and !spells.casting.side: paying=hand[spells.casting.index]
	if side==0 and paying!=null:
		var price=paying.data.energy-game.relief(paying.data,0)
		saved=mini(game.reserve[0],price) if paying.spell else 0
		spend=price-saved
	draw_set_transform(flights.crystal.jolt(side))
	var mana=game.mana[side]
	var reserve=flights.visible_reserve(side,game.reserve[side])
	if mulligan.visible: mana=0
	if intro:
		mana=intro.energy(side,mana)
		reserve=intro.saved(side,reserve)
		var glow=sin(PI*smoothstep(.46,1.24,intro.elapsed))
		box(Rect2(BUTTON.x-77,y-18+mini(0,dir*27),186,63),Color(SKY,.12*glow),Color(SKY,.6*glow),12,1,true)
	txt(mana,BUTTON.x-53,y,23,ROSE if spend>mana else SKY)
	for i in 10:
		box(Rect2(BUTTON.x-33+i*14,y-9,11,18),(GOLD if i>=mana-spend else SKY) if i<mana else INK,EDGE,3)
	for i in 3: ring(reserve_center(side,i),6,(WHITE if i>=reserve-saved else GOLD) if i<reserve else INK,GOLD,1)
	txt(Lang.t("ЭНЕРГИЯ"),BUTTON.x+16,y+dir*50,12,WHITE)
	draw_set_transform(Vector2.ZERO)

func stat_height(wide):
	return 26.0-2*wide

func stat_rail(inner,side,wide):
	var height=stat_height(wide)
	var top=inner.end.y-height if side else inner.position.y
	return Rect2(inner.position.x,top,inner.size.x,height)

func stat_cell(rail,wide,index):
	var width=lerpf(rail.size.x*.5,42,wide)
	var x=rail.get_center().x+(index-1)*width
	return Rect2(x,rail.position.y,width,rail.size.y)

func unit_stat_cell(u,index):
	var size=Vector2(card_width(u),unit_height(u))
	var inner=Rect2(unit_center(u)-size*.5,size).grow(RIM-UNIT_BORDER)
	return stat_cell(stat_rail(inner,u.side,u.wide),u.wide,index)

func draw_armor_cell(rect,side,radius):
	var a=rect.position
	var b=rect.end
	var points=unit_panel_points(rect,1-side,radius,1) if radius>0 else PackedVector2Array([a,Vector2(b.x,a.y),b,Vector2(a.x,b.y)])
	var uv=PackedVector2Array()
	for point in points: uv.append((point-a)/rect.size)
	draw_colored_polygon(points,GOLD)
	draw_polygon(points,[Color.WHITE],uv,ARMOR_PLATE)

func armor_tint(life,base):
	return Card.stat_color(life,base,Card.WHITE,Card.RAISED,ARMOR_LOWERED)

func draw_stat_rail(inner,side,wide,power,life,base,armored):
	var rail=stat_rail(inner,side,wide)
	var height=rail.size.y
	var top=rail.position.y
	var center=rail.get_center()
	if wide>0:
		draw_colored_polygon(unit_panel_points(rail,1-side),Color("987348"))
		var stripe=top+(height-6 if side else 6)
		draw_line(Vector2(rail.position.x,stripe),Vector2(rail.end.x,stripe),Color("ceab71"),3)
	for i in 2:
		var stat=stat_cell(rail,wide,i)
		var x=stat.get_center().x
		var fill=Color("9f263e") if i else Color("bc6013")
		var radius=maxf(0,INNER_RADIUS-(inner.size.x*.5-stat.size.x))
		if i and armored:
			draw_armor_cell(stat,side,radius)
		elif radius>0:
			draw_colored_polygon(unit_panel_points(stat,1-side,radius,i),fill)
		else:
			draw_rect(stat,fill)
		var value=life if i else power
		if i and armored:
			parts.plate.write(self,str(value),Vector2(x,center.y),21,armor_tint(value,base.y))
			continue
		var tint=Card.stat_color(value,base.y if i else base.x)
		txt(value,x,center.y,21,tint)
	draw_rect(Rect2(center.x-UNIT_BORDER*.5,top,UNIT_BORDER,height),GOLD)
	var seam=rail.position.y if side else rail.end.y
	draw_rect(Rect2(rail.position.x,seam-UNIT_BORDER*.5,rail.size.x,UNIT_BORDER),GOLD)

# One textured quad per active halo. The shader animates even on idle frames.
func draw_halos():
	for c in hand:
		if c.aura<=0: continue
		halos.draw_set_transform_matrix(c.transform)
		var kind=1.0 if c.spell else (.66 if c.data.factions.size()==2 else .33)
		halos.draw_texture_rect(white_pixel,Rect2(-220,-300,440,600),false,Color(1,1,kind,c.aura*c.modulate.a))
	halos.draw_set_transform_matrix(Transform2D.IDENTITY)
	for i in game.units.size():
		var u=game.units[i]
		var result=prediction.units[i] if prediction!=null else u
		if flights.visible_barrier(result): continue
		var strength=u.aura
		if strength<=0: continue
		var size=Vector2(card_width(u),unit_height(u))+Vector2.ONE*2*RIM
		var rect=Rect2(u.pos-size*.5,size).grow(16)
		halos.draw_texture_rect(white_pixel,rect,false,Color(size.x/255,size.y/255,0,strength))

func draw_defeated(u):
	var size=Vector2(card_width(u),unit_height(u))+Vector2.ONE*2*RIM
	var slot=Rect2(destination(u)-size*.5,size)
	var center=slot.get_center()
	var tint=Color(ROSE if u.side else SKY,.42)
	box(slot,Color("0b12219c"),tint,7)
	draw_dashed_line(slot.position+Vector2(9,9),slot.end-Vector2(9,9),Color(tint,.18),1,6)
	draw_dashed_line(slot.position+Vector2(size.x-9,9),slot.end-Vector2(size.x-9,9),Color(tint,.18),1,6)
	ring(center,19,INK,tint,1)
	for sign_x in [-1,1]:
		var axis=Vector2(8*sign_x,8)
		draw_line(center-axis,center+axis,Color("bfcadc"),3,true)

func draw_unit_effect(frame,rect,color):
	# Цвет вспышки меняется каждый кадр, поэтому не добавляем его в кеш стилей.
	var inset=(frame.size.x-rect.size.x)*.5
	unit_effect.set_corner_radius_all(maxi(0,UNIT_RADIUS-roundi(inset)))
	unit_effect.bg_color=color
	draw_style_box(unit_effect,rect)

# Скругляем только внешние углы, оставляя прямой стык портрета и характеристик.
func unit_panel_points(art,side,radius=INNER_RADIUS,column=-1):
	var points=PackedVector2Array()
	var corners=[art.position,Vector2(art.end.x,art.position.y),
		art.end,Vector2(art.position.x,art.end.y)]
	var steps=ceili(PI*.5*radius)
	for i in 4:
		var corner=corners[i]
		var touches_rail=i<2 if side==0 else i>=2
		if touches_rail or (column==0 and i in [1,2]) or (column==1 and i in [0,3]):
			points.append(corner)
			continue
		var center=corner+(art.get_center()-corner).sign()*radius
		for j in steps+1:
			var angle=PI+PI*.5*(i+float(j)/steps)
			points.append(center+Vector2.from_angle(angle)*radius)
	return points

func portrait_crop(unit,area_size):
	var size=portraits[unit.card_id].get_size()
	var crop=area_size*minf(size.x/area_size.x,size.y/area_size.y)
	var x=game.card_data(unit.card_id).get("portrait_x",.5)
	return Rect2(Vector2(clampf(size.x*x-crop.x*.5,0,size.x-crop.x),0),crop)

func draw_unit_portrait(art,source,side,portrait):
	var points=unit_panel_points(art,side)
	var uv=PackedVector2Array()
	var texture_size=portrait.get_size()
	for point in points:
		var pixel=source.position+(point-art.position)/art.size*source.size
		uv.append(pixel/texture_size)
	draw_polygon(points,[Color.WHITE],uv,portrait)

func skill_icons(u,landed=false):
	var keys=game.Abilities.innate(u).duplicate()
	# Щит показываем, только пока он не потрачен.
	keys.erase("Щит")
	keys.append_array(u.granted)
	keys.append_array(u.round_granted)
	if !landed and flights.pending_mark(u): keys.erase("Уязвимость")
	if flights.visible_barrier(u): keys.append("Щит")
	if u.silenced: keys.push_front("Безмолвие")
	if u.stunned and !stun_fx.applying(u): keys.push_front("Оглушение")
	if countdown_mark(u)!=null: keys.push_front(Card.Skills.COUNTDOWN)
	return keys

const BADGE_WIDTH=40.0
const BADGE_HEIGHT=26.0
const SKILL_STEP=26.0
# Плотные силуэты при одинаковом размере выглядят крупнее тонких.
const FIELD_ICON_SIZE={"Щит":17.0,"Выбор противника":17.5,"Стойкость":18.0,"Отсчёт":22.0}

func badge_rect(u,p,slots):
	var size=Vector2(BADGE_WIDTH+(slots-1)*SKILL_STEP,BADGE_HEIGHT)
	var edge=unit_height(u)*.5+RIM
	var center=p+Vector2(0,-edge if u.side else edge)
	return Rect2(center-size*.5,size)

func icon_rect(u,p,i,slots,key=""):
	var center=badge_rect(u,p,slots).get_center()+Vector2((i-(slots-1)*.5)*SKILL_STEP,0)
	var size=Vector2.ONE*FIELD_ICON_SIZE.get(key,19.0)
	return Rect2(center-size*.5,size)

func skill_slots(u):
	return 1+floori((card_width(u)-BADGE_WIDTH)/SKILL_STEP)

# Место эмблемы Уязвимости в плашке. Туда она и прилетает.
func mark_point(u):
	var keys=skill_icons(u,true)
	var slots=clampi(keys.size(),1,skill_slots(u))
	var i=clampi(keys.find("Уязвимость"),0,slots-1)
	return icon_rect(u,unit_center(u),i,slots).get_center()

# Место Щита в плашке с учётом того, что сам значок ещё в пути.
func shield_point(u):
	var keys=skill_icons(u)
	if !keys.has("Щит"): keys.append("Щит")
	var slots=mini(keys.size(),skill_slots(u))
	return icon_rect(u,unit_center(u),mini(keys.find("Щит"),slots-1),slots).get_center()

func badge_points(rect):
	var c=rect.get_center()
	var r=rect.size*.5
	var x=r.x-10
	return PackedVector2Array([c+Vector2(-x,-r.y),c+Vector2(x,-r.y),c+Vector2(r.x,0),
		c+Vector2(x,r.y),c+Vector2(-x,r.y),c-Vector2(r.x,0)])

# Общая плашка всегда выше свечения, цепей и накладок.
func draw_badges():
	for i in game.units.size():
		var u=game.units[i]
		var result=prediction.units[i] if prediction!=null else u
		if result.life<=0 or entrance.hidden(u): continue
		draw_skill_badge(u,unit_center(u),skill_icons(result),countdown_mark(result))
	for item in departing:
		if item.wait>0: draw_skill_badge(item.unit,unit_center(item.unit),skill_icons(item.unit),countdown_mark(item.unit))
	for u in crowd.badge_units(): draw_skill_badge(u,unit_center(u),skill_icons(u),countdown_mark(u))
	for entry in crumble.entries:
		if entry.age<crumble.SPLIT: draw_skill_badge(entry.unit,unit_center(entry.unit),skill_icons(entry.unit),countdown_mark(entry.unit))
	if intro:
		for unit in intro.expiring:
			if intro.elapsed<RoundIntro.LAND+.25:
				draw_skill_badge(unit,unit.pos,skill_icons(unit),countdown_mark(unit))
	flights.draw_docking(badges)

# Одно кольцо на бойца: ближайший из собственного отсчёта и наложенных эффектов.
# При смене раунда показываем прежнее число и меняем его в момент LAND.
func countdown_mark(unit):
	var source=unit
	var aging=false
	if intro and intro.elapsed<RoundIntro.COUNTDOWN_END:
		var old=intro.before(unit)
		if old!=null:
			source=old
			aging=true
		else:
			aging=intro.expiring.any(func(u): return is_same(u,unit))
	var turns=[]
	if source.has("countdown"): turns.append(source.countdown)
	for effect in source.delayed:
		if !flights.pending_delay(effect): turns.append(effect.turns)
	if turns.is_empty(): return null
	var mark={"number":turns.min(),"opacity":1.0,"grow":0.0}
	if aging:
		var progress=smoothstep(RoundIntro.LAND,RoundIntro.COUNTDOWN_END,intro.elapsed)
		mark.grow=sin(progress*PI)*3
		if progress>=.45:
			var left=turns.filter(func(n): return n>1).map(func(n): return n-1)
			mark.number=left.min() if left else 0
		if turns.all(func(n): return n<=1):
			mark.opacity=1.0-smoothstep(RoundIntro.LAND+.28,RoundIntro.LAND+.48,intro.elapsed)
	mark.urgent=mark.number<=1
	return mark

# Место кольца в плашке: сюда летят вши, отсюда расходятся трещины.
func countdown_point(unit):
	var keys=skill_icons(unit)
	var count=keys.size()+int(!keys.has(Card.Skills.COUNTDOWN))
	var slots=clampi(count,1,skill_slots(unit))
	return icon_rect(unit,unit_center(unit),0,slots).get_center()

func draw_skill_badge(u,p,keys,mark=null):
	if !keys: return
	var limit=skill_slots(u)
	var slots=mini(keys.size(),limit)
	var rect=badge_rect(u,p,slots)
	var points=badge_points(rect)
	badges.draw_colored_polygon(badge_points(Rect2(rect.position+Vector2(0,2),rect.size)),Color("050818ae"))
	badges.draw_colored_polygon(points,Color("0b101b"))
	points.append(points[0])
	badges.draw_polyline(points,Color("cca963"),1.25,true)
	for i in slots:
		var icon=icon_rect(u,p,i,slots,keys[i])
		if i==slots-1 and keys.size()>limit:
			badges.draw_string(Card.Fonts.display,icon.position+Vector2(0,15),Card.Skills.caption(keys,limit),HORIZONTAL_ALIGNMENT_CENTER,icon.size.x,13,GOLD)
		elif keys[i]==Card.Skills.COUNTDOWN and mark!=null:
			Card.Skills.draw_icon(badges,keys[i],icon.grow(mark.grow),mark.number,mark.urgent,mark.opacity)
		else:
			Card.Skills.draw_icon(badges,keys[i],icon)

func badge_at(u,result,point,center):
	var d=(point-center).abs()
	if d.x>card_width(u)*.5 or d.y>unit_height(u)*.5+BADGE_HEIGHT*.5+RIM: return -1
	if result.life<=0: return -1
	var slots=mini(skill_icons(result).size(),skill_slots(u))
	if !slots: return -1
	var rect=badge_rect(u,center,slots)
	if !Geometry2D.is_point_in_polygon(point,badge_points(rect)): return -1
	return clampi(floori((point.x-center.x)/SKILL_STEP+slots*.5),0,slots-1)

func skill_tip(point):
	for j in game.units.size():
		var u=game.units[j]
		if entrance.hidden(u): continue
		var result=prediction.units[j] if prediction!=null else u
		var i=badge_at(u,result,point,unit_center(u) if busy else u.pos)
		if i>=0: return Card.Skills.slot_keys(skill_icons(result),skill_slots(u),i)
	return []

func unit_center(u):
	var base=u.pos+crumble.shake(u)
	if is_same(u,striker): return base+strike_offset-recoil()
	if is_same(u,victim): return base+recoil()-(strike_offset if mutual else Vector2.ZERO)
	return base+flights.shake(u)+chains.tug(u)+flights.crystal.push(u)+flights.coin.push(u)+heals.push(u)+fury.push(u)+ram.push(u)+toss.push(u)+entrance.offset(u)+places.offset(u)+recalls.offset(u)+crowd.push(u)+shield.push(u)+parts.plate.push(u)

func status_layer(unit):
	if unit.life<=0: return null
	if flights.visible_barrier(unit): return shield
	if game.Abilities.has_skill(unit,"Изворотливость"): return mist
	return null

# Геометрия обновляется вместе с полем. Движением управляет TIME в шейдерах.
func draw_mist():
	if game.ending or intro: return
	for i in game.units.size():
		var u=game.units[i]
		var result=prediction.units[i] if prediction!=null else u
		if status_layer(result)!=mist: continue
		var size=Vector2(card_width(u),unit_height(u))+Vector2.ONE*2*RIM
		var center=unit_center(u)
		var slots=mini(skill_icons(result).size(),skill_slots(u))
		var width=badge_rect(u,center,slots).size.x
		var data=Color(size.x/255,size.y/255,width/255,1.0 if u.side else .5)
		mist.draw_texture_rect(white_pixel,Rect2(center-size*.5,size).grow(12),false,data)

# Проходит перед соседом, поэтому рисуется поверх него и отбрасывает тень.
func draw_stepping(u):
	var lift=places.rise(u)
	var size=Vector2(card_width(u),unit_height(u))
	box(Rect2(unit_center(u)-size*.5+Vector2(9,14)*lift,size).grow(RIM),Color(0,0,0,.45*lift),Color.TRANSPARENT,10)
	draw_unit(u)

func draw_unit(u):
	if entrance.hidden(u): return
	var active=is_same(u,striker)
	var hit=is_same(u,victim)
	if u.life<=0 and !crumble.holding(u) and (!(active or hit) or impact_age>.24):
		draw_defeated(u)
		return
	var p=unit_center(u)
	var w=card_width(u)
	var h=unit_height(u)
	var rect=Rect2(p.x-w*.5,p.y-h*.5,w,h)
	var frame=rect.grow(RIM)
	if (active or hit) and trail>.2:
		for i in [3,2,1]:
			var ghost=rect.grow(2)
			var offset=(strike_direction if active else -strike_direction)*minf(33.0,strike_offset.length()*.22)*i
			ghost.position-=offset
			draw_unit_effect(frame,ghost,Color(GOLD,trail*.09*(4-i)))
	var aimed=(spells.selected>=0 and spells.accepts(u)) or picker.accepts(u)
	var rim_color=SKY if aimed else GOLD
	box(frame,rim_color,rim_color,UNIT_RADIUS,UNIT_BORDER)
	var art=frame.grow(-UNIT_BORDER)
	var inset=stat_height(u.wide)
	if !u.side: art.position.y+=inset
	art.size.y-=inset
	var data=game.card_data(u.card_id)
	var portrait=portraits[u.card_id]
	draw_unit_portrait(art,portrait_crop(u,art.size),u.side,portrait)
	var result=u
	if prediction!=null:
		for i in game.units.size():
			if is_same(game.units[i],u):
				result=prediction.units[i]
				break
		if result.life<=0:
			draw_rect(art,Color("210817be"))
			for sign_x in [-1,1]:
				var d=Vector2(sign_x*16,16)
				draw_line(art.get_center()-d,art.get_center()+d,ROSE,5,true)
		elif result.get("recalled",false):
			draw_rect(art,Color("0b1322b8"))
			txt(Lang.t("В руку"),art.get_center().x,art.get_center().y,17,GOLD,true)
		if result.life!=u.life or result.power!=u.power:
			box(frame.grow(2),Color.TRANSPARENT,ROSE if result.life<u.life else SKY,6,3)
	if result.stunned and result.life>0 and !stun_fx.applying(result): draw_rect(art,Color("100d284f"))
	# Исход броска монеты неизвестен, поэтому числа в прогнозе могут измениться.
	if result.get("uncertain",false) and result.life>0:
		ring(art.get_center(),17,Color(INK,.92),GOLD,2)
		txt("?",art.get_center().x,art.get_center().y,24,GOLD)
	var stats=Vector2i(result.power,result.life)
	if prediction==null: stats=flights.visible_stats(u,stats)
	if intro and !intro.landed: stats.y+=intro.lost(u)
	draw_stat_rail(frame.grow(-UNIT_BORDER),u.side,u.wide,stats.x,stats.y,Vector2i(data.attack,data.health),parts.armored(result))
	if u.forced: box(frame.grow(2),Color.TRANSPARENT,ROSE,7,2)
	if (active or hit) and impact_age<.24 and !shield.flashing(u):
		draw_unit_effect(frame,rect,Color(ROSE if hit else WHITE,.55*pow(1-impact_age/.24,2)))
	crumble.draw_cracks(u)

func placeholder(p,w,h):
	var rect=Rect2(p.x-w*.5-3,p.y-h*.5-3,w+6,h+6)
	box(rect.grow(4),Color(SKY,.08),Color(SKY,.24),10)
	box(rect,Color(SKY,.13),SKY,6,2)
	txt("+",p.x,p.y,36,SKY)
	for dy in [-1,1]:
		var marker=p+Vector2(0,dy*(h*.5+3))
		draw_line(marker-Vector2(15,0),marker+Vector2(15,0),SKY,3,true)

func draw_combat_slots():
	var n=lane_count()
	var width=spacing(n)-LANE_GAP
	if game.phase==MatchState.Phase.BLOCK and !busy:
		for i in n:
			if drag is Dictionary and !game.valid_block_slot(drag,i): continue
			var center=Vector2(lane_x(i),FIGHT.get_center().y)
			var occupant=game.unit_at_lane(0,i)
			if occupant==null or is_same(occupant,drag):
				var size=Vector2(width,BATTLE_HEIGHT)
				box(Rect2(center-size*.5,size),Color(SKY,.035),Color(SKY,.32),8)
				if i!=fight_slot: txt(str(i+1),center.x,center.y,20,Color(SKY,.65))
	if fight_slot<0: return
	var p=Vector2(lane_x(fight_slot),FIGHT.get_center().y)
	var target=game.unit_at_lane(0,fight_slot)
	if drag is Dictionary and drag.side:
		p.y=FOE_FIGHT.get_center().y
		var valid=game.can_force(target,drag)
		var extent=Vector2(width,BATTLE_HEIGHT)
		box(Rect2(p-extent*.5,extent),Color.TRANSPARENT,SKY if valid else ROSE,7,3)
		return
	if game.defending and drag is Dictionary and !game.valid_block_slot(drag,fight_slot):
		var extent=Vector2(width,BATTLE_HEIGHT)
		box(Rect2(p-extent*.5,extent),Color.TRANSPARENT,ROSE,7,3)
		return
	if target==null or is_same(target,drag):
		placeholder(p,width,BATTLE_HEIGHT)
	else:
		var size=Vector2(width,BATTLE_HEIGHT)
		box(Rect2(p-size*.5,size).grow(5),Color.TRANSPARENT,SKY if drag.lane>=0 else ROSE,7,3)
	if game.defending:
		var size=Vector2(width,BATTLE_HEIGHT)
		p.y=FOE_FIGHT.get_center().y
		box(Rect2(p-size*.5,size).grow(5),Color.TRANSPARENT,SKY,7,3)

func enemy_hand_count():
	return game.enemy_hand.size()-spells.hidden_enemy_cards()-flights.undrawn_count(1)

# Ширина веера соперника: пока новая карта в пути, остальные постепенно раздвигаются.
func enemy_hand_spread():
	if !intro: return enemy_hand_count()+recalls.opening(1)
	return lerpf(intro.hands[1],enemy_hand_count(),smoothstep(0.0,1.0,intro.draw_progress(1)))

func enemy_hand_angle(i,spread):
	return -(i-(spread-1)*.5)/maxf(1,spread*.5)*.068

func enemy_hand_pos(i,spread):
	var offset=i-(spread-1)*.5
	var a=offset/maxf(1,spread*.5)
	return Vector2(640+offset*minf(73,588.0/maxf(1,spread-1)),area.position.y-12-a*a*9)

# Новая карта соперника летит отдельным узлом поверх поля.
func animate_enemy_draw():
	var index=enemy_hand_count()-1
	var progress=intro.draw_progress(1)
	if !intro.draw_started(1) or index<intro.hands[1] or progress>=1:
		card_draw.finish(card_draw.foe,1)
		return
	var spread=enemy_hand_spread()
	card_draw.place(card_draw.foe,1,progress,DECK_POS[1],enemy_hand_pos(index,spread),
		enemy_hand_angle(index,spread),card_draw.DECK_ZOOM)

func draw_round_intro():
	var t=intro.elapsed
	for unit in intro.expiring:
		RoundIntro.Shatter.draw(self,unit,t-RoundIntro.LAND)

	var alpha=smoothstep(0,.22,t)*(1-smoothstep(1.20,1.55,t))
	if alpha<=0: return
	var accent=ROSE if game.round_owner else SKY
	var y=400+12*(1-alpha)
	draw_rect(area,Color(INK,.32*alpha))
	box(Rect2(406,y-60,468,120),Color(INK,.98*alpha),Color(GOLD,alpha),14,2,true)
	for direction in [-1,1]:
		var p=Vector2(640+direction*177,y)
		draw_line(p,p+Vector2(direction*88*alpha,0),Color(GOLD,alpha),2,true)
		draw_colored_polygon(PackedVector2Array([p+Vector2(0,-8),p+Vector2(6,0),p+Vector2(0,8),p-Vector2(6,0)]),Color(GOLD,alpha))
	txt(Lang.t("РАУНД %d")%game.turn,640,y-15,38,Color(GOLD,alpha),true)
	txt(Lang.t("Атака соперника" if game.round_owner else "Ваша атака"),640,y+26,20,Color(accent,alpha))

func draw_initiative_light():
	if active_side>=0:
		draw_light(reputation_pos(active_side)+flights.shake(active_side)+flights.coin.jolt(active_side),50,ROSE if active_side else SKY)
	if action_enabled(): draw_light(BUTTON,69,SKY)

func draw_light(p,r,tint):
	for i in 12:
		initiative_light.draw_arc(p,r+i+1,0,TAU,96,Color(tint,1-i/12.0),1.6,true)

func draw_eye():
	var tint=EDGE if busy or game.ending else (SKY if prediction!=null else GOLD)
	if prediction!=null and prediction.ending: tint=ROSE
	ring(EYE,32,INK,tint)
	for direction in [-1,1]:
		var points=PackedVector2Array()
		for x in range(-21,22):
			points.append(EYE+Vector2(x,direction*12*cos(x*PI/42)))
		draw_polyline(points,tint,2.4,true)
	ring(EYE,7,tint,tint,1)
	draw_circle(EYE,3,INK)
	draw_circle(EYE+Vector2(2,-2),2,WHITE)

func token_position():
	var t=smoothstep(.18,1.04,intro.elapsed) if intro else 1.0
	var owner=lerpf(intro.previous_owner,game.round_owner,t) if intro else float(game.round_owner)
	return Vector2(BUTTON.x+82,462-124*owner)

func draw_token():
	var p=token_position()
	var available=game.attack_available and !game.ending
	var tint=GOLD if available else EDGE
	ring(p,28,INK,tint)
	ring(p,24,Color("382d26") if available else INK,tint,1)
	# Четыре согнутых пальца, ладонь и большой палец.
	for i in 4:
		var h=[11,14,13,10][i]
		box(Rect2(p.x-14+7*i,p.y-h,7,h+2),tint,INK,3)
	box(Rect2(p.x-12,p.y+1,25,12),tint,INK,4)
	box(Rect2(p.x-15,p.y-3,17,8),tint,INK,4)
	draw_line(p+Vector2(-8,15),p+Vector2(9,15),tint,2,true)

func action_enabled():
	return !busy and spells.selected<0 and replacement==null

func draw_action():
	var enabled=action_enabled()
	var tint=SKY if enabled else EDGE
	ring(BUTTON,69,INK,GOLD if enabled else EDGE)
	var fill=Color("206184") if pointer.distance_to(BUTTON)<66 else Color("154162")
	ring(BUTTON,62,fill if enabled else Color("152233"),tint)
	var label=action()
	var color=WHITE if enabled else Color("a3b5c7")
	if label in ["Без целей","Завершить раунд","Не блокировать","Ход соперника","В меню","Выбрать цель"]:
		var lines=Lang.t(label).split(" ")
		txt(lines[0],BUTTON.x,BUTTON.y-11,16,color,true)
		txt(lines[1],BUTTON.x,BUTTON.y+10,15,color,true)
	else:
		label=Lang.t(label)
		txt(label,BUTTON.x,BUTTON.y,15 if label.length()>9 else 18,color,true)

# Во время выбора цели допустимые бойцы остаются яркими.
func highlighted(u):
	if picker.active(): return picker.accepts(u) or is_same(u,picker.replaced)
	return spells.accepts(u)

func _draw():

	for side in 2:
		var tint=ROSE if side else SKY
		var zone=FOE_BENCH if side else BENCH
		var battle=FOE_FIGHT if side else FIGHT
		box(zone,Color(tint,.065),EDGE,ZONE_RADIUS,2)
		box(battle,Color(tint,.035),Color(EDGE,.65),ZONE_RADIUS)
		deck(side)
		resources(side)
	var count=enemy_hand_count()
	var spread=enemy_hand_spread()
	if intro and !intro.draw_started(1): count=intro.hands[1]
	var flying=[] if intro else flights.in_flight(1)
	for i in count:
		var dest=enemy_hand_pos(i,spread)
		if intro and i>=intro.hands[1]:
			if intro.draw_progress(1)<1: continue
		elif i>=count-flying.size(): dest=flights.fetch_pos(flying[i-count+flying.size()],dest)
		back(dest,.81,enemy_hand_angle(i,spread))
	draw_line(Vector2(area.position.x,400),Vector2(area.end.x,400),Color(GOLD,.55),2)
	box(Rect2(18,14,126,39),INK,GOLD)
	txt(Lang.t("Раунд %d")%game.turn,81,33,17,GOLD,true)
	draw_eye()
	if (!game.ending or spells.resolving_spell!=null) and !intro and !swap.active() and !deployment.active() and !picker.active() and !spells.queue() and !spells.dragging() and !flights.charging_spell() and toss.entry==null:
		box(Rect2(410,384,460,32),Color("101e30"),EDGE,14)
		txt(status_text(),640,400,15,GOLD)
	if bench_slot>=0: placeholder(Vector2(bench_x(bench_slot,game.group(0).size()+1),BENCH.get_center().y),95,BENCH_HEIGHT)
	if fight_slot>=0 or game.defending: draw_combat_slots()
	for attacker in game.group(game.round_owner,true):
		if attacker.blocked and !stun_fx.holds_lane(attacker.lane) and game.unit_at_lane(1-attacker.side,attacker.lane)==null:
			var row=FIGHT if attacker.side else FOE_FIGHT
			var center=Vector2(lane_x(attacker.lane),row.get_center().y)
			var extent=Vector2(spacing(lane_count())-LANE_GAP,BATTLE_HEIGHT)
			box(Rect2(center-extent*.5,extent),Color(INK,.5),Color(GOLD,.5),7)
			txt(Lang.t("Блок"),center.x,center.y,15,GOLD)
	if spells.selected>=0 or picker.active():
		for u in game.units:
			if !highlighted(u): draw_unit(u)
		draw_rect(area,Color(INK,.35))
		for u in game.units:
			if highlighted(u): draw_unit(u)
	else:
		for item in departing: draw_unit(item.unit)
		for u in game.units:
			if !is_same(u,drag) and !is_same(u,striker) and !places.leading(u): draw_unit(u)
		for step in places.steps: draw_stepping(step.source)
	for item in swap.debris: swap.Shatter.draw(self,item.unit,swap.Shatter.SPLIT+item.age)
	# Убитые заклинанием или концом раунда уже ушли из модели.
	for entry in crumble.entries:
		if crumble.holding(entry.unit) and !game.units.any(func(u): return is_same(u,entry.unit)): draw_unit(entry.unit)
	# Погибшего в поединке модель уже убрала. Его место видно до конца боя, как в обычном ряду.
	for u in duelists:
		if u.life<=0 and !crumble.holding(u) and !is_same(u,striker): draw_unit(u)
	crowd.draw_units()
	crumble.draw()
	if drag is Dictionary: draw_unit(drag)
	if striker!=null: draw_unit(striker)
	draw_impact()
	draw_action()
	if intro:
		draw_round_intro()
		if timeout>0: txt(hint,640,485,17,WHITE)
	draw_token()
