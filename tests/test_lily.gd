extends SceneTree

const Fixture=preload("res://tests/fixture.gd")

const MatchState=preload("res://core/match/match_state.gd")
const C=MatchState.Catalog
const AI=preload("res://core/match/opponent.gd")
var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("Лили ",get_stack())

func fresh(side=0):
	var g=MatchState.new()
	g.reset(false,side)
	g.mana=[10,10]
	return g

func decks():
	for late in [true,false]:
		var g=fresh()
		if late: Fixture.round_six(g)
		for side in 2:
			var cards=g.decks[side]+(g.enemy_hand if side else g.hand)
			for u in g.group(side): cards.append(u.card_id)
			# Без расстановки Fixture у игрока две Лили из стартовой колоды.
			check(cards.size()==40 and cards.count(C.LILY)==(2 if side==0 and !late else 3))
			check(C.deck_matches_factions(cards,g.deck_factions[side]))

func strongest():
	var g=fresh()
	check(g.play(0) and g.mana[0]==6)
	var first=g.spawn(1,C.DEREK)
	var left=g.spawn(1,C.LILY)
	var right=g.spawn(1,C.LILY)
	first.power=2
	check(is_same(g.Abilities.strongest_enemy(g,0),left))
	right.life=4
	check(is_same(g.Abilities.strongest_enemy(g,0),right))
	first.power=3
	check(is_same(g.Abilities.strongest_enemy(g,0),first))
	g.spawn(0,C.LILY)
	check(!first.granted)
	g.hand=[C.LILY,C.LILY]
	check(g.pass_turn(1) and g.play(0))
	check(first.granted==["Уязвимость"] and !left.granted)
	g.mana[0]=4
	check(g.pass_turn(1) and g.play(0))
	check(first.granted==["Уязвимость"] and !right.granted and !left.granted)
	check(g.pass_turn(1) and g.pass_turn(0))
	check(first.granted==["Уязвимость"] and g.recall(first))
	check(!g.spawn(1,C.DEREK).granted)

func blocks():
	for side in 2:
		var g=fresh(side)
		var lily=g.spawn(side,C.LILY)
		var ally=g.spawn(side,C.MAYA)
		var ordinary=g.spawn(1-side,C.DEREK)
		var elusive=g.spawn(1-side,C.LILY)
		check(g.enter_combat(lily))
		check(g.forecast().units[0].power==3 and lily.power==2)
		check(g.enter_combat(ally) and g.declare_attack(side))
		check(lily.power==3 and !g.enter_combat(ordinary,0))
		check(g.enter_combat(ordinary,1) and g.enter_combat(elusive,0))
		check(!g.enter_combat(elusive,1) and !g.enter_combat(ordinary,0))
		check(elusive.lane==0 and ordinary.lane==1)
		check(g.return_to_bench(ordinary) and g.enter_combat(elusive,1))
		check(!g.can_enter(ordinary))

func forced():
	var g=fresh()
	var victim=g.spawn(1,C.DEREK)
	var other=g.spawn(1,C.MAYA)
	check(g.play(0) and g.pass_turn(1))
	var lily=g.group(0)[0]
	check(g.enter_combat(lily) and !g.challenge(lily,victim))
	check(g.challenge(lily,other) and other.forced)
	check(g.return_to_bench(lily) and !other.forced and other.lane==-1)
	check(g.enter_combat(lily) and g.challenge(lily,other))
	check(g.declare_attack(0) and !g.return_to_bench(other))
	check(g.confirm_blocks(1) and g.phase==g.Phase.LOCKED and !g.skip_response(0))
	var sim=g.forecast()
	for pair in g.prepare_combat(): g.hit(pair[0],pair[1])
	check(g.units==sim.units and lily.life==1 and other.life==0)
	g.finish_combat()
	check(g.pass_turn(1) and g.pass_turn(0) and lily.power==2)
	g=fresh()
	var enemy=g.spawn(1,C.LILY)
	var derek=g.spawn(0,C.DEREK)
	check(g.play(0) and g.pass_turn(1) and g.enter_combat(derek))
	check(g.challenge(derek,enemy) and g.declare_attack(0))
	check(g.confirm_blocks(1) and g.phase==g.Phase.LOCKED and !g.skip_response(0))
	for pair in g.prepare_combat(): g.hit(pair[0],pair[1])
	g.finish_combat()
	check(!enemy.forced and enemy.granted==["Уязвимость"])
	check(g.pass_turn(1) and g.pass_turn(0))
	check(g.enter_combat(enemy) and g.declare_attack(1) and !g.enter_combat(derek,0))

	# Быстрое заклинание самого атакующего уже подтверждено. Новый ответ
	# ему не положен, очередь разыгрывается перед ударами.
	g=fresh(1)
	var neutral=g.spawn(1,C.NEUTRAL)
	victim=g.spawn(0,C.MAYA)
	g.enemy_hand=[C.JAW_PUNCH]
	check(g.enter_combat(neutral) and g.challenge(neutral,victim))
	check(g.play(0,victim,1) and g.declare_attack(1))
	check(g.confirm_blocks(0) and g.phase==g.Phase.RESOLVING)
	sim=g.forecast()
	check(g.resolve_next() and victim.life==0 and g.prepare_combat().is_empty())
	g.finish_combat()
	check(g.can_act(0) and g.hp==sim.hp and g.hp[0]==20)

func opponent():
	var g=fresh()
	var a=g.spawn(0,C.DEREK)
	var b=g.spawn(0,C.LILY)
	var x=g.spawn(1,C.LILY)
	var y=g.spawn(1,C.DEREK)
	check(g.enter_combat(a) and g.enter_combat(b) and g.declare_attack(0))
	AI.block(g)
	check(x.lane==1 and y.lane==0)
	g=fresh(1)
	var target=g.spawn(0,C.MAYA)
	check(g.play(0,null,1) and g.pass_turn(0))
	AI.arrange(g)
	check(target.forced and target.lane==0)

func _initialize():
	decks()
	strongest()
	blocks()
	forced()
	opponent()
	if !failed: print("PASS lily")
	quit(int(failed))
