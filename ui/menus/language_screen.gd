extends "res://ui/menus/menu_controls.gd"

# Выбор языка при первом запуске. Такие же плитки стоят в настройках.
signal chosen(code)

const TILE=Vector2(270,236)
const GAP=28
const FLAG=Vector2(210,140)

func _ready():
	mouse_filter=MOUSE_FILTER_STOP

func resize(bounds):
	position=bounds.position
	size=bounds.size
	clear_children(self)
	panel(self,Rect2(Vector2.ZERO,size),INK,INK,0)
	fade(self,Rect2(Vector2.ZERO,size),[Color("1c3044"),INK],[0,1])
	var middle=size*.5
	picture(self,Rect2(middle.x-38,middle.y-272,76,76),preload("res://art/icon.png"))
	# Язык ещё неизвестен, поэтому заголовок сразу на обоих.
	label(self,Rect2(middle.x-400,middle.y-182,800,46),"Выберите язык",34,GOLD,true,HORIZONTAL_ALIGNMENT_CENTER)
	label(self,Rect2(middle.x-400,middle.y-138,800,36),"Choose your language",24,IVORY,true,HORIZONTAL_ALIGNMENT_CENTER)
	tiles(self,Vector2(middle.x-width()*.5,middle.y-70),chosen.emit)

static func width():
	return Lang.LANGUAGES.size()*(TILE.x+GAP)-GAP

static func tiles(parent,origin,callback,current=""):
	for code in Lang.LANGUAGES:
		var language=Lang.LANGUAGES[code]
		var tile=button(parent,Rect2(origin,TILE),"",callback.bind(code),code==current)
		tile.name="Language_"+code
		tile.accessibility_name=language.name
		var flag=Rect2(Vector2((TILE.x-FLAG.x)*.5,26),FLAG)
		picture(tile,flag,language.flag).texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var edge=panel(tile,flag,Color.TRANSPARENT,Color(GOLD,.75),0)
		edge.get_theme_stylebox("panel").draw_center=false
		label(tile,Rect2(0,178,TILE.x,44),language.name,24,GOLD if code==current else IVORY,true,HORIZONTAL_ALIGNMENT_CENTER)
		origin.x+=TILE.x+GAP
