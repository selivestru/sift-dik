extends SceneTree

const MatchState = preload("res://core/match/match_state.gd")
var failed = false

func check(ok):
	if !ok:
		failed = true
		push_error("Check failed ", get_stack())

func _initialize():
	var game = MatchState.new()
	game.reset(false)
	check(game.hp == [20,20] and game.hand.size() == 4)
	check(game.decks[0].size() == 36 and game.enemy_hand.size() == 4)
	game.reserve[0] = 3
	check(!game.play(0) and !game.play(1))
	check(game.hand.size() == 4 and game.reserve[0] == 3)

	game.reset(true)
	var ally = game.group(0)[0]
	check(!game.play(1, game.group(1)[0]))
	check(game.play(1, ally) and ally.power == 8)
	check(game.reserve[0] == 0 and game.mana[0] == 6)
	check(game.play(2, ally) and game.stack.size() == 1 and ally.power == 8)
	game.resolve_stack()
	check(ally.power == 11 and game.mana[0] == 4)
	game.next_round()
	check(ally.power == 5 and game.turn == 7)
	check(game.mana[0] == 7 and game.reserve[0] == 3)
	for i in 8: game.deal(0)
	check(game.hand.size() == 10)
	if !failed: print("PASS match")
	quit(int(failed))
