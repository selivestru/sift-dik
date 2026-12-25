extends SceneTree

const Fixture=preload("res://tests/fixture.gd")

const Game=preload("res://core/match/match_state.gd")
const C=Game.Catalog
var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("Триада ",get_stack())

func advance(g):
	check(g.pass_turn(g.priority) and g.pass_turn(g.priority))

func combat(side,health,shield,tough,through,retaliates):
	var g=Game.new()
	g.reset(false,side)
	var attacker=g.spawn(side,C.TRIAD)
	var defender=g.spawn(1-side,C.MAYA)
	check(g.enter_combat(attacker) and g.declare_attack(side))
	check(g.enter_combat(defender,0) and g.confirm_blocks(1-side) and g.skip_response(side))
	defender.life=health
	defender.barrier=shield
	if tough: defender.granted.append("Стойкость")
	var result=g.forecast()
	check(result.hp[1-side]==20-through and g.hp[1-side]==20)
	check(attacker.life==6 and defender.life==health and defender.barrier==shield)
	for pair in g.prepare_combat(): g.hit(pair[0],pair[1])
	check(g.hp==result.hp and attacker.life==(4 if retaliates else 6))
	check(attacker.life==result.units[0].life and defender.life==result.units[1].life)
	check(!defender.barrier and (defender.life>0)==retaliates)

func countdown_animation():
	var intro_script=preload("res://animations/round_intro.gd")
	var g=Game.new()
	g.reset(false,0)
	var unit=g.spawn(0,C.TRIAD)
	unit.countdown=1
	var intro=intro_script.new(g)
	advance(g)
	check(intro.expiring.size()==1 and intro.expiring[0].life==6 and unit.life==0)
	check(!intro.advance(intro_script.BREAK_END-.01))
	check(!intro.advance(.02))
	check(intro.advance(.30))
	var pieces=0
	for i in 3:
		pieces+=intro_script.Shatter.outline(i).size()
	check(pieces==25)

func _initialize():
	countdown_animation()
	for side in 2:
		for health in [0,1,3,6,8]:
			combat(side,health,false,false,maxi(0,6-health),health>6)
		combat(side,3,true,false,3,true)
		combat(side,3,false,true,2,false)
		combat(side,3,true,true,2,true)
	var g=Game.new()
	Fixture.round_six(g)
	check(g.hand[2]==C.TRIAD and g.play(2) and g.mana[0]==0)
	var triad=g.units.back()
	var derek=g.group(0)[1]
	check(triad.countdown==3 and g.turn==6)
	advance(g)
	var other=g.spawn(0,C.TRIAD)
	check(triad.countdown==2 and other.countdown==3)
	advance(g)
	check(triad.countdown==1 and other.countdown==2)
	triad.barrier=true
	triad.granted.append("Стойкость")
	triad.life=10
	advance(g)
	check(g.turn==9 and triad.life==0 and !g.units.has(triad))
	check(other.countdown==1 and derek.power==1 and derek.granted.is_empty())
	g.hand.pop_back()
	check(g.pass_turn(1))
	check(g.recall(other) and g.play(g.hand.find(C.TRIAD)) and g.units.back().countdown==3)
	g.reset(false,0)
	check(g.decks[0].count(C.TRIAD)==2 and g.decks[1].count(C.TRIAD)==3)
	var josy=g.spawn(0,C.JOSY)
	triad=g.spawn(0,C.TRIAD)
	triad.countdown=1
	g.Abilities.boost(g,josy,josy,6,0,true)
	advance(g)
	check(g.units==[josy] and josy.power==9)
	check(C.related_ids(C.TRIAD)==[C.TRIAD,C.TREMOLO,C.MAYA,C.JOSY])
	if !failed: print("PASS triad")
	quit(int(failed))
