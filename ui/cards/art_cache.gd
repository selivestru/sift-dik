extends Node

# Пока игрок в меню, удерживаем текстуры в кэше ResourceLoader.
# Обычный load() получает тот же ресурс, в том числе при показе бойца на поле.
signal loaded

const Catalog=preload("res://cards/catalog.gd")
const MAX_ART=24
const PARALLEL=2
var shaders=[]
var paths=[]
var pending=[]
var textures=[]

func _ready():
	if DisplayServer.get_name()=="headless":
		set_process(false)
		return
	for file in ResourceLoader.list_directory("res://shaders/"):
		if file.ends_with(".gdshader"): shaders.append("res://shaders/"+file)
	var keys={}
	for id in Catalog.collection_ids():
		for related in Catalog.related_ids(id):
			var data=Catalog.lookup(related)
			if keys.size()<MAX_ART:
				keys[data.art]=true
	for suffix in ["_short","_sidebar",""]:
		for key in keys:
			var path="res://art/"+key+suffix+".webp"
			if ResourceLoader.exists(path): paths.append(path)

func _process(_delta):
	# Готовим по одному шейдеру за кадр до первого появления поля.
	if shaders: load(shaders.pop_back()).get_rid()
	for i in range(pending.size()-1,-1,-1):
		var path=pending[i]
		if ResourceLoader.load_threaded_get_status(path)==ResourceLoader.THREAD_LOAD_IN_PROGRESS: continue
		var texture=ResourceLoader.load_threaded_get(path)
		if texture: textures.append(texture)
		pending.remove_at(i)
	while paths and pending.size()<PARALLEL:
		var path=paths.pop_front()
		if ResourceLoader.load_threaded_request(path,"Texture2D")==OK: pending.append(path)
	if !paths and !pending and !shaders:
		set_process(false)
		loaded.emit()

func _exit_tree():
	for path in pending: ResourceLoader.load_threaded_get(path)
	pending.clear()
