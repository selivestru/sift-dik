extends SceneTree

var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("Check failed ",get_stack())


var b
var f
func mouse(p,button=0,down=true):
	var e
	if button:
		e=InputEventMouseButton.new()
		e.pressed=down
		e.button_index=button
	else: e=InputEventMouseMotion.new()
	e.position=b.to_global(p)
	b._input(e)
func drop(p,q):
	mouse(p)
	mouse(p,1)
	mouse(q)
	mouse(q,1,false)
func _initialize(): call_deferred("run")
func run():
	b=load("res://table.tscn").instantiate()
	root.add_child(b)
	b.set_process_input(false)
	f=b.field
	f.area=Rect2(0,0,1280,800)
	await create_timer(.35).timeout
	mouse(Vector2(365,777),1)
	var c=f.hand[0]
	for y in [755,700,661,610,598,597,560,498,441,566,599]:
		mouse(Vector2(305,y))
		check(f.bench_slot==(2 if y<598 else -1))
		await create_timer(.28).timeout
		check(absf(c.position.y-y)<2)
		check(f.game.group(0).size()==2 and f.game.mana[0]==6)
	mouse(Vector2(305,661),1,false)
	check(f.hand.size()==6 and f.game.mana[0]==6)
	mouse(Vector2(365,777),1)
	mouse(Vector2(305,262))
	check(f.bench_slot==2)
	await create_timer(.35).timeout
	mouse(Vector2(305,262),1,false)
	check(f.hand.size()==5 and f.game.mana[0]==3)
	check(f.game.group(0).size()==3)
	await create_timer(.35).timeout
	mouse(Vector2(523,661),1)
	var unit=f.drag
	for point in [Vector2(510,590), Vector2(440,495), Vector2(640,400), Vector2(305,240), Vector2(210,225), Vector2(1068,540)]:
		mouse(point)
		check(f.fight_slot==0 and unit.lane==-1)
		await create_timer(.33).timeout
		check(unit.pos.distance_to(point)<2)
	for point in [Vector2(1092,127), Vector2(640,132), Vector2(640,660), Vector2(1150,400)]:
		mouse(point)
		check(f.fight_slot==-1)
	mouse(Vector2(1092,127),1,false)
	check(unit.lane==-1)
	await create_timer(.4).timeout
	drop(unit.pos,Vector2(640,265))
	check(unit.lane==0 and unit.side==0)
	await create_timer(.35).timeout
	mouse(f.game.group(0)[0].pos,1)
	mouse(Vector2(264,488))
	check(f.fight_slot==1)
	await create_timer(.35).timeout
	mouse(Vector2(264,488),2)
	check(f.fight_slot==-1 and f.game.group(0,true).size()==1)
	await create_timer(.35).timeout
	drop(f.game.group(0)[0].pos,Vector2(264,488))
	for i in 3: f.game.spawn(0)
	mouse(Vector2.ZERO)
	await create_timer(.35).timeout
	mouse(Vector2(530,780),1)
	check(f.drag==null and f.warning.modulate.a==1 and f.hand.size()==5)
	await create_timer(.35).timeout
	mouse(Vector2(0,0))
	await create_timer(.35).timeout
	for i in 4:
		drop(f.game.group(0)[0].pos,Vector2(286,475))
		await create_timer(.21).timeout
	check(f.game.group(0,true).size()==6)
	await create_timer(.35).timeout
	var first=f.game.group(0,true).filter(func(u): return u.lane==0)[0]
	mouse(first.pos)
	await create_timer(.35).timeout
	mouse(first.pos,2)
	check(b.viewing==0)
	mouse(first.pos,2)
	drop(first.pos,Vector2(320,650))
	check(is_same(f.game.group(0).back(),first))
	f.reset(true)
	f.game.defending=true
	f.game.group(1)[0].lane=0
	await create_timer(.35).timeout
	f.game.group(1,true)[0].lane=-1
	f.game.group(0)[0].lane=0
	f.game.defending=false
	await create_timer(.35).timeout
	f.game.group(0,true)[0].lane=-1
	f.game.group(1)[0].lane=0
	f.game.defending=true
	await create_timer(.35).timeout
	check(f.can_enter(f.game.group(0)[0]))
	check(!f.can_enter(f.game.group(1)[0]))
	drop(f.game.group(0)[0].pos,Vector2(640,495))
	await create_timer(.35).timeout
	mouse(f.game.group(0)[0].pos,1)
	check(!f.can_enter(f.game.group(0)[0]))
	check(f.drag==null and f.warning.modulate.a==1)
	await create_timer(.35).timeout
	if !failed: print("PASS drag")
	quit(int(failed))
