extends Node2D

const Catalog = preload("res://cards/catalog.gd")
const GEMS = {"Обычная":Color("71d99e"),"Редкая":Color("42baff"),"Эпическая":Color("c07aff"),"Легендарная":Color("ffac37")}
const GOLD=Color("f4cc84")
const DARK=Color("101329")
const WHITE=Color("fff5dc")
var card_id=-1
var data:Dictionary
var portrait:Texture2D
var full:Texture2D
var bold=FontVariation.new()
var title=SystemFont.new()
var buff=0
var playable=false
var aura=0.0

static func fade_aura(level,enabled,delta):
	return move_toward(level,1.0 if enabled else 0.0,delta/.32)

var spell:bool
var speed_rect=Rect2()
var frame:Texture2D
const SHIELDS = [preload("res://art/frames/shield.png"), preload("res://art/frames/shield_double.png")]
func setup(index):
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	card_id=index
	data=Catalog.lookup(index)
	spell=data.has("speed")
	frame=load("res://art/frames/spell.png" if spell else "res://art/frames/fighter.png")
	assert(!data.name.is_empty() and Catalog.valid_factions(data) and GEMS.has(data.rarity))
	assert(!spell or (data.speed in ["Взрывное","Быстрое","Медленное"] and !data.description.is_empty()))
	portrait=load("res://art/"+data.art+"_short.webp")
	full=load("res://art/"+data.art+".webp")
	title.font_names=PackedStringArray(["Georgia","Times New Roman"])
	title.font_weight=700
	bold.base_font=ThemeDB.fallback_font
	bold.variation_embolden=0.65
	speed_rect=Rect2()
	if spell:
		var width=ceilf(bold.get_string_size(data.speed.to_upper(),HORIZONTAL_ALIGNMENT_LEFT,-1,17).x)+54
		speed_rect=Rect2(-width*.5,99,width,34)

func text(s,x,y,n,c=WHITE,font=null,width=300):
	if !font: font=bold
	while n>11 and font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,n).x>width: n-=1
	var p=Vector2(x-width*.5,y)
	draw_string_outline(font,p+Vector2(0,1),s,HORIZONTAL_ALIGNMENT_CENTER,width,n,4,Color("a0000715"))
	draw_string(font,p,s,HORIZONTAL_ALIGNMENT_CENTER,width,n,c)

func metal(points,c,inner=.94):
	var p=PackedVector2Array(points)
	var center=Vector2.ZERO
	for a in p: center+=a/p.size()
	draw_colored_polygon(p,DARK)
	for i in p.size():
		var a=p[i-1]
		var b=p[i]
		var light=Vector2((b-a).y,a.x-b.x).normalized().dot(Vector2(-.4,-.91))
		var tone=c.lightened(.5*light) if light>0 else c.darkened(-.65*light)
		draw_colored_polygon([a,b,b.lerp(center,1-inner),a.lerp(center,1-inner)],tone)
	p.append(p[0])
	draw_polyline(p,c,1.6,true)

func plate(x,y,w,h,k,c,inner=.94):
	metal([Vector2(x+k,y),Vector2(x+w-k,y),Vector2(x+w,y+k),Vector2(x+w,y+h-k),Vector2(x+w-k,y+h),Vector2(x+k,y+h),Vector2(x,y+h-k),Vector2(x,y+k)],c,inner)

func diamond(p,r,c):
	var pts=[p+Vector2.UP*r,p+Vector2.RIGHT*r,p+Vector2.DOWN*r,p+Vector2.LEFT*r]
	for i in 4:
		draw_colored_polygon([pts[i-1],pts[i],p],[c.lightened(.58),c,c.darkened(.6),c.darkened(.2)][i])
	draw_polyline(pts+[pts[0]],c.lightened(.36),1.1,true)

# Position the visible digit bounds, independent of the font baseline.
func number(value,center):
	var ts=TextServerManager.get_primary_interface()
	var rid=bold.get_rids()[0]
	var n=36 if value<10 else 30
	var digits=str(value)
	var bounds=Rect2()
	var pen=Vector2.ZERO
	for i in digits.length():
		var glyph=ts.font_get_glyph_index(rid,n,digits.unicode_at(i),0)
		var rect=Rect2(pen+ts.font_get_glyph_offset(rid,Vector2i(n,0),glyph),ts.font_get_glyph_size(rid,Vector2i(n,0),glyph))
		bounds=rect if i==0 else bounds.merge(rect)
		pen+=ts.font_get_glyph_advance(rid,n,glyph)
	var origin=center-bounds.get_center()
	draw_string_outline(bold,origin,digits,HORIZONTAL_ALIGNMENT_LEFT,-1,n,3,Color("a0060818"))
	draw_string(bold,origin,digits,HORIZONTAL_ALIGNMENT_LEFT,-1,n,WHITE)

func fighter_frame():
	# Cover the opening with a small bleed behind the gold rim.
	var area=Rect2(-151,-223,302,449)
	var size=portrait.get_size()
	var crop=area.size*minf(size.x/area.size.x,size.y/area.size.y)
	draw_texture_rect_region(portrait,area,Rect2((size-crop)*.5,crop))
	var shade=Color("111728ce")
	draw_polygon([Vector2(-151,42),Vector2(151,42),area.end,Vector2(-151,226)],[Color(DARK,0),Color(DARK,0),shade,shade])
	draw_texture_rect(frame,Rect2(-200,-280,400,560),false)
	number(data.attack+buff,Vector2(-123,211))
	number(data.health,Vector2(123,211))

func spell_frame():
	var p=Vector2(0,-99)
	var pts=PackedVector2Array()
	var uv=PackedVector2Array()
	for i in 128:
		var v=Vector2.from_angle(i*TAU/128)
		pts.append(p+v*151*.8)
		uv.append((v+Vector2.ONE)*.5)
	draw_polygon(pts,[Color.WHITE],uv,portrait)
	draw_texture_rect(frame,Rect2(-200,-280,400,560),false)

static func speed_icon(canvas,center,speed):
	canvas.draw_set_transform(center)
	match speed:
		"Взрывное":
			var rays=PackedVector2Array()
			for i in 16:
				var radius=4.0 if i%2 else (11.0 if i%4==0 else 8.0)
				rays.append(Vector2.from_angle(i*PI/8)*radius)
			canvas.draw_colored_polygon(rays,GOLD)
			canvas.draw_circle(Vector2.ZERO,2.5,WHITE)
		"Быстрое":
			for x in [-9,0]:
				canvas.draw_polyline([Vector2(x,-7),Vector2(x+7,0),Vector2(x,7)],GOLD,3.5,true)
		"Медленное":
			for side in [-1,1]:
				canvas.draw_line(Vector2(-8,side*9),Vector2(8,side*9),GOLD,2,true)
				canvas.draw_polyline([Vector2(-6,side*8),Vector2(-5,side*5),Vector2(0,0),Vector2(5,side*5),Vector2(6,side*8)],GOLD,2,true)
			canvas.draw_colored_polygon([Vector2(-4,7),Vector2(0,3),Vector2(4,7)],GOLD)
	canvas.draw_set_transform(Vector2.ZERO)

func speed_label():
	var p=speed_rect.position
	plate(p.x,p.y,speed_rect.size.x,speed_rect.size.y,10,GOLD,.94)
	speed_icon(self,p+Vector2(24,17),data.speed)
	text(data.speed.to_upper(),14,p.y+24,17,GOLD,bold,speed_rect.size.x-53)

const BADGE_SIZE=44

func badge_center(index):
	return (Vector2(113,-184) if spell else Vector2(141,-209))+Vector2(0,index*48)

func faction_at(local_point):
	for i in data.factions.size():
		if local_point.distance_to(badge_center(i))<=BADGE_SIZE*.5:
			return data.factions[i]
	return ""

func _draw():
	if spell: spell_frame()
	else: fighter_frame()

	number(data.energy,Vector2(-113,-184) if spell else Vector2(-139,-207))
	var count=data.factions.size()
	var anchor=badge_center(0)
	draw_texture_rect(SHIELDS[count-1],Rect2(anchor-Vector2(200,280),Vector2(400,560)),false)
	for i in count:
		var size=Vector2.ONE*BADGE_SIZE
		draw_texture_rect(Catalog.Factions.icon(data.factions[i]),Rect2(badge_center(i)-size*.5,size),false)
	var skills=data.get("keywords",[])
	var tag="  •  ".join(skills)
	var lines=data.get("description","").split("\n",false)
	var y=82 if spell else 176-lines.size()*22-(37 if tag else 0)
	text(data.name,0,y,31,WHITE,title,278)
	if spell:
		speed_label()
		y=speed_rect.end.y-2
	elif tag:
		y+=34
		plate(-115,y-24,230,32,12,GOLD,.935)
		for side in [-1,1]:
			diamond(Vector2(side*94,y-8),5,GOLD)
		text(tag.to_upper(),0,y,17,GOLD,bold,174)
	for line in lines:
		y+=30 if line==lines[0] else 22
		text(line,0,y,19,WHITE,ThemeDB.fallback_font,283)
	var gem=GEMS[data.rarity]
	diamond(Vector2(0,232),20,DARK)
	diamond(Vector2(0,232),16,gem)
	diamond(Vector2(0,231),8,gem.lightened(.27))
