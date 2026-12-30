extends SceneTree

# Измеряем время между кадрами с отрисовкой, включая работу, начатую действием.
const C=preload("res://cards/catalog.gd")
const BUDGET=1000.0/60
var table
var samples=[]
var last=0

func _initialize():
	call_deferred("run")

func begin():
	samples.clear()
	last=Time.get_ticks_usec()

func frame():
	await process_frame
	var now=Time.get_ticks_usec()
	samples.append((now-last)/1000.0)
	last=now

func report(label):
	if "--screens" in OS.get_cmdline_user_args() and label in ["editor","board","forecast"]:
		root.get_texture().get_image().save_png("res://.godot/"+label+".png")
	var total=0.0
	var slow=0
	for ms in samples:
		total+=ms
		if ms>BUDGET: slow+=1
	samples.sort()
	var n=samples.size()
	print("%s  %d frames  %.1f fps  p95 %.2f  p99 %.2f  max %.2f ms  >16.67 ms %d  draws %d" % [
		label,n,1000*n/total,samples[ceili(n*.95)-1],samples[ceili(n*.99)-1],samples.back(),slow,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])

func run():
	if DisplayServer.get_name()=="headless" or "--fixed-fps" in OS.get_cmdline_args():
		push_error("Нужен графический режим без --fixed-fps")
		quit(1)
		return
	root.size=Vector2i(1920,1080)
	await process_frame
	seed(1)
	table=load("res://table.tscn").instantiate()
	table.menu.library.path="user://benchmark_%d.cfg" % OS.get_process_id()
	table.menu.audio_path=table.menu.library.path+".audio"
	root.add_child(table)
	table.set_process_input(false)
	root.gui_disable_input=true
	print("GPU ",RenderingServer.get_video_adapter_name()," window ",root.size," vsync ",DisplayServer.window_get_vsync_mode())
	var menu=table.menu
	begin()
	var start=Time.get_ticks_msec()
	while Time.get_ticks_msec()-start<1500: await frame()
	report("home")
	print("buffer ",root.get_texture().get_image().get_size())
	begin()
	menu.go(menu.Page.CARDS)
	for i in 30: await frame()
	report("collection")
	begin()
	for i in 120:
		if i%10==0: menu.browser.toggle_cost(3)
		await frame()
	report("filters")
	begin()
	for id in [C.TOMMY,C.TREMOLO,C.DEREK]:
		table.open_viewer(id)
		for i in 10: await frame()
		table.close_viewer()
		await frame()
	report("viewer")
	begin()
	menu.go(menu.Page.CARDS)
	for i in 15: await frame()
	report("reopen")
	begin()
	menu.edit(0)
	for i in 30: await frame()
	report("editor")
	begin()
	for i in 10:
		menu.remove_card(C.LILY)
		await frame()
		menu.add_card(C.LILY)
		await frame()
	report("edit cards")
	begin()
	menu.go(menu.Page.PLAY)
	for i in 30: await frame()
	report("play")
	begin()
	table.start_match(null,false)
	var field=table.field
	while field.mulligan.stage!=field.mulligan.Stage.CHOOSE: await frame()
	report("mulligan")
	if "--short" in OS.get_cmdline_user_args():
		await cleanup()
		return
	field.clear_board()
	var game=field.game
	game.clear_match(0)
	game.mana=[10,10]
	game.reserve=[3,3]
	begin()
	for side in 2:
		for id in [C.LILY,C.CHICK,C.DEREK,C.MAYA,C.DIK,C.NICK]:
			game.spawn(side,id)
			await frame()
		for id in [C.SNOW,C.WALK,C.TRIAD,C.JOSY,C.LICE,C.LOW_BLOW,C.TOMMY,C.ARIET,C.TOGETHER,C.SECRETS]:
			game.draw_card(side,id)
			await frame()
	report("populate")
	for i in 120: await process_frame
	begin()
	for i in 180: await frame()
	report("board")
	begin()
	for i in 180:
		var event=InputEventMouseMotion.new()
		event.position=field.to_global(Vector2(640+sin(i*.05)*340,field.area.end.y-20))
		field.handle(event)
		await frame()
	report("hover")
	field.pointer=Vector2(-500,-500)
	for unit in game.group(0): game.enter_combat(unit)
	field.tab_held=true
	begin()
	for i in 120: await frame()
	report("forecast")
	field.tab_held=false
	begin()
	field.confirm()
	while field.busy or game.phase==game.Phase.RESPONSE:
		if !field.busy: field.confirm()
		await frame()
	report("combat")
	# Кристаллы Эзотерики у обеих сторон сразу.
	field.clear_board()
	game.clear_match(0)
	begin()
	for side in 2:
		for i in 2: game.spawn(side,C.JOSY)
	while field.flights.active: await frame()
	report("attune")
	# Ярость у обеих сторон сразу.
	field.clear_board()
	game.clear_match(0)
	for side in 2: game.spawn(side,C.SAGE)
	await create_timer(.8).timeout
	begin()
	for unit in game.units: game.Abilities.enrage(game,unit)
	while field.fury.active: await frame()
	report("fury")
	# Трещины Тарана подряд через полное поле, соседние накладываются.
	field.clear_board()
	game.clear_match(0)
	for side in 2:
		for i in 6: game.spawn(side,C.CALEB if side==0 else C.STANLEY)
	for unit in game.group(0): game.enter_combat(unit)
	await create_timer(.8).timeout
	begin()
	field.strike_direction=Vector2.UP
	for i in 3:
		field.ram.start(game.group(0,true)[i*2],1)
		game.damage_reputation(1,1)
		var began=Time.get_ticks_msec()
		while Time.get_ticks_msec()-began<900: await frame()
	while field.ram.active: await frame()
	report("ram")
	# Жетоны Репутации у обеих сторон, по два подряд.
	field.clear_board()
	game.clear_match(0)
	game.hp=[10,10]
	for side in 2:
		for i in 2: game.spawn(side,C.JAMIE)
	begin()
	for unit in game.units: game.heal_reputation(unit.side,1,unit)
	field.flights.begin_round()
	while field.flights.active: await frame()
	report("reputation")
	# Скобы Щита на всех бойцах: посадка, разрушение половины и снятие остальных.
	field.clear_board()
	game.clear_match(0)
	for side in 2:
		for id in [C.LILY,C.CHICK,C.DEREK,C.MAYA,C.DIK,C.NICK]: game.spawn(side,id)
	await create_timer(.8).timeout
	begin()
	for unit in game.units: game.Abilities.boost(game,unit,unit,0,0,false,true)
	for i in 90: await frame()
	for unit in game.group(0): game.Abilities.damage(unit,1,game)
	for unit in game.group(1): unit.barrier=false
	while field.shield.effects: await frame()
	report("shield")
	# Массовый урон по заполненному полю, гибель эфемерных и добор.
	field.clear_board()
	game.clear_match(0)
	game.turn=10
	game.mana=[10,10]
	game.draw_card(0,C.SECRETS)
	for side in 2:
		for id in [C.LILY,C.CHICK,C.DEREK,C.MAYA,C.GUESTS,C.NICK]:
			game.spawn(side,id)
	await create_timer(.8).timeout
	begin()
	field.spells.select_card(0)
	field.confirm()
	while field.busy: await frame()
	report("wave")
	if !game.passed or game.priority!=0:
		push_error("Бот не передал инициативу после волны")
		quit(1)
		return
	begin()
	field.pass_side(0)
	while field.intro: await frame()
	report("round")
	print("VRAM MiB ",Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)/1048576.0)
	await cleanup()

func cleanup():
	table.return_home()
	await create_timer(1.1).timeout
	table.menu.music.stop()
	table.queue_free()
	await create_timer(.25).timeout
	quit()
