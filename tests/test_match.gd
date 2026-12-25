extends SceneTree

const Fixture=preload("res://tests/fixture.gd")

const MatchState = preload("res://core/match/match_state.gd")
var failed = false

func check(ok):
	if !ok:
		failed = true
		push_error("Check failed ", get_stack())

func _initialize():
	var game = MatchState.new()
	game.reset(false,0)
	check(game.hp == [20,20] and game.hand.size() == 5)
	check(game.decks[0].size() == 35 and game.enemy_hand.size() == 5)
	game.reserve[0] = 3
	check(!game.play(0) and !game.play(1))
	check(game.hand.size() == 5 and game.reserve[0] == 3)

	Fixture.round_six(game)
	var ally = game.group(0)[0]
	var foe=game.group(1)[0]
	check(game.play(3,ally) and game.cancel_spell(0))
	check(game.play(1, ally) and ally.life == 2)
	check(game.reserve[0] == 1 and game.mana[0] == 6)
	check(game.play(2, foe) and game.pending.size() == 1 and ally.life == 2)
	check(game.confirm_spells(0) and game.skip_response(1) and game.resolve_next())
	check(foe.stunned and foe.life==1 and game.mana[0] == 4)
	check(game.priority==1 and game.pass_turn(1) and game.pass_turn(0))
	check(!foe.stunned and game.turn == 7)
	check(game.mana[0] == 7 and game.reserve[0] == 3)
	for i in 8: game.deal(0)
	check(game.hand.size() == 10)
	for first in 2:
		game.reset(false,first)
		check(game.round_owner==first and game.priority==first and !game.passed)
		check(game.history[0].round==1 and game.history[0].side==first)
		for i in 10:
			var owner=(first+i)%2
			check(game.can_attack(owner) and !game.can_attack(1-owner))
			check(!game.pass_turn(1-owner))
			check(game.pass_turn(owner) and game.turn==i+1)
			check(game.passed and !game.pass_turn(owner))
			check(game.pass_turn(1-owner) and !game.passed)
			check(game.turn==i+2 and game.units.is_empty())
			check(game.reserve==([1,1] if i==0 else [3,3]))
		check(game.mana==[10,10] and game.hand.size()==10 and game.enemy_hand.size()==10)
		check(game.decks[0].size()==25 and game.decks[1].size()==25)
		check(game.history.back().event=="overflow")

	Fixture.round_six(game)
	check(game.pass_turn(0) and !game.play(0))
	check(game.play(0,null,1) and !game.passed and game.can_attack(0))
	check(game.mana[1]==0 and game.enemy_hand.size()==5)
	check(game.play(0) and game.pass_turn(1))
	ally=game.group(0)[0]
	check(!game.play(0,null) and game.passed)
	check(game.play(0,ally) and !game.passed and game.priority==0)
	check(game.pass_turn(0) and game.turn==6 and game.priority==1)
	check(game.pass_turn(1) and game.turn==7 and ally.power==2)

	Fixture.round_six(game)
	ally=game.group(0)[0]
	game.enter_combat(ally)
	check(!game.pass_turn(0) and !game.play(0))
	check(game.declare_attack(0) and !game.attack_available)
	check(game.confirm_blocks(1) and game.prepare_combat().size()==1)
	check(!game.pass_turn(1) and game.prepare_combat().is_empty())
	game.finish_combat()
	check(game.turn==6 and game.can_act(1) and !game.passed)
	check(game.pass_turn(1) and !game.can_enter(ally))
	check(game.play(0) and !game.passed)

	for side in 2:
		game.reset(false,0)
		game.decks[side]=[0]
		game.deal(side)
		check(!game.ending)
		game.deal(side)
		check(game.ending==("Победа" if side else "Поражение"))
		check(!game.pass_turn(0) and !game.play(0))
	game.reset(false,1)
	game.decks=[[],[]]
	check(game.pass_turn(1) and game.pass_turn(0) and game.ending=="Ничья")
	for side in 2:
		game.reset(false,side)
		check(!game.should_auto_pass(side) and !game.should_auto_pass(1-side))
		game.mana[side]=0
		check(game.should_auto_pass(side))
		var unit=game.spawn(side)
		check(!game.should_auto_pass(side))
		game.attack_available=false
		check(game.should_auto_pass(side))
		game.reserve[side]=1
		check(!game.should_auto_pass(side))
		game.reserve[side]=0
		game.mana[side]=4
		for i in 5: game.spawn(side)
		var cards=game.enemy_hand if side else game.hand
		cards.assign([0])
		check(!game.should_auto_pass(side))
		check(!game.play(0,null,side))
		check(!game.play(0,game.spawn(1-side),side))
		check(!game.play(0,unit.duplicate(),side))
		check(game.mana[side]==4 and cards.size()==1)
		var before=game.history.size()
		var next=game.group(side)[1]
		check(game.play(0,unit,side))
		check(game.history.size()==before+1 and game.history.back().event=="replace")
		check(game.group(side).size()==6 and !is_same(game.group(side)[0],unit))
		check(is_same(game.group(side)[1],next) and game.can_act(1-side))
		check(game.mana[side]==0 and cards.is_empty() and !game.play(0,unit,side))
	Fixture.round_six(game)
	game.attack_available=false
	game.mana[0]=1
	check(game.play(3,game.group(1)[0]) and !game.should_auto_pass(0))
	if !failed: print("PASS match")
	quit(int(failed))
