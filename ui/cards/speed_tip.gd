extends Node2D

const Card=preload("res://ui/cards/card.gd")
const DESCRIPTIONS={
	"Взрывное":"Можно разыграть в любой момент своего хода. Срабатывает мгновенно; потом можно продолжать разыгрывать карты.",
	"Быстрое":"Можно разыграть в любой момент своего хода. Срабатывает после того, как вашему противнику дается возможность отреагировать.",
	"Медленное":"Можно разыграть, пока не начался бой и на поле боя не выложены другие заклинания или способности. Срабатывает после того, как вашему противнику дается возможность отреагировать."
}
const WIDTH=356
const BODY_SIZE=19
const TEXT_WIDTH=WIDTH-36
const GOLD=Card.GOLD
var speed=""
var heading:Font
var height=0.0
var arrow_x=0.0

func display(card,anchor,bounds):
	var changed=speed!=card.data.speed
	if changed:
		speed=card.data.speed
		heading=card.title
		var font=ThemeDB.fallback_font
		height=ceilf(font.get_multiline_string_size(DESCRIPTIONS[speed],HORIZONTAL_ALIGNMENT_CENTER,TEXT_WIDTH,BODY_SIZE).y)+72
	var x=clampf(anchor.x,bounds.position.x+WIDTH*.5+8,bounds.end.x-WIDTH*.5-8)
	position=Vector2(x,anchor.y-16).round()
	var tip=roundf(anchor.x-position.x)
	if changed or arrow_x!=tip:
		arrow_x=tip
		queue_redraw()
	show()

func _draw():
	if speed=="": return
	var w=WIDTH*.5
	var y=-height
	var path=PackedVector2Array([
		Vector2(-w+12,y),Vector2(w-12,y),Vector2(w,y+12),Vector2(w,-12),
		Vector2(w-12,0),Vector2(arrow_x+11,0),Vector2(arrow_x,10),Vector2(arrow_x-11,0),
		Vector2(-w+12,0),Vector2(-w,-12),Vector2(-w,y+12)])
	draw_set_transform(Vector2(0,5))
	draw_colored_polygon(path,Color("02050ab0"))
	draw_set_transform(Vector2.ZERO)
	draw_colored_polygon(path,Color("0c1426fc"))
	path.append(path[0])
	draw_polyline(path,GOLD,2,true)
	var width=heading.get_string_size(speed,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x
	Card.speed_icon(self,Vector2(-width*.5-16,y+27),speed)
	draw_string(heading,Vector2(12-w,y+35),speed,HORIZONTAL_ALIGNMENT_CENTER,WIDTH,24,GOLD)
	for side in [-1,1]:
		draw_line(Vector2(9*side,y+51),Vector2((w-20)*side,y+51),Color(GOLD,.47),1,true)
	var mid=Vector2(0,y+51)
	draw_colored_polygon([mid+Vector2.UP*4,mid+Vector2.RIGHT*4,mid+Vector2.DOWN*4,mid+Vector2.LEFT*4],GOLD)
	var font=ThemeDB.fallback_font
	draw_multiline_string(font,Vector2(-TEXT_WIDTH*.5,y+61+font.get_ascent(BODY_SIZE)),DESCRIPTIONS[speed],HORIZONTAL_ALIGNMENT_CENTER,TEXT_WIDTH,BODY_SIZE,-1,Card.WHITE)
