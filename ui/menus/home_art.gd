extends "res://ui/menus/menu_controls.gd"

signal changed(id)

const PAUSE=7.0
const TRANSITION=1.2

var current_id=-1
var next_id=-1
var elapsed=0.0
var blend=-1.0
var loading_path=""
var failed=[]
var layers=[]
var caption: Label
var heading: Label
var stripe: Panel
var front=0

func _ready():
	mouse_filter=MOUSE_FILTER_IGNORE
	set_process(false)

# Вызывается после добавления компонента в дерево и установки его размера.
func start(id):
	var rect=Rect2(Vector2.ZERO,size)
	for i in 2:
		layers.append(picture(self,rect,null))
	layers[1].modulate.a=0
	fade(self,rect,[INK,Color("0b1321fa"),Color("0b132100")],[0,.19,.47],true)
	fade(self,rect,[Color("09102055"),Color("09102000"),Color("091020e8")],[0,.63,1])
	var x=size.x-464
	heading=label(self,Rect2(x,size.y-119,408,27),Lang.t("И Л Л Ю С Т Р А Ц И Я    К А Р Т Ы"),14,GOLD,true,HORIZONTAL_ALIGNMENT_RIGHT)
	caption=label(self,Rect2(x,size.y-103,408,54),"",35,IVORY,true,HORIZONTAL_ALIGNMENT_RIGHT)
	stripe=panel(self,Rect2(size.x-45,size.y-116,2,62),GOLD,GOLD,0)
	stripe.hide()
	var ids=C.collection_ids()
	if id not in ids: id=ids.pick_random() if ids else -1
	if id>=0:
		_request(id)
		if loading_path.is_empty(): _choose_next()
		set_process(true)

# Забираем результат даже при уходе со страницы до следующего кадра.
func _exit_tree():
	if loading_path:
		ResourceLoader.load_threaded_get(loading_path)
		loading_path=""

func _request(id):
	next_id=id
	loading_path="res://art/"+C.lookup(id).art+".webp"
	if ResourceLoader.load_threaded_request(loading_path,"Texture2D")!=OK:
		failed.append(id)
		loading_path=""
		next_id=-1

func _choose_next():
	var ids=C.collection_ids().filter(func(id): return id!=current_id and id not in failed)
	while ids and loading_path.is_empty():
		var id=ids.pick_random()
		ids.erase(id)
		_request(id)

func set_caption(text):
	caption.text=text
	stripe.show()

func advance():
	if current_id>=0 and blend<0: elapsed=PAUSE

func _process(delta):
	if !is_visible_in_tree(): return
	if loading_path:
		var status=ResourceLoader.load_threaded_get_status(loading_path)
		if status==ResourceLoader.THREAD_LOAD_LOADED:
			var texture=ResourceLoader.load_threaded_get(loading_path)
			loading_path=""
			var target=front if current_id<0 else 1-front
			layers[target].texture=texture
			if current_id<0:
				set_caption(C.title(C.lookup(next_id)))
				current_id=next_id
				next_id=-1
				_choose_next()
		elif status==ResourceLoader.THREAD_LOAD_FAILED or status==ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			failed.append(next_id)
			loading_path=""
			next_id=-1
			_choose_next()
	if current_id<0: return
	if blend>=0:
		var previous=blend
		blend=minf(blend+delta/TRANSITION,1.0)
		layers[1-front].modulate.a=smoothstep(0.0,1.0,blend)
		# Сменяем название в момент, когда оно полностью прозрачно.
		if previous<.5 and blend>=.5: set_caption(C.title(C.lookup(next_id)))
		caption.modulate.a=smoothstep(0.0,.35,absf(blend-.5))
		if blend>=1.0:
			layers[front].modulate.a=0
			front=1-front
			current_id=next_id
			next_id=-1
			blend=-1.0
			elapsed=0.0
			changed.emit(current_id)
			if !is_inside_tree(): return
			_choose_next()
	else:
		elapsed+=delta
		if elapsed>=PAUSE and next_id>=0 and loading_path.is_empty():
			move_child(layers[1-front],1)
			blend=0.0
