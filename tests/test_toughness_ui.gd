extends SceneTree

const Fixture=preload("res://tests/fixture.gd")

var failed=false
var heard=[]

func check(ok):
	if !ok:
		failed=true
		push_error("Стойкость ",get_stack())

func _initialize():
	call_deferred("run")

func run():
	var table=load("res://table.tscn").instantiate()
	root.add_child(table)
	Fixture.start(table)
	var field=table.field
	var parts=field.parts
	var game=field.game
	field.sounds.played.connect(func(kind):
		if kind.begins_with("toughness"): heard.append(kind))
	for side in 2:
		Fixture.board(field)
		heard.clear()
		var derek=game.group(side)[1]
		var tough=game.spawn(side,game.Catalog.CHICK)
		check(!parts.armored(derek) and !parts.armored(tough))
		check(parts.armor_progress(tough)==0 and parts.armor_effects.size()==1)
		var sim=game.forecast()
		check(parts.armored(sim.units.back()) and parts.armor_effects.size()==1)
		check(heard.is_empty())
		# Прогноз молчит. Половины сближаются беззвучно, запись начинается с их лязга.
		var plate=parts.plate
		parts._process(plate.APPROACH-.02)
		check(heard.is_empty() and plate.gains[0].sparks.is_empty())
		parts._process(.03)
		check(heard==["toughness_gain"] and !plate.gains[0].sparks.is_empty() and !parts.armored(tough))
		# Посадка приходится на второй удар записи.
		parts._process(plate.JOIN)
		check(parts.armored(tough) and !parts.armored(derek))
		var landed=plate.gains[0].sparks.size()
		parts._process(.12)
		check(plate.gains[0].sparks.size()>landed)
		check(heard==["toughness_gain"])
		# Герб сел в ячейку: искры летят от неё, карта прижата, блик на готовой пластине ещё не идёт.
		check(plate.shown().size()==1 and !plate.gains[0].sparks.is_empty() and plate.squash(tough)<1)
		check(plate.resting().is_empty())
		plate.refresh()
		check(plate.views[0].visible and plate.views[0].material.get_shader_parameter("shine")==0.0)
		parts._process(.6)
		check(parts.armor_effects.is_empty() and parts.armored(tough))
		check(plate.resting().size()==1 and is_same(plate.resting()[0],tough) and plate.shown().is_empty())
		# Блик не просвечивает через затемнение и через карту в руке игрока.
		field.drag=tough
		check(plate.resting().is_empty())
		field.drag=null
		plate.refresh()
		check(plate.views[0].material.get_shader_parameter("shine")==1.0)
		for wide in [0.0,.5,1.0]:
			tough.wide=wide
			var attack=field.unit_stat_cell(tough,0)
			var health=field.unit_stat_cell(tough,1)
			check(attack.position.y==health.position.y and attack.end.y==health.end.y)
			check(is_equal_approx(attack.end.x,health.position.x))
		var maya=game.spawn(side,game.Catalog.MAYA)
		maya.life=0
		game.Abilities.on_death(game,maya)
		check(parts.armor_progress(derek)<0 and derek.life==4)
		heard.clear()
		parts._process(.01)
		# Отложенный на полсекунды герб ещё не звучит.
		check(heard.is_empty())
		check(game.Abilities.damage(derek,1)==0)
		parts._process(.9)
		game.Abilities.grant_skill(game,derek,derek,"Стойкость")
		check(parts.armor_effects.size()==1 and parts.armor_progress(derek)>0)
		parts._process(.8)
		check(parts.armored(derek) and field.skill_icons(derek).count("Стойкость")==1)
		game.spawn(side,game.Catalog.CHICK)
		Fixture.board(field)
		check(!parts.armor_effects)
	var first=game.spawn(0,game.Catalog.CHICK)
	var second=game.spawn(1,game.Catalog.CHICK)
	first.power=1
	second.power=3
	parts._process(.01)
	heard.clear()
	check(game.Combat.impact(game,first,second,true)==[0,2])
	check(parts.blocks.size()==2 and first.life==2 and second.life==4)
	check(is_same(parts.blocks[0].unit,second) and is_same(parts.blocks[1].unit,first))
	check(parts.plate.shown().size()==2 and !parts.blocks[0].sparks.is_empty())
	# Два отклика одного обмена звучат один раз.
	parts._process(.01)
	# Толчок слабый, основные искры летят на разрыве металла.
	var pressed=parts.blocks[0].sparks.size()
	parts._process(.1)
	check(parts.blocks[0].sparks.size()==pressed and parts.blocks[0].chips.is_empty())
	parts._process(.08)
	check(parts.blocks[0].sparks.size()>pressed*3 and !parts.blocks[0].chips.is_empty())
	# Звон доигрывает, но следующее действие уже не держит.
	check(parts.plate.blocking())
	parts._process(.45)
	check(!parts.plate.blocking() and parts.blocks.size()==2)
	parts._process(.3)
	check(!parts.blocks and heard==["toughness_block"])
	heard.clear()
	second.barrier=true
	check(game.Combat.impact(game,first,second,false)==[0] and !parts.blocks)
	first.power=0
	check(game.Combat.impact(game,first,second,false)==[0] and !parts.blocks)
	first.power=2
	parts._process(.01)
	check(heard.is_empty())
	check(game.Combat.impact(game,first,second,false)==[1] and parts.blocks.size()==1)
	parts._process(.01)
	check(heard==["toughness_block"])
	# Отложенный урон в конце раунда: звук один и только когда удар виден.
	Fixture.board(field)
	var marked=game.spawn(0,game.Catalog.CHICK)
	parts._process(2.0)
	marked.delayed.append({"turns":1,"damage":2,"card":game.Catalog.LICE})
	heard.clear()
	field.set_process(false)
	parts.set_process(false)
	game.passed=true
	field.pass_side(game.priority)
	check(field.intro!=null and marked.life==3)
	parts._process(.01)
	check(heard.is_empty())
	while field.intro!=null and !field.intro.landed:
		field._process(1.0/60)
		parts._process(1.0/60)
	parts._process(1.0/60)
	check(heard==["toughness_block"])
	field.set_process(true)
	parts.set_process(true)
	Fixture.board(field)
	check(!parts.blocks)
	if !failed: print("PASS toughness_ui")
	quit(int(failed))
