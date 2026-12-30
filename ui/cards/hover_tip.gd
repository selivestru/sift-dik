extends Node2D

const Card=preload("res://ui/cards/card.gd")
const DESCRIPTIONS={
	"Взрывное":"Можно разыграть в любой момент своего хода. Срабатывает мгновенно; потом можно продолжать разыгрывать карты.",
	"Быстрое":"Можно разыграть в любой момент своего хода. Срабатывает после того, как вашему противнику дается возможность отреагировать.",
	"Медленное":"Можно разыграть, пока не начался бой и на поле боя не выложены другие заклинания или способности. Срабатывает после того, как вашему противнику дается возможность отреагировать."
}
const Lang=Card.Lang
const Factions=Card.Catalog.Factions
const GOLD=Card.GOLD
const WIDTH=356
const MARGIN=8
const OFFSET=21
var keys=[]
var code=""
var extent=Vector2.ZERO
var available=Vector2.ZERO
var entries=[]
var arrow_x=0.0
var below=false
var columns=1
var natural_size=Vector2.ZERO

func _ready():
	z_index=250
	hide()

func display(items,point,screen):
	var changed=keys!=items or available!=screen.size or code!=Lang.code
	if changed:
		keys=items.duplicate()
		code=Lang.code
		available=screen.size
		layout()
	var bounds=screen.grow(-MARGIN)
	var above=point.y-bounds.position.y-OFFSET
	var under=bounds.end.y-point.y-OFFSET
	var flip=above<extent.y and under>above
	var pos=Vector2(point.x-extent.x*.5,point.y+OFFSET if flip else point.y-OFFSET-extent.y)
	position=pos.clamp(bounds.position,bounds.end-extent).round()
	var arrow=clampf((point.x-position.x)/scale.x,24,natural_size.x-24)
	if changed or below!=flip or arrow!=arrow_x:
		below=flip
		arrow_x=arrow
		queue_redraw()
	show()

func layout():
	entries.clear()
	var body=Card.Fonts.body
	var multi=keys.size()>1
	var n=17 if multi else 19
	var total=0.0
	for key in keys:
		var title=Lang.t(Factions.NAMES.get(key,key))
		var info=Lang.t(Factions.STYLES.get(key,DESCRIPTIONS.get(key,Card.Skills.TIPS.get(key,""))))
		var height=ceilf(body.get_multiline_string_size(info,HORIZONTAL_ALIGNMENT_CENTER,WIDTH-36,n).y)
		entries.append({"key":key,"title":title,"info":info,"pos":Vector2.ZERO,"size":n,"height":height+(62 if multi else 74)})
		total+=entries.back().height
	# Для длинных списков сохраняем объяснения и читаем сверху вниз по колонкам.
	var max_columns=maxi(1,floori((available.x-2*MARGIN)/WIDTH))
	var budget=(available.y-2*MARGIN)*.5-OFFSET
	columns=clampi(ceili(total/budget),1,mini(max_columns,entries.size()))
	var tallest=0.0
	var column=0
	var y=0.0
	for i in entries.size():
		var entry=entries[i]
		var target=total/(columns-column)
		if y>0 and column+1<columns and (y+entry.height*.5>target or entries.size()-i<columns-column):
			total-=y
			column+=1
			y=0.0
		entry.pos=Vector2(column*WIDTH,y)
		y+=entry.height
		tallest=maxf(tallest,y)
	natural_size=Vector2(columns*WIDTH,tallest)
	scale=Vector2.ONE*minf(1.0,minf((available.x-2*MARGIN)/natural_size.x,budget/tallest))
	extent=natural_size*scale

func frame():
	var w=natural_size.x
	var h=natural_size.y
	var path=PackedVector2Array([Vector2(12,0),Vector2(w-12,0),Vector2(w,12),Vector2(w,h-12),
		Vector2(w-12,h),Vector2(arrow_x+11,h),Vector2(arrow_x,h+10),Vector2(arrow_x-11,h),
		Vector2(12,h),Vector2(0,h-12),Vector2(0,12)])
	if below:
		for i in path.size(): path[i].y=h-path[i].y
	draw_set_transform(Vector2(0,5))
	draw_colored_polygon(path,Color("02050ab0"))
	draw_set_transform(Vector2.ZERO)
	draw_colored_polygon(path,Color("0c1426fc"))
	path.append(path[0])
	draw_polyline(path,GOLD,2,true)

func _draw():
	frame()
	for i in range(1,columns):
		draw_line(Vector2(i*WIDTH,14),Vector2(i*WIDTH,natural_size.y-14),Color(GOLD,.4),1)
	for entry in entries:
		var key=entry.key
		var p=entry.pos
		var icon=Factions.icon(key) if Factions.NAMES.has(key) else Card.Skills.ICONS.get(key)
		var speed=DESCRIPTIONS.has(key)
		var head=Card.Fonts.display
		var size=21 if keys.size()>1 else 24
		var width=head.get_string_size(entry.title,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
		var center=p+Vector2(WIDTH*.5,22 if keys.size()>1 else 27)
		if icon or speed:
			var at=center-Vector2(width*.5+6,0)
			if speed: Card.speed_icon(self,at,key)
			else: draw_texture_rect(icon,Rect2(at-Vector2(14,14),Vector2(28,28)),false)
			center.x+=18
		draw_string(head,center+Vector2(-width*.5,size*.33),entry.title,HORIZONTAL_ALIGNMENT_LEFT,-1,size,GOLD)
		var mid=p+Vector2(WIDTH*.5,42 if keys.size()>1 else 51)
		for side in [-1,1]:
			draw_line(mid+Vector2(9*side,0),mid+Vector2((WIDTH*.5-20)*side,0),Color(GOLD,.55),1,true)
		draw_colored_polygon([mid+Vector2.UP*4,mid+Vector2.RIGHT*4,mid+Vector2.DOWN*4,mid+Vector2.LEFT*4],GOLD)
		var body=Card.Fonts.body
		var origin=Vector2(p.x+18,mid.y+8+body.get_ascent(entry.size))
		draw_multiline_string(body,origin,entry.info,HORIZONTAL_ALIGNMENT_CENTER,WIDTH-36,entry.size,-1,Card.WHITE)
