extends SceneTree

const Game=preload("res://core/match/match_state.gd")
const C=Game.Catalog
var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("Джози ",get_stack())

func advance(g):
	check(g.pass_turn(g.priority))
	check(g.pass_turn(g.priority))

func _initialize():
	var g=Game.new()
	g.reset(false,0)
	check(C.related_ids(C.JOSY)==[C.JOSY,C.TRIAD] and g.decks[0].count(C.JOSY)==3)
	check(C.deck_matches_factions([C.JOSY],["hots"]) and !C.deck_matches_factions([C.JOSY],["diks"]))
	g.hand=[C.JOSY]
	g.mana[0]=2
	check(g.play(0) and g.mana[0]==0 and g.reserve==[1,0])
	var josy=g.units[0]
	check(josy.power==2 and josy.life==2)
	g.reserve[1]=2
	var first=g.spawn(1,C.JOSY)
	var second=g.spawn(1,C.JOSY)
	check(g.reserve==[1,3] and is_same(g.Abilities.weakest_ally(g,1),first))
	advance(g)
	for u in [josy,first,second]:
		check(u.power==3 and u.life==3 and u.granted.is_empty())
	check(g.reserve[0]==1)
	advance(g)
	check(josy.power==4 and josy.life==4 and josy.granted_health==2)
	g.reset(false,0)
	var maya=g.spawn(0,C.MAYA)
	josy=g.spawn(0,C.JOSY)
	# При равных атаке, здоровье и стоимости берётся первый на скамейке.
	check(is_same(g.Abilities.weakest_ally(g,0),maya))
	maya.life=3
	check(is_same(g.Abilities.weakest_ally(g,0),josy))
	maya.life=1
	check(is_same(g.Abilities.weakest_ally(g,0),maya))
	var derek=g.spawn(0,C.DEREK)
	g.Abilities.round_stats(g,josy,derek,{"power_bonus":3})
	advance(g)
	check(derek.power==2 and derek.life==4 and maya.life==1)
	g.decks[0]=[]
	advance(g)
	check(g.ending=="Поражение" and maya.life==1)
	if !failed: print("PASS josy")
	quit(int(failed))
