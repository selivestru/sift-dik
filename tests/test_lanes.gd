extends SceneTree

const MatchState=preload("res://core/match/match_state.gd")
const C=preload("res://cards/catalog.gd")
var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("Check failed ",get_stack())

func _initialize():
	for side in 2:
		check_combat(side)
		check_return(side)
	if !failed: print("PASS lanes")
	quit(int(failed))

func check_combat(side):
	var game=MatchState.new()
	game.reset(false,side)
	var other=1-side
	var attackers=[]
	var defenders=[]
	for i in 4:
		attackers.append(game.spawn(side))
		defenders.append(game.spawn(other))
	check(!game.declare_attack(side))
	check(!game.enter_combat(defenders[0],0))
	for i in [2,0,3,1]: check(game.enter_combat(attackers[i]))
	check(game.enter_combat(attackers[2],2))
	check(attackers[3].lane==0 and attackers[2].lane==2)
	check(game.return_to_bench(attackers[0]))
	check(attackers[2].lane==1 and attackers[1].lane==2)
	check(game.declare_attack(side))
	check(!game.return_to_bench(attackers[1]) and !game.enter_combat(attackers[0]))
	check(!game.confirm_blocks(side) and game.prepare_combat().is_empty())
	check(!game.enter_combat(defenders[0],3))
	check(game.enter_combat(defenders[0],1))
	check(!game.enter_combat(defenders[1],1))
	check(game.enter_combat(defenders[1],2))
	check(game.enter_combat(defenders[1],1))
	check(defenders[0].lane==2 and defenders[1].lane==1)
	check(game.return_to_bench(defenders[1]) and defenders[0].lane==2)
	check(game.enter_combat(defenders[1],0))
	check(game.enter_combat(defenders[1],1))
	check(game.confirm_blocks(other))
	check(game.skip_response(side))
	check(!game.enter_combat(defenders[0],0) and !game.return_to_bench(defenders[1]))
	check(!game.enter_combat(defenders[2],0) and !game.pass_turn(other))
	defenders[1].life=0
	attackers[1].life=9
	defenders[0].life=9
	var pairs=game.prepare_combat()
	check(pairs.size()==2)
	if pairs.size()!=2: return
	check(is_same(pairs[0][0],attackers[3]) and pairs[0][1]==null)
	check(is_same(pairs[1][0],attackers[1]) and is_same(pairs[1][1],defenders[0]))
	for pair in pairs: game.hit(pair[0],pair[1])
	check(game.hp[other]==17 and attackers[2].life==3 and defenders[1].lane==1)
	game.finish_combat()
	# Не атаковавший остаётся первым, остальные садятся в боевом порядке 3, 2, 1.
	for i in 4: check(is_same(game.group(side)[i],attackers[[0,3,2,1][i]]))
	check(is_same(game.group(other)[1],defenders[2]) and game.priority==other)

	game.reset(false,side)
	var attacker=game.spawn(side)
	var blocker=game.spawn(other)
	check(game.enter_combat(attacker) and game.declare_attack(side))
	check(game.enter_combat(blocker,0) and game.confirm_blocks(other))
	check(game.skip_response(side))
	attacker.life=0
	check(game.prepare_combat().is_empty())
	game.finish_combat()
	check(game.can_act(other) and !game.attack_available and blocker.life==3)
	check(game.hp==[20,20] and game.group(side).is_empty())

# Джози, Майя, Дерек атакуют как Дерек, Джози, Майя. Джози гибнет: на скамейке Дерек, Майя.
func check_return(side):
	var game=MatchState.new()
	game.reset(false,side)
	var other=1-side
	var josy=game.spawn(side,C.JOSY)
	var home=game.spawn(side,C.LILY)
	var maya=game.spawn(side,C.MAYA)
	var derek=game.spawn(side,C.DEREK)
	var first=game.spawn(other,C.DEREK)
	var second=game.spawn(other,C.DEREK)
	for u in [derek,josy,maya]: check(game.enter_combat(u))
	check(game.declare_attack(side))
	check(game.enter_combat(second,0) and game.enter_combat(first,2))
	check(game.confirm_blocks(other) and game.skip_response(side))
	check(game.prepare_combat().size()==3)
	josy.life=0
	game.finish_combat()
	var row=game.group(side)
	check(row.size()==3 and is_same(row[0],home) and is_same(row[1],derek) and is_same(row[2],maya))
	# Блокировавшие тоже сохраняют боевой порядок.
	row=game.group(other)
	check(row.size()==2 and is_same(row[0],second) and is_same(row[1],first))
