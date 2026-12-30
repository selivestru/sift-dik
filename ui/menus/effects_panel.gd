extends Node2D

# Действующие эффекты бойца или карты из руки слева от увеличенной карты.
const Card=preload("res://ui/cards/card.gd")
const Rows=preload("res://ui/cards/effect_rows.gd")
const Skills=Card.Skills
const GOLD=Card.GOLD
const WIDTH=300.0
const PAD=16.0
const ICON=24.0
const HEADER=44.0
const SECTION=34.0
# Правый край панели не доходит до увеличенной карты.
const RIGHT=448.0
const CENTER_Y=365.0
const TITLE_SIZE=18
const TEXT_SIZE=16
const LINE=21.0
var rows=[]
var entries=[]
var height=0.0
var bounds=Rect2()

func _ready():
	hide()

func display(items,screen,bottom):
	if items.is_empty():
		clear()
		return
	var room=Rect2(screen.position.x+12,screen.position.y+12,0,screen.size.y-bottom-24)
	room.size.x=RIGHT-room.position.x
	if items!=rows or bounds!=room:
		rows=items.duplicate(true)
		bounds=room
		layout()
		queue_redraw()
	show()

func clear():
	rows=[]
	entries=[]
	hide()

# Слова переносим сами, чтобы названия навыков остались золотыми.
func wrap_words(row,width):
	var font=Card.Fonts.body
	var gold=" ".join(row.skills.map(func(key): return Card.Lang.t(key))).split(" ",false)
	var lines=[[]]
	var used=0.0
	for word in row.text.split(" "):
		var size=font.get_string_size(word+" ",HORIZONTAL_ALIGNMENT_LEFT,-1,TEXT_SIZE).x
		if used+size>width and !lines.back().is_empty():
			lines.append([])
			used=0.0
		lines.back().append({"word":word,"x":used,"gold":word in gold})
		used+=size
	return lines

func layout():
	entries.clear()
	height=HEADER
	if rows.any(func(r): return r.turns>0): height+=SECTION
	for row in rows:
		var lines=wrap_words(row,WIDTH-PAD*2-ICON-8)
		var size=28.0+LINE*lines.size()+10
		entries.append({"row":row,"lines":lines,"y":height,"height":size})
		height+=size
	height+=6
	# Длинный список уменьшается целиком, ни одна строка не пропадает.
	scale=Vector2.ONE*minf(1.0,minf(bounds.size.y/height,bounds.size.x/WIDTH))
	var extent=Vector2(WIDTH,height)*scale
	position=Vector2(RIGHT-extent.x,clampf(CENTER_Y-extent.y*.5,bounds.position.y,bounds.end.y-extent.y)).round()

func _draw():
	var w=WIDTH
	var h=height
	var path=PackedVector2Array([Vector2(12,0),Vector2(w-12,0),Vector2(w,12),Vector2(w,h-12),
		Vector2(w-12,h),Vector2(12,h),Vector2(0,h-12),Vector2(0,12)])
	draw_set_transform(Vector2(0,5))
	draw_colored_polygon(path,Color("02050ab0"))
	draw_set_transform(Vector2.ZERO)
	draw_colored_polygon(path,Color("0c1426fc"))
	path.append(path[0])
	draw_polyline(path,GOLD,2,true)
	var head=Card.Fonts.display
	var body=Card.Fonts.body
	draw_string(head,Vector2(0,29),Card.Lang.t("Действующие эффекты"),HORIZONTAL_ALIGNMENT_CENTER,WIDTH,20,GOLD)
	if !entries.is_empty() and entries[0].row.turns>0:
		draw_line(Vector2(PAD,HEADER),Vector2(WIDTH-PAD,HEADER),Color(GOLD,.4),1)
		Skills.draw_countdown(self,Vector2(PAD+ICON*.5,HEADER+17),10.0,null,false)
		draw_string(head,Vector2(PAD+ICON+8,HEADER+23),Card.Lang.t(Skills.COUNTDOWN),HORIZONTAL_ALIGNMENT_LEFT,-1,TITLE_SIZE,GOLD)
	for entry in entries:
		var row=entry.row
		var y=entry.y
		draw_line(Vector2(PAD,y),Vector2(WIDTH-PAD,y),Color(GOLD,.4),1)
		var icon=Vector2(PAD+ICON*.5,y+22)
		var key=""
		for skill in row.skills:
			if key=="" and Skills.ICONS.has(skill): key=skill
		if row.turns>0:
			Skills.draw_countdown(self,icon,ICON*.5,row.turns,row.turns<=1)
		elif key!="":
			draw_texture_rect(Skills.ICONS[key],Rect2(icon-Vector2.ONE*ICON*.5,Vector2.ONE*ICON),false)
		else:
			draw_colored_polygon([icon+Vector2.UP*6,icon+Vector2.RIGHT*6,icon+Vector2.DOWN*6,icon+Vector2.LEFT*6],GOLD)
		var left=PAD+ICON+8
		draw_string(head,Vector2(left,y+24),row.source,HORIZONTAL_ALIGNMENT_LEFT,WIDTH-left-PAD-34,TITLE_SIZE,Card.WHITE)
		if row.count>1: draw_string(head,Vector2(WIDTH-PAD-40,y+24),"x%d" % row.count,HORIZONTAL_ALIGNMENT_RIGHT,40,TITLE_SIZE,GOLD)
		for i in entry.lines.size():
			for item in entry.lines[i]:
				draw_string(body,Vector2(left+item.x,y+46+i*LINE),item.word,HORIZONTAL_ALIGNMENT_LEFT,-1,TEXT_SIZE,GOLD if item.gold else Color("c9d5e4"))
