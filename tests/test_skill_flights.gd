extends SceneTree

const Fixture=preload("res://tests/fixture.gd")

var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("Полёт навыка ",get_stack())

func step(fx,delta):
	fx.advance(delta)
	fx.crystal.advance()

func _initialize():
	call_deferred("run")

func run():
	var table=load("res://table.tscn").instantiate()
	root.add_child(table)
	Fixture.start(table)
	var field=table.field
	var game=field.game
	var fx=field.flights
	for side in 2:
		for before in 4:
			Fixture.board(field)
			game.reserve[side]=before
			var source=game.spawn(side,game.Catalog.JOSY)
			check(fx.active.size()==1)
			var flight=fx.active[0]
			check(is_same(flight.source,source) and flight.full==(before==3))
			check(game.reserve[side]==mini(before+1,3))
			check(fx.visible_reserve(side,game.reserve[side])==before)
			check(flight.wait==fx.LANDING)
			fx.advance(flight.wait)
			var crystal=fx.crystal
			var neighbor=game.group(side)[0]
			neighbor.pos.x=source.pos.x-105
			var effect=crystal.active[0]
			step(fx,.15)
			check(effect.view.visible and crystal.place(effect,0).pos==crystal.portrait(effect))
			check(crystal.push(source)!=Vector2.ZERO and crystal.squash(source)<1 and crystal.jolt(side)==Vector2.ZERO)
			step(fx,.40)
			check(fx.visible_reserve(side,game.reserve[side])==before and !effect.shards)
			# Соседа толкает, карты другой стороны стоят на месте.
			check(crystal.push(neighbor).x<0 and crystal.push(game.group(1-side)[0])==Vector2.ZERO)
			step(fx,.08)
			check(crystal.place(effect,effect.time).pos.is_equal_approx(Vector2(field.BUTTON.x-2+19*mini(before,2),273 if side else 527)))
			check(!effect.view.visible and crystal.jolt(side)!=Vector2.ZERO and crystal.jolt(1-side)==Vector2.ZERO)
			check(effect.shards.size()==(15 if before==3 else 30))
			check(fx.visible_reserve(side,game.reserve[side])==game.reserve[side])
			step(fx,.8)
			check(fx.active.is_empty() and crystal.active.is_empty() and crystal.push(source)==Vector2.ZERO)
		Fixture.board(field)
		var target=game.group(1-side)[0]
		var other=game.spawn(1-side,game.Catalog.LILY)
		check(fx.active.is_empty())
		game.priority=side
		var hand=game.enemy_hand if side else game.hand
		check(game.play(hand.find(game.Catalog.LILY),null,side))
		check(fx.pending_mark(target) and !fx.pending_mark(other))
		check(game.Abilities.has_skill(target,"Уязвимость") and "Уязвимость" not in field.skill_icons(target))
		fx.advance(fx.active[0].wait)
		check(fx.active[0].age==0 and fx.pending_mark(target))
		fx.advance(.2)
		# Эмблема летит в своё место на плашке и следует за бойцом.
		var goal=fx.endpoint(fx.active[0])
		check(goal==field.mark_point(target) and field.badge_rect(target,target.pos,3).has_point(goal))
		target.pos+=Vector2(65,0)
		check(fx.endpoint(fx.active[0]).is_equal_approx(goal+Vector2(65,0)))
		fx.advance(.36)
		check("Уязвимость" in field.skill_icons(target))
		Fixture.board(field)
		check(fx.active.is_empty())
	if !failed: print("PASS skill_flights")
	quit(int(failed))
