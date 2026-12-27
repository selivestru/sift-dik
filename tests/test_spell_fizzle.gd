extends SceneTree

const Fixture=preload("res://tests/fixture.gd")

var failed=false
var heard=[]

func check(ok):
	if !ok:
		failed=true
		push_error("Сорванное заклинание ",get_stack())

func _initialize():
	call_deferred("run")

func entry(kind,side,targets):
	return {"kind":kind,"index":0,"side":side,"speed":"Быстрое","targets":targets,"cost":0}

func run():
	var table=load("res://table.tscn").instantiate()
	root.add_child(table)
	Fixture.start(table)
	var field=table.field
	var g=field.game
	var c=g.Catalog
	var fx=field.fizzle
	field.auto_pass=false
	# Осколки под значками очереди, но над полем и плашками.
	check(fx.z_index<field.spells.z_index and fx.z_index>field.badges.z_index)
	field.sounds.played.connect(func(kind): heard.append(kind))
	check(absf(fx.LAST-field.sounds.players.spell_fizzle.stream.get_length())<.05)
	for side in 2:
		heard.clear()
		Fixture.board(field)
		var victim=g.group(side)[0]
		var other=g.group(side)[1]
		var before=Vector2i(other.power,other.life)
		victim.life=3
		var lemon=entry(c.LEMON,side,[victim])
		check(!g.fizzles(lemon))
		g.stack=[lemon,entry(c.JAW_PUNCH,1-side,[victim])]
		g.phase=g.Phase.RESOLVING
		g.initiator=side
		field.continue_exchange()
		var seen=0
		var early=false
		for i in 400:
			await process_frame
			if fx.holds(lemon):
				seen+=1
				# До конца раскола значок занимает место в очереди, лучей и рамок нет.
				if fx.blocking() and !g.stack.any(func(e): return is_same(e,lemon)): early=true
				if field.spells.outlines: early=true
			elif seen: break
		check(seen>=70 and seen<=74 and !early)
		check(heard==["low_blow","spell_fizzle"])
		check(!g.stack and field.spells.resolving_spell==null and fx.entry==null)
		check(Vector2i(other.power,other.life)==before and g.group(side).size()==1)
	# Погибла одна из двух целей: заклинание с требованием всех срывается, остальные действуют.
	Fixture.board(field)
	var allies=g.group(0)
	var pair=entry(c.TOGETHER,0,allies.duplicate())
	check(!g.fizzles(pair))
	allies[0].life=0
	check(g.fizzles(pair)==g.card_data(c.TOGETHER).get("require_all",false))
	check(field.spells.live_targets(pair).size()==1)
	check(!g.fizzles(entry(c.SECRETS,0,[])) and !field.spells.live_targets(entry(c.SECRETS,0,[])))
	# Сдача обрывает раскол.
	Fixture.board(field)
	fx.start(entry(c.LEMON,0,[]),Vector2(640,400))
	check(fx.blocking())
	field.surrender()
	check(!fx.blocking() and fx.entry==null)
	if !failed: print("PASS spell_fizzle")
	quit(int(failed))
