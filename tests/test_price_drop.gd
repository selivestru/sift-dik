extends SceneTree

# Подешевевшая карта задерживается в центре, цифра меняется там, остальные полёты прежние.
const Fixture=preload("res://tests/fixture.gd")
const C=preload("res://cards/catalog.gd")
const Drop=preload("res://animations/price_drop.gd")
const SPEED=2.0
var failed=false
var table
var f
var g
var clicks=0

func check(ok):
	if !ok:
		failed=true
		push_error("Снижение стоимости ",get_stack())

func fresh(ids,deck):
	Fixture.board(f)
	g=f.game
	f.pointer=Vector2(-500,-500)
	g.units=[]
	while g.hand.size()>3: g.remove_card(0,0)
	for id in ids: g.spawn(0,id)
	g.decks[0]=deck+g.decks[0]
	for i in 30: await process_frame

# Следит за картой от вылета до руки. Возвращает кадры полёта и кадры в центре.
func watch(old,new,finished):
	var card=f.hand.back()
	var center=0
	var prices=[]
	var peak=0.0
	var frames=0
	clicks=0
	while !finished.call() and frames<700:
		await process_frame
		frames+=1
		if !card.visible or card.face_down: continue
		var still=card.position.distance_to(f.card_draw.CENTER)<.5
		if still: center+=1
		var shown=card.price_look.get("value",card.data.energy)
		if prices.is_empty() or prices.back()!=shown:
			# Цена меняется только в центре.
			check(prices.is_empty() or still)
			prices.append(shown)
		peak=maxf(peak,card.price_look.get("size",1.0))
	check(frames<700 and prices==([old] if old==new else [old,new]))
	check(card.price_look.is_empty() and !card.face_down and card.visible and f.prices.active.is_empty())
	check(peak==1.0 if old==new else peak>1.4)
	# Щелчок счётчика звучит один раз, только когда цена меняется.
	check(clicks==int(old!=new))
	return [frames,center]

func round_draw(ids,kind,old,new):
	await fresh(ids,[kind])
	f.pass_side(g.priority)
	f.pass_side(g.priority)
	check(f.intro!=null)
	return await watch(old,new,func(): return f.intro==null)

func run():
	Engine.time_scale=SPEED
	table=load("res://table.tscn").instantiate()
	table.menu.library.path="user://test_price_drop_%d.cfg" % OS.get_process_id()
	table.menu.audio_path=table.menu.library.path+".audio"
	root.add_child(table)
	Fixture.start(table)
	table.set_process_input(false)
	f=table.field
	f.sounds.played.connect(func(kind): clicks+=int(kind=="countdown"))
	# Добор раунда: пауза добавляет ровно HOLD, без скидки ничего не меняется.
	var usual=await round_draw([C.NICK],C.TRIAD,6,6)
	var cheap=await round_draw([C.RUSTY],C.TRIAD,6,5)
	check(absi(cheap[0]-usual[0]-roundi(Drop.HOLD*60/SPEED))<=2 and absi(cheap[1]-usual[1]-roundi(Drop.HOLD*60/SPEED))<=2)
	# Карта за 1 дешевеет до 0.
	var least=await round_draw([C.RUSTY],C.JAMIE,1,0)
	check(absi(least[0]-cheap[0])<=2)

	# Добор способностью: подешевевшая карта тоже проходит через центр.
	await fresh([C.RUSTY],[C.DEREK,C.MAYA])
	g.priority=0
	g.mana[0]=8
	g.draw_card(0,C.MAYA)
	check(f.deploy(f.hand.size()-1,null,0)!=false)
	check(f.flights.fetches.size()==1 and f.flights.fetches[0].cheaper)
	var fetched=await watch(3,2,func(): return f.flights.fetches.is_empty())
	check(fetched[1]>=roundi(Drop.HOLD*60/SPEED))

	# «Being A DIK» вытягивает две карты: вторая вылетает, когда первая уже в руке.
	await fresh([C.RUSTY],[C.TREMOLO,C.DEREK,C.BEING_A_DIK])
	g.priority=0
	g.mana[0]=10
	# Соперник не должен отвечать.
	g.enemy_hand.clear()
	g.draw_card(0,C.BEING_A_DIK)
	f.spells.select_card(f.hand.size()-1)
	f.confirm()
	var seen=0
	for i in 900:
		await process_frame
		var flying=f.flights.fetches.filter(func(x): return x.wait<=0)
		check(flying.size()<=1 and f.prices.active.filter(func(e): return e.time>=0).size()<=1)
		seen=maxi(seen,f.flights.fetches.size())
		if seen and f.flights.fetches.is_empty(): break
	for i in 300:
		if !f.busy: break
		await process_frame
	check(!f.busy)
	check(seen==2 and f.hand.slice(-2).all(func(c): return c.price_look.is_empty() and c.data.energy==maxi(0,C.lookup(c.card_id).energy-1)))

	# Очистка посреди паузы возвращает карте обычный вид.
	await fresh([C.RUSTY],[C.TRIAD])
	f.pass_side(g.priority)
	f.pass_side(g.priority)
	var card=f.hand.back()
	while f.prices.active[0].time<0: await process_frame
	check(card.price_look.value==6)
	f.surrender()
	check(card.price_look.is_empty() and f.prices.active.is_empty() and card.data.energy==5)
	table.queue_free()
	await process_frame
	if !failed: print("PASS price_drop")
	quit(int(failed))

func _initialize(): call_deferred("run")
