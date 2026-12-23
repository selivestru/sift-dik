extends SceneTree

const Fixture=preload("res://tests/fixture.gd")

const MatchState=preload("res://core/match/match_state.gd")
const Phase=MatchState.Phase
var failed=false
var g=MatchState.new()
var ally
var foe

# Проверяем будущие эффекты без изменения игровой колоды.
class EffectMatch extends MatchState:
	func card_data(kind):
		match kind:
			10: return {"energy":0,"speed":"Быстрое","targets":0,"draw":1}
			11: return {"energy":0,"speed":"Взрывное","targets":0,"damage":20}
			12: return {"energy":0,"speed":"Быстрое","targets":0,"heal":5}
			13: return {"energy":0,"speed":"Быстрое","targets":0,"damage":20}
			14: return {"energy":0,"speed":"Быстрое","targets":2,"power_bonus":2}
		return super.card_data(kind)

func check(ok):
	if !ok:
		failed=true
		push_error("Check failed ",get_stack())

func reset():
	Fixture.round_six(g)
	ally=g.group(0)[0]
	foe=g.group(1)[0]

func _initialize():
	reset()
	check(g.play(5,ally) and !g.can_attack(0))
	check(!g.play(5,ally) and !g.play(0) and !g.pass_turn(0))
	check(g.play(3,ally) and !g.move_spell(0,1))
	check(g.mana[0]==4 and g.reserve[0]==0 and g.hand.size()==8)
	check(g.play(1,ally) and ally.power==5)
	check(g.pending[0].index==4 and g.pending[1].index==2)
	check(!g.retarget(1,[foe]) and g.retarget(1,[g.group(0)[1]]))
	check(g.cancel_spell(1) and g.cancel_spell(0))
	check(g.mana[0]==4 and g.reserve[0]==2 and g.hand.size()==7)
	check(g.can_attack(0) and ally.power==5)

	reset()
	g.hand=[3,2,2,1]
	var second=g.group(0)[1]
	check(g.play(0,ally) and g.play(1,ally) and g.play(2,second))
	check(g.move_spell(1,2) and is_same(g.pending[1].targets[0],second))
	check(g.confirm_spells(0) and g.hand==[1] and g.priority==1)
	check(!g.cancel_spell(0) and !g.resolve_next() and !g.pass_turn(1))
	check(!g.play(5,foe,1) and !g.play(0,null,1))
	check(g.play(3,foe,1) and !g.skip_response(1) and g.confirm_spells(1))
	check(g.play(0,ally) and g.priority==0 and g.skip_response(0))
	check(g.resolve_next() and foe.power==5 and ally.power==5)
	check(g.resolve_next() and ally.power==8 and second.power==1)
	second.life=0
	check(g.resolve_next() and second.power==1)
	check(g.resolve_next() and ally.power==11 and g.can_act(1) and !g.passed)

	reset()
	g.hand=[2,2,2,2,2,1]
	g.enemy_hand=g.hand.duplicate()
	g.mana=[10,10]
	g.reserve=[3,3]
	check(g.enter_combat(ally))
	for i in 5: check(g.play(i,ally))
	check(g.declare_attack(0) and g.phase==Phase.BLOCK)
	for i in 5: check(g.play(i,foe,1))
	check(g.enter_combat(foe,0) and g.confirm_blocks(1))
	check(g.stack.size()==10 and g.phase==Phase.RESPONSE)
	g.hand.append(2)
	check(!g.play(1,ally) and g.play(0,ally))
	check(!g.return_to_bench(ally) and !g.confirm_blocks(1))
	check(g.skip_response(0) and g.prepare_combat().is_empty())
	for i in 10: check(g.resolve_next())
	check(ally.power==21 and foe.power==17 and g.prepare_combat().size()==1)

	reset()
	check(g.enter_combat(ally) and !g.play(5,ally))
	check(g.play(3,ally) and g.declare_attack(0))
	check(g.play(1,foe,1) and g.confirm_blocks(1))
	check(g.phase==Phase.RESOLVING and g.resolve_next() and g.phase==Phase.LOCKED)
	check(g.prepare_combat().size()==1 and ally.power==6)

	reset()
	check(g.enter_combat(ally) and g.declare_attack(0))
	check(g.play(3,foe,1) and g.confirm_blocks(1))
	check(g.phase==Phase.RESPONSE and g.play(3,ally) and g.confirm_spells(0))
	check(g.skip_response(1) and g.resolve_next() and g.resolve_next())
	check(g.phase==Phase.LOCKED and g.prepare_combat().size()==1)

	g=EffectMatch.new()
	reset()
	g.hand=[12]
	g.enemy_hand=[11]
	check(g.play(0) and g.confirm_spells(0))
	check(g.play(0,null,1) and g.ending=="Поражение")
	check(g.displayed_hp(0)==-2)
	check(!g.skip_response(1) and !g.resolve_next())
	reset()
	g.hand=[12]
	g.enemy_hand=[13]
	check(g.play(0) and g.confirm_spells(0))
	check(g.play(0,null,1) and g.confirm_spells(1) and g.skip_response(0))
	check(g.forecast().hp[0]==5 and g.hp[0]==18)
	check(g.resolve_next() and !g.ending and g.hp[0]==0)
	check(g.displayed_hp(0)==-2 and g.forecast().displayed_hp[0]==5)
	check(g.resolve_next() and !g.ending and g.hp[0]==5)
	check(g.displayed_hp(0)==5)
	reset()
	g.hand=[2,10]
	check(g.play(0,ally) and g.play(1) and g.confirm_spells(0) and g.skip_response(1))
	g.decks[0]=[]
	var preview=g.forecast()
	check(preview.ending=="Поражение" and preview.units[0].power==2 and !g.ending)
	check(g.resolve_next() and g.ending=="Поражение" and !g.resolve_next() and ally.power==2)
	reset()
	g.hand=[14]
	second=g.group(0)[1]
	check(!g.play(0,[ally,ally]) and g.play(0,[ally,second]))
	check(g.confirm_spells(0) and g.skip_response(1))
	second.life=0
	check(g.resolve_next() and ally.power==4 and second.power==1)
	if !failed: print("PASS spells")
	quit(int(failed))
