extends Node2D

const Catalog = preload("res://cards/catalog.gd")
const GEMS = {"Обычная":Color("71d99e"),"Редкая":Color("42baff"),"Эпическая":Color("c07aff"),"Легендарная":Color("ffac37")}
const GOLD=Color("f4cc84")
const DARK=Color("101329")
const WHITE=Color("fff5dc")
const Skills=preload("res://ui/cards/skills.gd")
var skill_rect=Rect2()
var trigger_rect=Rect2()
var term_rects=[]
var name_bottom=0.0

func skill_tip(point):
	if skill_rect.has_point(point):
		var keys=data.keywords
		if keys.size()==1: return keys
		for i in mini(keys.size(),MAX_SKILLS):
			if skill_slot(i).has_point(point): return Skills.slot_keys(keys,MAX_SKILLS,i)
	for item in term_rects:
		if item.rect.has_point(point): return [item.key]
	return []

var card_id=-1
var data:Dictionary
var portrait:Texture2D
var full:Texture2D
const Fonts=preload("res://ui/fonts.gd")
var title=Fonts.display
var bold=Fonts.display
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
	skill_rect=Rect2()
	trigger_rect=Rect2()
	term_rects.clear()
	speed_rect=Rect2()
	if spell:
		var width=ceilf(bold.get_string_size(data.speed.to_upper(),HORIZONTAL_ALIGNMENT_LEFT,-1,17).x)+54
		speed_rect=Rect2(-width*.5,94,width,34)

func text(s,x,y,n,c=WHITE,font=null,width=300,outline=0):
	if !font: font=bold
	while n>11 and font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,n).x>width: n-=1
	var p=Vector2(x-width*.5,y)
	draw_string_outline(font,p+Vector2(0,1),s,HORIZONTAL_ALIGNMENT_CENTER,width,n,4,Color("a0000715"))
	if outline>0:
		draw_string_outline(font,p,s,HORIZONTAL_ALIGNMENT_CENTER,width,n,outline,Color.BLACK)
	draw_string(font,p,s,HORIZONTAL_ALIGNMENT_CENTER,width,n,c)

func metal(points,c,inner=.94):
	var p=PackedVector2Array(points)
	var min_y=p[0].y
	var max_y=p[0].y
	for a in p:
		min_y=minf(min_y,a.y)
		max_y=maxf(max_y,a.y)
	var thickness=(max_y-min_y)*(1-inner)*.5
	var inset=PackedVector2Array()
	for i in p.size():
		var previous=(p[i]-p[i-1]).normalized()
		var next=(p[(i+1)%p.size()]-p[i]).normalized()
		var n1=Vector2(-previous.y,previous.x)
		var n2=Vector2(-next.y,next.x)
		inset.append(p[i]+(n1+n2)*thickness/(1+n1.dot(n2)))
	draw_colored_polygon(p,DARK)
	for i in p.size():
		var a=p[i-1]
		var b=p[i]
		var light=Vector2((b-a).y,a.x-b.x).normalized().dot(Vector2(-.4,-.91))
		var tone=c.lightened(.5*light) if light>0 else c.darkened(-.65*light)
		draw_colored_polygon([a,b,inset[i],inset[(i-1+p.size())%p.size()]],tone)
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
func number(value,center,size_factor=1.0):
	var ts=TextServerManager.get_primary_interface()
	var rid=bold.get_rids()[0]
	var n=roundi((36 if value<10 else 30)*size_factor)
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
	var shade=Color("090f20e0")
	var top=clampf(name_bottom-98,-222,42)
	var mid=name_bottom-22
	var tint=Color("080f207c")
	draw_polygon([Vector2(-151,top),Vector2(151,top),Vector2(151,mid),Vector2(-151,mid)],[Color(DARK,0),Color(DARK,0),tint,tint])
	draw_polygon([Vector2(-151,mid),Vector2(151,mid),area.end,Vector2(-151,226)],[tint,tint,shade,shade])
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

const ICON=26
const GAP=8
const PAD=5
const MAX_SKILLS=6
const TEXT_BOTTOM=165
const BLOCK_GAP=5
const SKILL_HEIGHT=ICON+2*PAD

func skill_slot(i):
	var origin=skill_rect.position+Vector2(PAD+i*(ICON+GAP),PAD)
	var width=skill_rect.end.x-PAD-origin.x if i==MAX_SKILLS-1 else ICON
	return Rect2(origin,Vector2(width,ICON))

func draw_skills(keys,bottom):
	var count=Skills.visible_count(keys.size(),MAX_SKILLS)
	var caption=Skills.caption(keys,MAX_SKILLS)
	var n=17
	var label_width=ceilf(bold.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,n).x)
	var icons_width=count*ICON+(count-1)*GAP
	var width=icons_width+PAD*2
	if caption:
		label_width=minf(label_width,278-width-GAP)
		width+=label_width+GAP
	skill_rect=Rect2(-width*.5,bottom-SKILL_HEIGHT,width,SKILL_HEIGHT)
	plate(skill_rect.position.x,skill_rect.position.y,width,SKILL_HEIGHT,8,GOLD,.935)
	var center=skill_rect.get_center().y
	for i in count:
		Skills.draw_icon(self,keys[i],skill_slot(i))
	if caption:
		var x=skill_rect.end.x-PAD-label_width
		text(caption,x+label_width*.5,center+6,n,GOLD,bold,label_width)

func draw_copy(lines,line_height):
	term_rects.clear()
	var keys=data.get("keywords",[])
	var y=TEXT_BOTTOM
	if spell:
		text(data.name,0,speed_rect.position.y-BLOCK_GAP-title.get_descent(31),31,WHITE,title,278,3)
		speed_label()
		y=speed_rect.end.y+BLOCK_GAP
	else:
		# Выстраиваем блоки снизу вверх, оставляя свободную полосу над характеристиками.
		if lines:
			y-=line_height*lines.size()
			trigger_rect=Rect2(-142,y,284,line_height*lines.size())
		var bottom=y-(BLOCK_GAP if lines else 0)
		if keys:
			draw_skills(keys,bottom)
		text(data.name,0,name_bottom-title.get_descent(31),31,WHITE,title,278,3)
	for line in lines:
		draw_description_line(line,y)
		y+=line_height

# Измеряем отдельные слова в той же строке и тем же размером, что и описание.
static var glossary_pattern=make_glossary_pattern()

static func make_glossary_pattern():
	var pattern=RegEx.new()
	pattern.compile("(?i)(?<![\\p{L}])("+"|".join(Skills.TIPS.keys())+")(?![\\p{L}])")
	return pattern

func description_parts(line,y):
	var font=Fonts.body
	var n=19
	while n>11 and font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,n).x>283: n-=1
	var width=font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,n).x
	var parts=[]
	for found in glossary_pattern.search_all(line):
		var key=""
		for candidate in Skills.TIPS:
			if candidate.to_lower()==found.get_string().to_lower(): key=candidate
		var start=font.get_string_size(line.substr(0,found.get_start()),HORIZONTAL_ALIGNMENT_LEFT,-1,n).x
		var end=font.get_string_size(line.substr(0,found.get_end()),HORIZONTAL_ALIGNMENT_LEFT,-1,n).x
		parts.append({"key":key,"start":found.get_start(),"end":found.get_end(),"rect":Rect2(-width*.5+start,y,end-start,font.get_height(n))})
	return {"parts":parts,"size":n,"width":width}

func draw_description_line(line,y):
	var layout=description_parts(line,y)
	var font=Fonts.body
	var n=layout.size
	var baseline=y+font.get_ascent(n)
	# Основная строка сохраняет исходное центрирование и межбуквенный интервал.
	text(line,0,baseline,n,WHITE,font,283)
	for item in layout.parts:
		term_rects.append(item)
		var word=line.substr(item.start,item.end-item.start)
		var pos=Vector2(item.rect.position.x,baseline)
		draw_string_outline(font,pos+Vector2(0,1),word,HORIZONTAL_ALIGNMENT_LEFT,-1,n,4,Color("a0000715"))
		draw_string(font,pos,word,HORIZONTAL_ALIGNMENT_LEFT,-1,n,GOLD)

func _draw():
	var lines=data.get("description","").split("\n",false)
	var line_height=maxf(23,Fonts.body.get_height(19))
	name_bottom=TEXT_BOTTOM
	if lines: name_bottom-=line_height*lines.size()+BLOCK_GAP
	if data.get("keywords",[]): name_bottom-=SKILL_HEIGHT+BLOCK_GAP
	if spell: spell_frame()
	else: fighter_frame()

	number(data.energy,Vector2(-113,-184) if spell else Vector2(-139,-207),1.2)
	var count=data.factions.size()
	var anchor=badge_center(0)
	draw_texture_rect(SHIELDS[count-1],Rect2(anchor-Vector2(200,280),Vector2(400,560)),false)
	for i in count:
		var size=Vector2.ONE*BADGE_SIZE
		draw_texture_rect(Catalog.Factions.icon(data.factions[i]),Rect2(badge_center(i)-size*.5,size),false)
	draw_copy(lines,line_height)
	var gem=GEMS[data.rarity]
	diamond(Vector2(0,232),20,DARK)
	diamond(Vector2(0,232),16,gem)
	diamond(Vector2(0,231),8,gem.lightened(.27))
