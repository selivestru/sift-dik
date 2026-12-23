extends SceneTree

const HomeArt=preload("res://ui/menus/home_art.gd")
var changes=[]

func _initialize():
	call_deferred("run")

# При --fixed-fps сотни кадров могут пройти до конца фоновой загрузки.
func wait_for_art(art):
	for i in 500:
		art._process(0.0)
		if art.current_id>=0 and art.next_id>=0 and art.loading_path.is_empty(): return true
		OS.delay_msec(2)
		await process_frame
	return false

func run():
	var art=HomeArt.new()
	root.add_child(art)
	art.size=Vector2(1920,1080)
	art.changed.connect(func(id): changes.append(id))
	art.start(0)
	art.set_process(false)
	var stripe_rect=art.stripe.get_rect()
	for i in 2:
		if !await wait_for_art(art): return fail("Не загрузились изображения")
		var first=art.current_id
		if i==0 and first!=0: return fail("Неверная стартовая иллюстрация")
		art.hide()
		art._process(30.0)
		if art.elapsed!=0 or art.blend>=0: return fail("Смена скрытой страницы")
		art.show()
		if i==1: art.advance()
		art._process(0.0 if i==1 else HomeArt.PAUSE)
		art._process(HomeArt.TRANSITION*.5)
		if art.caption.modulate.a!=0: return fail("Подпись должна исчезнуть перед заменой")
		if !is_equal_approx(art.layers[1-art.front].modulate.a,.5): return fail("Нет плавного перехода")
		art._process(HomeArt.TRANSITION*.5)
		if art.stripe.get_rect()!=stripe_rect: return fail("Изменился размер или положение полосы")
		if art.caption.text!=art.C.lookup(art.current_id).name or art.caption.modulate.a!=1: return fail("Подпись новой карты")
		if art.current_id==first or changes.size()!=i+1 or changes.back()!=art.current_id: return fail("Повтор или пропущенный сигнал")
	art.queue_free()
	await process_frame
	print("PASS home_art")
	quit()

func fail(message):
	push_error(message)
	quit(1)
