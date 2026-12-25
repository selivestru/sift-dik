extends SceneTree

const MatchState=preload("res://core/match/match_state.gd")
const C=preload("res://cards/catalog.gd")
const A=preload("res://core/match/abilities.gd")
var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("Оглушение ",get_stack())

func fresh():
	var g=MatchState.new()
	g.reset(false,0)
	g.hand=[C.LOW_BLOW,C.SNOW]
	g.enemy_hand=[C.LOW_BLOW,C.SNOW]
	g.mana=[10,10]
	return g

func resolve(g):
	check(g.confirm_spells(0) and g.skip_response(1) and g.resolve_next())

func unconfirmed():
	# Снятие атакующего до объявления освобождает его цель и сдвигает ряд.
	var game=fresh()
	var caller=game.spawn(0,C.NEUTRAL)
	var next=game.spawn(0,C.DEREK)
	var forced=game.spawn(1,C.DEREK)
	check(game.enter_combat(caller) and game.enter_combat(next) and game.challenge(caller,forced))
	A.stun(game,null,caller)
	check(caller.lane==-1 and forced.lane==-1 and !forced.forced and next.lane==0)

	# Взрывное действие до подтверждения обычного блока не оставляет преграды.
	for kill in [false,true]:
		var g=fresh()
		var attacker=g.spawn(0,C.DEREK)
		var defender=g.spawn(1,C.ARIET)
		check(g.enter_combat(attacker) and g.declare_attack(0) and g.enter_combat(defender,0))
		if kill: check(g.play(1,defender,1))
		else: A.stun(g,null,defender)
		check(defender.lane==-1 and !attacker.blocked and g.confirm_blocks(1))
		if kill: check(g.skip_response(0))
		var expected=g.forecast()
		for pair in g.prepare_combat(): g.hit(pair[0],pair[1])
		g.finish_combat()
		check(g.hp[1]==19 and g.hp==expected.hp)

func _initialize():
	unconfirmed()
	for side in 2:
		var empty=fresh()
		check(!empty.play(0,side) and empty.play(1,side) and empty.hp[side]==19)
		check(empty.mana[0]==9 and empty.priority==0)
	for defense in ["Нет","Щит","Стойкость","Гибель"]:
		var g=fresh()
		var friend=g.spawn(0)
		var foe=g.spawn(1,C.MAYA if defense=="Гибель" else C.LILY)
		var derek=g.spawn(1,C.DEREK)
		if defense=="Щит": foe.barrier=true
		if defense=="Стойкость": foe.granted.append(defense)
		check(g.play(0,friend) and g.cancel_spell(0) and !g.play(0,1) and g.play(0,foe))
		var preview=g.forecast()
		check(!foe.stunned and !derek.granted and g.mana[0]==7)
		resolve(g)
		check(foe.life==preview.units[1].life and !foe.barrier)
		if defense=="Гибель":
			check(foe.life==0 and !foe.stunned and g.units.size()==2 and derek.power==3)
		else:
			check(foe.life=={"Нет":1,"Щит":3,"Стойкость":2}[defense] and foe.stunned)
			check(!g.can_enter(foe))
			A.stun(g,friend,foe)
			check(g.pass_turn(1) and g.pass_turn(0) and !foe.stunned and g.can_enter(foe))
	for kind in [C.DEREK,C.TRIAD]:
		var g=fresh()
		var fighter=g.spawn(0,kind)
		var foe=g.spawn(1)
		check(g.enter_combat(fighter) and g.play(0,foe) and g.declare_attack(0))
		check(g.enter_combat(foe,0) and g.confirm_blocks(1))
		var predicted=g.forecast()
		check(predicted.units[1].lane==-1 and foe.lane==0 and !fighter.blocked)
		check(g.skip_response(0) and g.resolve_next() and foe.stunned and foe.lane==-1)
		for pair in g.prepare_combat(): g.hit(pair[0],pair[1])
		g.finish_combat()
		check(g.hp==predicted.hp and g.hp[1]==(14 if kind==C.TRIAD else 20) and !fighter.blocked)
	var game=fresh()
	var attacker=game.spawn(0,C.NEUTRAL)
	var defender=game.spawn(1,C.DEREK)
	A.trigger(game,"play",attacker,{"triggers":{"play":[{"target":"strongest_enemy","effect":"stun"}]}})
	check(defender.stunned and game.enter_combat(attacker))
	check(game.challenge(attacker,defender) and defender.forced)
	check(game.declare_attack(0) and game.play(0,attacker,1) and game.confirm_blocks(1))
	check(game.skip_response(0) and game.resolve_next())
	check(attacker.stunned and attacker.lane==-1 and defender.lane==0 and !game.prepare_combat())
	game.finish_combat()
	check(!defender.forced and defender.lane==-1 and game.hp==[20,20])
	game=fresh()
	attacker=game.spawn(0,C.DEREK)
	defender=game.spawn(1)
	A.stun(game,attacker,defender)
	check(game.enter_combat(attacker) and game.declare_attack(0) and !game.enter_combat(defender,0))
	game=fresh()
	defender=game.spawn(1,C.MAYA)
	defender.life=1
	check(game.play(0,defender) and game.play(1,defender) and !game.units)
	resolve(game)
	check(!defender.stunned and game.mana[0]==6)
	if !failed: print("PASS stun")
	quit(int(failed))
