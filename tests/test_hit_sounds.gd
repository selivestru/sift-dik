extends SceneTree

const Fixture=preload("res://tests/fixture.gd")
const C=preload("res://cards/catalog.gd")

var failed=false
var f
var heard=[]

func check(ok):
	if !ok:
		failed=true
		push_error("hit sounds ",heard," ",get_stack())

func _initialize(): call_deferred("run")

# Один удар в новой расстановке. Возвращает звуки по порядку.
func strike(kind,blocked,mutual=true,setup=Callable()):
	Fixture.board(f)
	var attacker=f.game.spawn(0,kind)
	attacker.lane=0
	var blocker=f.game.group(1)[0] if blocked else null
	if blocker: blocker.lane=0
	if setup.is_valid(): setup.call(attacker,blocker)
	await create_timer(.4).timeout
	heard.clear()
	await f.strike(attacker,blocker,mutual)
	return heard.duplicate()

func run():
	var table=load("res://table.tscn").instantiate()
	table.menu.audio_path="user://test_hit_sounds_%s.cfg" % OS.get_process_id()
	root.add_child(table)
	table.set_process_input(false)
	table.menu.set_effects_volume(40)
	Fixture.start(table)
	f=table.field
	check(is_equal_approx(f.sounds.volume,.4))
	table.menu.set_effects_volume(70)
	check(is_equal_approx(f.sounds.volume,.7) and is_equal_approx(f.sounds.players.unit.volume_linear,.7))
	check(is_equal_approx(f.sounds.players.shockwave.volume_linear,.7*f.sounds.GAIN.shockwave))
	for player in f.sounds.players.values(): check(player.stream.get_length()>0)
	f.sounds.played.connect(func(kind): heard.append(kind))

	check(await strike(C.DEREK,true)==["unit"])
	check(await strike(C.DEREK,false)==["nexus"])
	# Щит гасит урон, но удар всё равно слышно.
	check(await strike(C.DEREK,true,true,func(_a,b): b.barrier=true)==["unit"])
	# Пробивание с излишком: один общий звук, луч до Репутации летит без своего.
	var weak=func(_a,b): b.life=1
	check(await strike(C.TRIAD,true,false,weak)==["overwhelm"])
	# Без излишка Пробивание звучит как обычный удар.
	var tough=func(_a,b): b.life=20
	check(await strike(C.TRIAD,true,false,tough)==["unit"])
	DirAccess.remove_absolute(table.menu.audio_path)
	if !failed: print("PASS hit_sounds")
	quit(int(failed))
