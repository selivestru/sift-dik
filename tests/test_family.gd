extends SceneTree

const MatchState=preload("res://core/match/match_state.gd")
const C=MatchState.Catalog
var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("Дерек и Майя ",get_stack())

func fresh():
	var g=MatchState.new()
	g.reset(false,0)
	g.mana=[10,10]
	return g

func draw_and_heal():
	var g=fresh()
	g.hp[0]=19
	g.hand=[C.MAYA]
	for i in 9: g.hand.append(C.LILY)
	g.decks[0]=[C.SNOW,C.DEREK,C.LILY,C.DEREK]
	g.spawn(0,C.MAYA)
	check(g.hp[0]==19 and g.decks[0].size()==4)
	check(g.play(0) and g.hp[0]==20 and g.hand.size()==10 and g.hand.back()==C.DEREK)
	check(g.decks[0]==[C.SNOW,C.LILY,C.DEREK])
	g.enemy_hand=[C.MAYA]
	g.decks[1]=[]
	g.hp[1]=15
	check(g.play(0,null,1) and !g.ending and !g.enemy_hand and g.hp[1]==17)

func support():
	var g=fresh()
	var d=g.spawn(0,C.DEREK)
	var m=g.spawn(0,C.MAYA)
	var other=g.spawn(0,C.DEREK)
	var ally=g.spawn(0,C.CHICK)
	for u in [d,m,other,ally]: check(g.enter_combat(u))
	var sim=g.forecast()
	check(sim.units[1].barrier and sim.units[3].life==5 and !m.barrier and ally.life==4)
	check(g.declare_attack(0))
	check(m.barrier and m.life==2 and m.power==2 and !ally.barrier and ally.power==3 and ally.life==5)

func deaths():
	var g=fresh()
	var m=g.spawn(0,C.MAYA)
	var d=g.spawn(0,C.DEREK)
	var bench=g.spawn(0,C.DEREK)
	var blocker=g.spawn(1,C.NEUTRAL)
	var enemy=g.spawn(1,C.DEREK)
	check(g.enter_combat(m) and g.enter_combat(d) and g.declare_attack(0))
	check(g.enter_combat(blocker,0) and g.confirm_blocks(1))
	var sim=g.forecast()
	check(sim.hp[1]==17 and sim.units[1].power==3 and sim.units[2].granted==["Стойкость"])
	check(d.power==1 and !bench.granted and m.life==2)
	check(g.skip_response(0))
	for pair in g.prepare_combat(): g.hit(pair[0],pair[1])
	g.finish_combat()
	check(g.hp==sim.hp and d.life==4 and bench.power==3 and enemy.power==1)
	var second=g.spawn(0,C.MAYA)
	g.Combat.impact(g,blocker,second,false)
	check(d.power==5 and d.life==5 and d.granted==["Стойкость"])
	check(g.Abilities.damage(d,2)==1)
	check(g.pass_turn(1) and g.pass_turn(0))
	check(d.power==5 and d.life==4 and g.Abilities.has_skill(d,"Стойкость"))
	check(g.recall(d) and g.hand.back()==C.DEREK)
	var new_d=g.spawn(0,C.DEREK)
	check(new_d.power==1 and new_d.life==3 and !new_d.granted)
	g.Combat.impact(g,blocker,new_d,false)
	g.Combat.impact(g,blocker,g.spawn(0,C.MAYA),false)
	check(new_d.life==0 and !new_d.granted)

func spell():
	var g=fresh()
	g.hand=[C.TOGETHER]
	var a=g.spawn(0,C.CHICK)
	check(!g.can_play(C.lookup(C.TOGETHER)))
	var b=g.spawn(0,C.CHICK)
	check(!g.play(0,[a,a]) and g.play(0,[a,b]))
	var sim=g.forecast()
	check(sim.units[0].power==4 and sim.units[1].life==6 and sim.units[1].barrier)
	check(!a.barrier and b.life==4 and g.mana[0]==6)
	check(g.confirm_spells(0) and g.skip_response(1) and g.resolve_next())
	check(a.barrier and b.barrier and a.power==4 and b.life==6)
	for u in [a,b]: check(g.Abilities.damage(u,5)==0)
	g.Abilities.damage(a,6)
	g.Abilities.damage(b,3)
	check(g.pass_turn(1) and g.pass_turn(0))
	check(a.life==1 and b.life==4 and a.power==2 and !b.round_health)

func health_limit():
	var g=fresh()
	var lily=g.spawn(0,C.LILY)
	var derek=g.spawn(0,C.DEREK)
	g.Abilities.boost(g,null,derek,0,1,true)
	for unit in [lily,derek]:
		g.Abilities.boost(g,null,unit,2,2)
		g.Abilities.damage(unit,1)
	check(g.pass_turn(0) and g.pass_turn(1))
	check(lily.life==3 and derek.life==4)

func _initialize():
	for id in [C.DEREK,C.MAYA,C.TOGETHER]:
		check(C.related_ids(id).size()==(3 if id==C.TOGETHER else 4) and C.related_ids(id)[0]==id)
	draw_and_heal()
	support()
	deaths()
	spell()
	health_limit()
	if !failed: print("PASS family")
	quit(int(failed))
