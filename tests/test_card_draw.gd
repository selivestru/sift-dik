extends SceneTree

const Fixture=preload("res://tests/fixture.gd")

var failed=false
var f
var redraws=0

func check(ok):
	if !ok:
		failed=true
		push_error("card draw ",f.intro.elapsed if f.intro else -1," ",get_stack())

func _initialize(): call_deferred("run")

func until(time):
	while f.intro and f.intro.elapsed<time: await process_frame
	await process_frame

func run():
	var table=load("res://table.tscn").instantiate()
	root.add_child(table)
	Fixture.start(table)
	table.set_process_input(false)
	f=table.field
	f.auto_pass=false
	var fx=f.card_draw
	var Intro=f.RoundIntro
	await create_timer(.8).timeout
	# Новая инициатива меняет поле один раз. Пульсация дальше идёт отдельным слоем.
	f.draw.connect(func(): redraws+=1)
	f.active_side=-1
	await create_timer(.3).timeout
	check(redraws==1 and f.initiative_light.self_modulate.a>.7)
	await create_timer(.3).timeout
	check(redraws==1 and is_equal_approx(f.initiative_light.self_modulate.a,.28))
	var styles=f.styles.size()
	var own=f.hand.size()
	var foe=f.game.enemy_hand.size()
	# Два паса подряд начинают новый раунд.
	f.game.pass_turn(f.game.priority)
	f.pass_side(f.game.priority)
	check(f.intro!=null and f.hand.size()==own+1 and f.game.enemy_hand.size()==foe+1)
	var card=f.hand.back()
	check(!card.visible and !fx.foe.visible)
	# Соперник берёт первым: рубашка крупно в центре, своя карта ещё в колоде.
	await until(Intro.DRAW_START[1]+Intro.DRAW_TIME[1]*.55)
	check(fx.foe.visible and fx.foe.face_down and !card.visible)
	check(fx.foe.position.distance_to(fx.CENTER)<40 and fx.foe.scale.y>.5)
	# Своя карта раскрывается в центре лицом вверх.
	await until(Intro.DRAW_START[0]+Intro.DRAW_TIME[0]*.6)
	check(card.visible and !card.face_down and card.position.distance_to(fx.CENTER)<1)
	check(is_equal_approx(card.scale.x,fx.SHOW_ZOOM[0]) and card.z_index>fx.z_index)
	check(!fx.foe.visible)
	while f.intro: await process_frame
	await create_timer(.6).timeout
	check(card.visible and !card.face_down and card.skew==0 and card.position.y>600)
	check(card.z_index==f.hand_layer(f.hand.size()-1) and !fx.shadows and !fx.foe.visible)
	check(f.styles.size()<styles+10)
	# Сдача посреди добора убирает летящую карту соперника.
	f.start_intro(Intro.new(f.game))
	f.game.deal(1)
	await until(Intro.DRAW_START[1]+.3)
	check(fx.foe.visible)
	f.surrender()
	check(!fx.foe.visible and !fx.shadows)
	if !failed: print("PASS card_draw")
	quit(int(failed))
