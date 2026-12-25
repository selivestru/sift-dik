extends SceneTree

const Fixture=preload("res://tests/fixture.gd")

const MatchState=preload("res://core/match/match_state.gd")
const Phase=MatchState.Phase
var failed=false
const C=MatchState.Catalog
var g=MatchState.new()
var ally
var foe

# События без аналогов в коллекции. Отрицательные ключи не пересекаются с ID карт.
class EffectMatch extends MatchState:
	const DRAW=-1
	const BURST_DAMAGE=-2
	const HEAL=-3
	const FAST_DAMAGE=-4

	func card_data(kind):
		match kind:
			DRAW: return {"energy":0,"speed":"Быстрое","targets":0,"draw":1}
			BURST_DAMAGE: return {"energy":0,"speed":"Взрывное","targets":0,"damage":20}
			HEAL: return {"energy":0,"speed":"Быстрое","targets":0,"heal":5}
			FAST_DAMAGE: return {"energy":0,"speed":"Быстрое","targets":0,"damage":20}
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
	check(g.play(5,g.group(0)) and !g.can_attack(0))
	check(!g.play(5,g.group(0)) and !g.play(0) and !g.pass_turn(0))
	check(g.play(3,foe) and !g.move_spell(0,1))
	check(g.mana[0]==1 and g.reserve[0]==0 and g.hand.size()==8)
	check(g.play(1,1) and g.hp[1]==19)
	check(g.pending[0].index==4 and g.pending[1].index==2)
	check(g.retarget(1,[ally]) and !g.retarget(1,[0]) and g.retarget(1,[g.group(1)[1]]))
	check(g.cancel_spell(1) and g.cancel_spell(0))
	# Снежок уже сыгран, поэтому его оплатили из резерва.
	check(g.mana[0]==6 and g.reserve[0]==1 and g.hand.size()==7)
	check(g.can_attack(0) and g.hp[1]==19)
	check(g.play(g.hand.find(C.TRIAD)) and g.mana[0]==0)

	# Отмена первого заклинания не оставляет свободный резерв при оплате второго.
	for side in 2:
		reset()
		g.priority=side
		g.mana[side]=6
		g.reserve[side]=2
		check(g.play(5,g.group(side),side) and g.play(3,foe,side))
		check(g.cancel_spell(0) and g.mana[side]==5 and g.reserve[side]==0)
		check(g.confirm_spells(side) and g.skip_response(1-side) and g.resolve_next())
		check(g.mana[side]==5 and g.reserve[side]==0 and foe.stunned)

	reset()
	g.hand=[C.TOGETHER,C.LOW_BLOW,C.LOW_BLOW,C.SNOW]
	g.mana[0]=10
	var second=g.group(1)[1]
	second.life=1
	check(g.play(0,g.group(0)) and g.play(1,foe) and g.play(2,second))
	check(g.move_spell(1,2) and is_same(g.pending[1].targets[0],second))
	check(g.confirm_spells(0) and g.hand==[C.SNOW] and g.priority==1)
	check(!g.cancel_spell(0) and !g.resolve_next() and !g.pass_turn(1))
	check(!g.play(5,g.group(1),1) and !g.play(0,null,1))
	check(g.play(3,ally,1) and !g.skip_response(1) and g.confirm_spells(1))
	check(g.play(0,second) and second.life==0 and g.priority==0 and g.skip_response(0))
	check(g.priority==1 and g.phase==Phase.RESPONSE and !g.resolve_next() and g.skip_response(1))
	check(g.resolve_next() and ally.life==1 and ally.stunned and !foe.stunned)
	check(g.resolve_next() and foe.life==1 and foe.stunned)
	check(g.resolve_next() and !second.stunned and !ally.barrier)
	check(g.resolve_next() and ally.life==3 and ally.barrier and g.can_act(1) and !g.passed)

	reset()
	g.hand=[C.LOW_BLOW,C.LOW_BLOW,C.LOW_BLOW,C.LOW_BLOW,C.LOW_BLOW,C.SNOW]
	g.enemy_hand=g.hand.duplicate()
	# Для нагрузки на очередь выдаём обеим сторонам достаточно Энергии на пять быстрых.
	g.mana=[16,16]
	g.reserve=[0,0]
	check(g.enter_combat(ally))
	for i in 5: check(g.play(i,foe))
	check(g.declare_attack(0) and g.phase==Phase.BLOCK)
	for i in 4: check(g.play(i,ally,1))
	check(!g.play(4,ally,1) and g.mana[1]==4)
	check(g.enter_combat(foe,0) and g.confirm_blocks(1))
	check(g.stack.size()==9 and g.phase==Phase.RESPONSE)
	g.hand.append(C.LOW_BLOW)
	g.reserve[0]=3
	check(!g.play(1,foe) and g.play(0,1))
	check(!g.return_to_bench(ally) and !g.confirm_blocks(1))
	var full_stack=g.forecast()
	check(g.skip_response(0) and g.prepare_combat().is_empty() and g.skip_response(1))
	for i in 9: check(g.resolve_next())
	check(ally.life==0 and foe.life==0 and !g.prepare_combat() and g.hp[1]==19)
	check(g.hp==full_stack.hp and full_stack.units[0].life==0 and full_stack.units[2].life==0)

	reset()
	check(g.enter_combat(ally) and !g.play(5,g.group(0)+[ally]))
	check(g.play(3,foe) and g.declare_attack(0))
	check(g.play(1,1,1) and g.confirm_blocks(1))
	check(g.phase==Phase.RESPONSE and g.priority==0 and g.skip_response(0))
	check(g.phase==Phase.RESOLVING and g.resolve_next() and g.phase==Phase.LOCKED)
	check(g.prepare_combat().size()==1 and foe.stunned and ally.power==3)

	reset()
	check(g.enter_combat(ally) and g.declare_attack(0))
	check(g.play(3,ally,1) and g.confirm_blocks(1))
	check(g.phase==Phase.RESPONSE and g.play(3,foe) and g.confirm_spells(0))
	check(g.skip_response(1) and g.resolve_next() and g.resolve_next())
	check(g.phase==Phase.LOCKED and !g.prepare_combat() and ally.stunned and foe.stunned)

	# Нет ни блока, ни очереди. Обе стороны играют взрывные, затем
	# защитник добавляет быстрое. Только отказ атакующего запускает очередь.
	reset()
	check(g.enter_combat(ally) and g.declare_attack(0))
	check(g.play(1,0,1) and g.confirm_blocks(1) and g.stack.is_empty())
	check(g.phase==Phase.RESPONSE and g.priority==0 and !g.prepare_combat())
	check(g.play(1,1) and g.skip_response(0) and g.priority==1)
	check(g.play(2,ally,1) and g.confirm_spells(1))
	var burst_preview=g.forecast()
	check(g.skip_response(0) and g.resolve_next() and !g.prepare_combat())
	g.finish_combat()
	check(ally.stunned and g.hp==burst_preview.hp and g.hp==[17,19] and g.can_act(1))

	# Взрывное до объявления атаки не даёт атакующему лишнее окно.
	reset()
	check(g.play(1,1) and g.enter_combat(ally) and g.declare_attack(0))
	check(g.confirm_blocks(1) and g.phase==Phase.LOCKED)

	g=EffectMatch.new()
	reset()
	g.hand=[EffectMatch.HEAL]
	g.enemy_hand=[EffectMatch.BURST_DAMAGE]
	check(g.play(0) and g.confirm_spells(0))
	check(g.play(0,null,1) and g.ending=="Поражение")
	check(g.displayed_hp(0)==-2)
	check(!g.skip_response(1) and !g.resolve_next())
	reset()
	g.hand=[EffectMatch.HEAL]
	g.enemy_hand=[EffectMatch.FAST_DAMAGE]
	check(g.play(0) and g.confirm_spells(0))
	check(g.play(0,null,1) and g.confirm_spells(1) and g.skip_response(0))
	check(g.forecast().hp[0]==5 and g.hp[0]==18)
	check(g.resolve_next() and !g.ending and g.hp[0]==0)
	check(g.displayed_hp(0)==-2 and g.forecast().displayed_hp[0]==5)
	check(g.resolve_next() and !g.ending and g.hp[0]==5)
	check(g.displayed_hp(0)==5)
	reset()
	g.hand=[C.LOW_BLOW,EffectMatch.DRAW]
	check(g.play(0,foe) and g.play(1) and g.confirm_spells(0) and g.skip_response(1))
	g.decks[0]=[]
	var preview=g.forecast()
	check(preview.ending=="Поражение" and preview.units[2].life==3 and !g.ending)
	check(g.resolve_next() and g.ending=="Поражение" and !g.resolve_next() and foe.life==3)
	reset()
	g.hand=[C.TOGETHER]
	second=g.group(0)[1]
	check(!g.play(0,[ally,ally]) and g.play(0,[ally,second]))
	check(g.confirm_spells(0) and g.skip_response(1))
	check(g.recall(second))
	check(g.resolve_next() and ally.power==4 and ally.barrier and !second.barrier)
	if !failed: print("PASS spells")
	quit(int(failed))
