extends SceneTree

var table
var field
var game
var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("Раунд ",game.turn," ",game.hp," ",get_stack())

func key(code):
	var event=InputEventKey.new()
	event.keycode=code
	event.physical_keycode=code
	event.pressed=true
	table._input(event)

func click_restart():
	var event=InputEventMouseButton.new()
	event.position=field.to_global(field.BUTTON)
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=true
	table._input(event)
	event.pressed=false
	table._input(event)

func check_hand():
	check(field.hand.size()==game.hand.size() and game.hand.size()<=10)
	for i in game.hand.size():
		check(field.hand[i].data==game.card_data(game.hand[i]))

func check_start():
	check(!game.demo and game.turn==1 and game.hp==[20,20] and !game.ending)
	check(game.hand.size()==5 and game.enemy_hand.size()==5)
	check(game.decks[0].size()==35 and game.decks[1].size()==35)
	check(game.reserve==[0,0] and game.mana==[1,1])
	check(game.priority==game.round_owner and game.attack_available and !game.passed)
	check(!game.pending and !game.stack and !game.units and game.phase==game.Phase.ACTION)
	check(field.busy and field.intro and !field.hand.back().visible)
	check(game.history.size()==11 and game.history.front().event=="round")
	check_hand()

func check_demo():
	check(game.demo and game.turn==6 and game.hp==[18,20] and !game.ending)
	check(game.hand==[0,1,0,2,4,3] and game.enemy_hand==game.hand)
	check(game.decks[0].size()==32 and game.decks[1].size()==32)
	check(game.mana==[6,4] and game.reserve==[2,1])
	check(game.group(0).size()==2 and game.group(1).size()==2)
	check(game.can_attack(0) and !game.passed and !game.pending and !game.stack)
	check(!field.busy and !field.intro and field.spells.selected<0 and !field.auto_wait)
	check_hand()

func _initialize():
	call_deferred("run")

# Соперник играет по обычному сценарию. Меняем только решения игрока.
func decide(goal):
	if goal=="Поражение":
		key(KEY_SPACE)
		return
	var allies=game.group(0)
	if game.phase==game.Phase.BLOCK:
		for elusive in [true,false]:
			for i in game.group(1,true).size():
				var enemy=game.unit_at_lane(1,i)
				if game.unit_at_lane(0,i)!=null or game.Abilities.has_skill(enemy,"Изворотливость")!=elusive: continue
				for defender in game.group(0):
					if game.enter_combat(defender,i): break
		for unit in game.group(0,true):
			var foe=game.unit_at_lane(1,unit.lane)
			if unit.power<foe.life and !foe.barrier:
				for kind in [1,2]:
					if game.play(game.hand.find(kind),unit): break
		key(KEY_SPACE)
		return
	if game.phase==game.Phase.RESPONSE:
		key(KEY_SPACE)
		return
	var enemies=game.group(1)
	if goal=="Ничья" and game.can_attack(0):
		for unit in allies:
			if !game.Abilities.has_skill(unit,"Выбор противника"): continue
			for enemy in enemies:
				if enemy.card_id==game.Catalog.LILY:
					check(game.enter_combat(unit) and game.challenge(unit,enemy))
					key(KEY_SPACE)
					return
	# Перехватываем бойца с Быстрой атакой, пока он сам защищается.
	if goal=="Ничья" and game.can_attack(0) and enemies and allies and game.Abilities.has_skill(enemies[0],"Быстрая атака"):
		for i in mini(enemies.size(),allies.size()): check(game.enter_combat(allies[i]))
		key(KEY_SPACE)
		return
	if goal=="Победа" and game.can_attack(0) and allies.size()>enemies.size():
		key(KEY_A)
		var striker=allies.back()
		for kind in [1,2]:
			for i in range(game.hand.size()-1,-1,-1):
				if game.hand[i]==kind and game.can_play(game.card_data(kind)):
					check(game.play(i,striker))
		key(KEY_SPACE)
		return
	var choice=game.hand.find(game.Catalog.TREMOLO)
	if choice>=0 and game.turn>=3 and !game.needs_replacement(0) and game.can_play(game.card_data(game.Catalog.TREMOLO)):
		field.commit_card(field.hand[choice],null)
		field.choice.finish(game.Catalog.NEUTRAL if goal=="Ничья" else game.Catalog.CHICK)
		return
	var index=game.hand.find(0)
	if index>=0 and !game.needs_replacement(0) and game.can_play(game.card_data(0)):
		field.commit_card(field.hand[index],null)
		return
	index=game.hand.find(game.Catalog.DEREK)
	if index>=0 and !game.needs_replacement(0) and game.can_play(game.card_data(game.Catalog.DEREK)):
		field.commit_card(field.hand[index],null)
		return
	if goal=="Победа" and !game.needs_replacement(0):
		index=game.hand.find(game.Catalog.MAYA)
		if index>=0 and game.can_play(game.card_data(game.Catalog.MAYA)):
			field.commit_card(field.hand[index],null)
			return
	if allies and game.hand.size()>=8:
		for kind in [1,2,3]:
			index=game.hand.find(kind)
			if index>=0 and game.can_play(game.card_data(kind)):
				check(game.play(index,allies[0]))
				if game.pending: key(KEY_SPACE)
				return
	key(KEY_SPACE)

func play_to_end(goal):
	check_start()
	var first=game.round_owner
	for frame in 1200:
		await process_frame
		if field.busy or field.auto_wait>0: continue
		check_hand()
		check(field.hand.all(func(c): return c.visible))
		check(game.enemy_hand.size()<=10)
		check(game.decks[1].size()==maxi(0,36-game.turn))
		var drawn=game.history.filter(func(e): return e.side==0 and e.event in ["draw","overflow"]).size()
		check(game.decks[0].size()==40-drawn)
		if game.ending: break
		check(game.priority==0)
		decide(goal)
		if failed: return
	print(goal," / старт ",first," / раунд ",game.turn," / ",game.hp," / ",game.ending)
	check(game.ending==goal and field.action()=="Новая партия")
	check(game.history.back().event==goal)
	if goal=="Ничья":
		check(game.turn==37 and game.decks==[[],[]] and game.hp.min()>0)
		check(game.history.filter(func(e): return e.event=="round").size()==37)
	else:
		check(game.hp[0 if goal=="Поражение" else 1]==0)
	check(!game.can_act(0) and !game.can_act(1))
	check(!game.pass_turn(game.priority) and !game.play(0))
	var history=game.history.duplicate(true)
	key(KEY_A)
	key(KEY_S)
	await process_frame
	check(game.history==history and game.ending==goal)

func run():
	Engine.time_scale=18
	table=load("res://table.tscn").instantiate()
	root.add_child(table)
	table.set_process_input(false)
	field=table.field
	game=field.game
	field.auto_pass=true
	check_demo()
	# Фиксируем жеребьёвку для сценария с атакой на шестом и восьмом раундах.
	seed(1)
	key(KEY_R)
	for goal in ["Победа","Поражение","Ничья"]:
		await play_to_end(goal)
		if failed: break
		match goal:
			"Победа": click_restart()
			"Поражение": key(KEY_SPACE)
			"Ничья":
				key(KEY_D)
				check_demo()
				key(KEY_R)
	if !failed:
		check_start()
		field.auto_pass=false
		while field.busy: await process_frame
		key(KEY_D)
		check_demo()
		check(game.play(3,game.group(0)[0]))
		key(KEY_D)
		check_demo()
		field.spells.select_card(3)
		check(field.spells.selected==3)
		key(KEY_R)
		check_start()
		check(field.spells.selected<0)
	if !failed: print("PASS full_match")
	quit(int(failed))
