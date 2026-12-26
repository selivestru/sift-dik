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

func click_menu():
	field.end_screen.advance(field.end_screen.DONE)
	var event=InputEventMouseButton.new()
	event.position=field.to_global(field.end_screen.MENU.get_center())
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=true
	table._input(event)

func check_hand():
	check(field.hand.size()==game.hand.size() and game.hand.size()<=10)
	for i in game.hand.size():
		check(field.hand[i].data==game.card_data(game.hand[i]))

func check_start():
	check(game.turn==1 and game.hp==[20,20] and !game.ending)
	check(game.hand.size()==5 and game.enemy_hand.size()==5)
	check(game.decks[0].size()==35 and game.decks[1].size()==35)
	check(game.reserve==[0,0] and game.mana==[1,1])
	check(game.priority==game.round_owner and game.attack_available and !game.passed)
	check(!game.pending and !game.stack and !game.units and game.phase==game.Phase.ACTION)
	check(field.busy and field.intro and !field.hand.back().visible)
	# Раунд, по 4 стартовые карты, 2 замены и по 1 карте первого раунда.
	check(game.history.size()==13 and game.history.front().event=="round")
	check(game.history.slice(9,11).map(func(e): return [e.event,e.side])==[["mulligan",0],["mulligan",1]])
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
		for foe in game.group(1,true):
			var defender=game.unit_at_lane(0,foe.lane)
			if defender==null or foe.power>=defender.life:
				game.play(game.hand.find(game.Catalog.LOW_BLOW),foe)
		key(KEY_SPACE)
		return
	if game.phase==game.Phase.RESPONSE:
		key(KEY_SPACE)
		return
	var enemies=game.group(1)
	for enemy in enemies:
		if enemy.life==1 and game.play(game.hand.find(game.Catalog.SNOW),enemy): return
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
		for i in range(game.hand.size()-1,-1,-1):
			if game.hand[i]==game.Catalog.SNOW: game.play(i,1)
		key(KEY_SPACE)
		return
	var choice=game.hand.find(game.Catalog.TREMOLO)
	if choice>=0 and game.turn>=3 and !game.needs_replacement(0) and game.can_play(game.card_data(game.Catalog.TREMOLO)):
		field.commit_card(field.hand[choice],null)
		field.choice.finish(game.Catalog.NEUTRAL if goal=="Ничья" else game.Catalog.CHICK)
		return
	var index=-1
	for kind in [game.Catalog.LILY,game.Catalog.JOSY,game.Catalog.DEREK]:
		index=game.hand.find(kind)
		if index>=0 and !game.needs_replacement(0) and game.can_play(game.card_data(kind)):
			field.commit_card(field.hand[index],null)
			return
	if (goal=="Победа" or game.Catalog.DEREK not in game.decks[0]) and !game.needs_replacement(0):
		index=game.hand.find(game.Catalog.MAYA)
		if index>=0 and game.can_play(game.card_data(game.Catalog.MAYA)):
			field.commit_card(field.hand[index],null)
			return
	if game.hand.size()>=8:
		if game.play(game.hand.find(game.Catalog.SNOW),1): return
		if allies.size()>=2 and game.play(game.hand.find(game.Catalog.TOGETHER),allies.slice(0,2)):
			key(KEY_SPACE)
			return
	key(KEY_SPACE)

# Оставляем стартовую руку через настоящий экран замены; соперник меняет по своему правилу.
func keep_hand():
	check(field.mulligan.visible and game.phase==game.Phase.MULLIGAN)
	for frame in 600:
		if field.mulligan.stage==field.mulligan.Stage.CHOOSE: break
		await process_frame
	key(KEY_SPACE)
	for frame in 600:
		if !field.mulligan.visible: break
		await process_frame
	check(!field.mulligan.visible)

# До пустых колод доходит только партия со слабым соперником, поэтому здесь у него своя колода.
func calm_opponent():
	seed(1)
	var C=game.Catalog
	var pattern=[C.DEREK,C.SNOW,C.DEREK,C.LOW_BLOW,C.DEREK,C.TOGETHER]
	var cards=[]
	for i in 40: cards.append(pattern[i%pattern.size()])
	for i in [0,12,24]: cards[i]=C.LILY
	for i in [4,16,28]: cards[i]=C.TREMOLO
	game.enemy_hand=cards.slice(0,4)
	game.decks[1]=cards.slice(4)

func play_to_end(goal):
	await keep_hand()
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
	check(game.ending==goal and field.action()=="В меню")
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
	Engine.time_scale=30
	table=load("res://table.tscn").instantiate()
	root.add_child(table)
	table.set_process_input(false)
	seed(1)
	for goal in ["Победа","Поражение","Ничья"]:
		# Сценарий ничьей рассчитан на первый ход соперника. Жеребьёвка не должна зависеть от прошлых партий.
		if goal=="Ничья": seed(1)
		table.start_match(null,false)
		field=table.field
		game=field.game
		field.auto_pass=true
		if goal=="Ничья": calm_opponent()
		await play_to_end(goal)
		if failed: break
		match goal:
			"Победа": click_menu()
			"Поражение":
				field.end_screen.advance(field.end_screen.DONE)
				key(KEY_SPACE)
			"Ничья": table.return_home()
		check(!table.field and !table.menu.modal and table.menu.body.visible)
		await process_frame
	if !failed: print("PASS full_match")
	quit(int(failed))
