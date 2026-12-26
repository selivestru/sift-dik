extends SceneTree

const Fixture=preload("res://tests/fixture.gd")
const C=preload("res://cards/catalog.gd")

var failed=false
var f

func check(ok):
	if !ok:
		failed=true
		push_error("chain grab ",get_stack())

func _initialize(): call_deferred("run")

func hold(unit,slot):
	f.drag=unit
	f.pointer=Vector2(f.lane_x(slot),f.FOE_FIGHT.get_center().y)
	f.update_slots()

func drop():
	f.place(f.drag)
	f.drag=null
	f.fight_slot=-1

func player():
	Fixture.board(f)
	var game=f.game
	var foes=game.group(1)
	var hook=game.spawn(0,C.NEUTRAL)
	var plain=game.group(0)[0]
	check(game.enter_combat(hook) and game.enter_combat(plain))
	await create_timer(.4).timeout
	# Обычному бойцу неуязвимого врага не удержать.
	hold(foes[0],plain.lane)
	f.chains.advance(.1)
	check(f.chains.active.is_empty())
	# Пока врага держат, цепь вылетает, но карту не дёргает.
	hold(foes[0],hook.lane)
	f.chains.advance(.08)
	var effect=f.chains.find(foes[0])
	check(effect.time<0 and effect.reach>0 and effect.reach<1 and effect.tint==f.chains.GOLD_TINT)
	check(f.chains.tug(foes[0])==Vector2.ZERO)
	# Врага унесли: цепь втягивается.
	f.fight_slot=-1
	f.chains.advance(.2)
	check(f.chains.active.is_empty())
	hold(foes[0],hook.lane)
	drop()
	check(foes[0].forced and f.chains.find(foes[0]).time==0)
	# Второй захват не сбивает первый, цвет зависит от навыка.
	foes[1].granted=["Уязвимость"]
	hold(foes[1],plain.lane)
	drop()
	check(foes[1].forced and f.chains.active.size()==2)
	check(f.chains.find(foes[1]).tint==f.chains.VIOLET_TINT)
	f.chains.advance(.04)
	check(f.chains.tug(foes[0]).y>20 and f.chains.tug(hook).y>0 and f.chains.tug(game.spawn(0,C.DEREK))==Vector2.ZERO)
	check(f.chains.active.all(func(e): return e.view.visible))
	# Снятый блок обрывает цепь, вторая догорает сама.
	check(game.challenge(hook,null) or !foes[0].forced)
	f.chains.advance(.01)
	check(f.chains.find(foes[0])==null and f.chains.active.size()==1)
	f.chains.advance(1)
	check(f.chains.active.is_empty() and f.chains.tug(foes[1])==Vector2.ZERO)
	await process_frame
	check(f.chains.get_child_count()==0)

func opponent():
	Fixture.board(f)
	f.pointer=Vector2(-500,-500)
	var game=f.game
	var row=[game.spawn(1,C.NEUTRAL),game.spawn(1,C.NEUTRAL)]
	var prey=game.group(0)
	game.round_owner=1
	game.priority=1
	game.attack_available=true
	for i in 2: check(game.enter_combat(row[i]) and game.challenge(row[i],prey[i]))
	f.animate_opponent_formation(row)
	await create_timer(.3).timeout
	check(f.chains.active.size()==1 or f.chains.active.size()==2)
	await create_timer(.3).timeout
	check(prey.slice(0,2).any(func(u): return f.chains.find(u)!=null))
	f.clear_board()
	check(f.chains.active.is_empty())

func run():
	var table=load("res://table.tscn").instantiate()
	root.add_child(table)
	table.set_process_input(false)
	Fixture.start(table)
	f=table.field
	f.auto_pass=false
	await player()
	await opponent()
	if !failed: print("PASS chain_grab")
	quit(int(failed))
