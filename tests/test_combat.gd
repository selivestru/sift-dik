extends SceneTree

var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("Check failed ",get_stack())


var b
var f
var hits=[]
func _initialize(): call_deferred("run")
func record(lane,side,direct):
	hits.append([lane,side,direct])
	print(hits.back()," hp ",f.game.hp)
	check(is_equal_approx(f.contact.x,f.lane_x(lane)))
	if direct:
		check(f.contact.y==(f.FOE_FIGHT.position.y if side else f.FIGHT.end.y))
	else:
		check(f.contact.y==400)
		check(f.victim.life==0)
		check(f.striker.life==(3 if lane==0 else 0))
	if side==1:
		check(f.game.group(0,true).size()==3)
		if direct: check(f.game.hp[1]==15)
		else: check(f.game.hp[1]==20)
func run():
	b=load("res://table.tscn").instantiate()
	root.add_child(b)
	b.set_process_input(false)
	f=b.field
	f.struck.connect(record)
	var a=f.game.group(0)
	a[0].lane=1
	a[1].lane=0
	a[1].life=8
	f.game.spawn(0).lane=2
	await create_timer(.4).timeout
	f.confirm()
	await create_timer(.41).timeout
	check(f.strike_offset.y>0 and f.victim!=null)
	while f.busy: await process_frame
	check(hits==[[0,1,false],[1,1,false],[2,1,true]])
	check(f.game.group(0).size()==2 and f.game.group(0,true).is_empty())
	check(a[1].life==3 and absf(a[1].pos.y-668)<2)
	check(f.game.defending)
	f.game.hp[0]=3
	await f.confirm()
	check(hits.back()==[0,0,true] and f.game.hp[0]==0 and f.game.ending=="Поражение")
	if !failed: print("PASS combat")
	quit(int(failed))
