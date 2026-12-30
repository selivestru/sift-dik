extends Node2D

const Catalog = preload("res://cards/catalog.gd")
const Lang=Catalog.Lang
const GEMS = {"Обычная":Color("71d99e"),"Редкая":Color("42baff"),"Эпическая":Color("c07aff"),"Легендарная":Color("ffac37")}
const GOLD=Color("f4cc84")
const DARK=Color("101329")
const WHITE=Color("fff5dc")
const Skills=preload("res://ui/cards/skills.gd")
const SILENCE_CROSS=preload("res://art/silence_cross.webp")
const SPEED_ICONS={
	"Взрывное":preload("res://art/skills/burst.webp"),
	"Быстрое":preload("res://art/skills/fast.webp"),
	"Медленное":preload("res://art/skills/slow.webp"),
}

var skill_rect=Rect2()
# Остаток Отсчёта бойца с поля. Без него видно число каталога.
var countdown=null:
	set(value):
		if countdown==value: return
		countdown=value
		queue_redraw()
# Текст бойца под Безмолвием перечёркнут.
var silenced=false:
	set(value):
		if silenced==value: return
		silenced=value
		queue_redraw()
var trigger_rect=Rect2()
var term_rects=[]
var name_bottom=0.0

# Действующие навыки бойца вместо навыков каталога. null — как на самой карте.
var skills=null:
	set(value):
		if skills==value: return
		skills=value
		queue_redraw()

# Навыки на лицевой стороне: Отсчёт стоит первым, Мимолётность карты из руки — последней.
func skill_keys():
	if skills!=null: return skills
	return printed_keys()+(["Мимолётность"] if fleeting() else [])

func printed_keys():
	var keys=data.get("keywords",[])
	return [Skills.COUNTDOWN]+keys if data.has("countdown") else keys

func skill_tip(point):
	if spell and fleeting() and fleeting_rect().has_point(point): return ["Мимолётность"]
	if skill_rect.has_point(point):
		var keys=skill_keys()
		if keys.size()==1: return keys
		for i in mini(keys.size(),MAX_SKILLS):
			if skill_slot(i).has_point(point): return Skills.slot_keys(keys,MAX_SKILLS,i)
	for item in term_rects:
		if item.rect.has_point(point): return [item.key]
	return []

var card_id=-1
var data:Dictionary
var base_energy=0
var portrait:Texture2D
var full:Texture2D:
	get:
		if !full: full=load("res://art/"+data.art+".webp")
		return full
const Fonts=preload("res://ui/fonts.gd")
var title=Fonts.display
var bold=Fonts.display
var buff=0
# Текущие атака и здоровье бойца с поля. Без них видны числа каталога.
var current=null:
	set(value):
		if current==value: return
		current=value
		queue_redraw()
# Прибавки, новая стоимость и мимолётность карты в руке: их показывает панель эффектов при просмотре.
var grants=[]:
	set(value):
		if grants==value: return
		grants=value
		data=Catalog.priced(Catalog.lookup(card_id),grants)
		place_speed()
		haunt()
		queue_redraw()

func show_grants(game,slot,side=0):
	current=game.hand_stats(slot,side,card_id)
	grants=game.shown_grants(slot,side)

# Зелёная цена ниже обычной, красная выше.
func price_tint():
	return stat_color(-data.energy,-base_energy)

func fleeting():
	return grants.any(func(grant): return grant.get("fleeting",false))

# У мимолётного заклинания в ряду два знака без подписей: скорость и Мимолётность.
func place_speed():
	if !spell: return
	var y=111-SKILL_HEIGHT*.5
	if fleeting(): speed_rect=Rect2(-SKILL_HEIGHT-GAP*.5,y,SKILL_HEIGHT,SKILL_HEIGHT)
	else: speed_rect=label_rect(Lang.t(data.speed).to_upper(),y)

# Мимолётная карта выглядит призраком: шейдер на самой карте и дымка позади неё.
const VEIL=Rect2(-270,-350,540,700)
var ghost=null
var veil=null
func haunt():
	if !fleeting() or face_down:
		if veil: veil.hide()
		if ghost and material==ghost: material=null
		return
	if !ghost:
		ghost=ghost_material()
		veil=Node2D.new()
		veil.material=ghost_material()
		veil.material.set_shader_parameter("veil",true)
		veil.show_behind_parent=true
		veil.draw.connect(func(): veil.draw_rect(VEIL,Color.WHITE))
		add_child(veil)
	veil.show()
	for layer in [ghost,veil.material]:
		layer.set_shader_parameter("spell",spell)
		layer.set_shader_parameter("badges",data.factions.size())
	material=ghost

static func ghost_material():
	var made=ShaderMaterial.new()
	made.shader=preload("res://shaders/fleeting.gdshader")
	made.set_shader_parameter("seed",randf()*40)
	return made

func fleeting_rect():
	return Rect2(Vector2(speed_rect.end.x+GAP,speed_rect.position.y),speed_rect.size)

const RAISED=Color("8dffaa")
const LOWERED=Color("ff9a94")

# Одно правило для поля и увеличенной карты: сравнение с числом из каталога.
static func stat_color(value,base,normal=WHITE,raised=RAISED,lowered=LOWERED):
	if value==base: return normal
	return raised if value>base else lowered
# Цифра стоимости во время её снижения. Пусто — обычная текущая цена.
var price_look={}:
	set(value):
		price_look=value
		queue_redraw()
var playable=false
var aura=0.0
# Рубашка нужна при перевороте и для скрытых карт соперника.
var face_down=false:
	set(value):
		if face_down==value: return
		face_down=value
		haunt()
		queue_redraw()

func draw_back():
	for layer in [[Rect2(-165,-238,330,476),DARK,GOLD,22,6],[Rect2(-147,-220,294,440),Color("193348"),Color("887858"),13,3]]:
		var style=StyleBoxFlat.new()
		style.bg_color=layer[1]
		style.border_color=layer[2]
		style.set_corner_radius_all(layer[3])
		style.set_border_width_all(layer[4])
		draw_style_box(style,layer[0])
	for r in [120,90,50]:
		draw_polyline([Vector2(0,-r*1.45),Vector2(r,0),Vector2(0,r*1.45),Vector2(-r,0),Vector2(0,-r*1.45)],GOLD,4,true)
	draw_circle(Vector2.ZERO,53,DARK,true,-1,true)
	draw_circle(Vector2.ZERO,53,GOLD,false,4,true)
	draw_string(bold,Vector2(-60,25),"S",HORIZONTAL_ALIGNMENT_CENTER,120,70,GOLD)

static func fade_aura(level,enabled,delta):
	return move_toward(level,1.0 if enabled else 0.0,delta/.32)

var spell:bool
var speed_rect=Rect2()
var frame:Texture2D
const SHIELDS = [preload("res://art/frames/shield.png"), preload("res://art/frames/shield_double.png")]
const SPELL_FRAME=preload("res://art/frames/spell.png")
const FIGHTER_FRAME=preload("res://art/frames/fighter.png")

func setup(index):
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	card_id=index
	data=Catalog.lookup(index)
	base_energy=data.energy
	spell=data.has("speed")
	grants=[]
	frame=SPELL_FRAME if spell else FIGHTER_FRAME
	assert(!data.name.is_empty() and Catalog.valid_factions(data) and GEMS.has(data.rarity))
	assert(!spell or (SPEED_ICONS.has(data.speed) and !data.description.is_empty()))
	portrait=load("res://art/"+data.art+"_short.webp")
	full=null
	skill_rect=Rect2()
	trigger_rect=Rect2()
	term_rects.clear()
	speed_rect=Rect2()
	place_speed()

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
func number(value,center,size_factor=1.0,color=WHITE):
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
		# Второе значение сдвига — для вертикального письма, в строке оно опускало бы цифры.
		pen.x+=ts.font_get_glyph_advance(rid,n,glyph).x
	var origin=center-bounds.get_center()
	draw_string_outline(bold,origin,digits,HORIZONTAL_ALIGNMENT_LEFT,-1,n,3,Color("a0060818"))
	draw_string(bold,origin,digits,HORIZONTAL_ALIGNMENT_LEFT,-1,n,color)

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
	var stats=Vector2i(data.attack+buff,data.health) if current==null else current
	var base=stats if current==null else Vector2i(data.attack,data.health)
	number(stats.x,Vector2(-123,211),1.0,stat_color(stats.x,base.x))
	number(stats.y,Vector2(123,211),1.0,stat_color(stats.y,base.y))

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

static func speed_icon(canvas,center,speed,size=32):
	var extent=Vector2.ONE*size
	canvas.draw_texture_rect(SPEED_ICONS[speed],Rect2(center-extent*.5,extent),false)

const BADGE_SIZE=50.6
const BADGE_STEP=56

func badge_center(index):
	return (Vector2(113,-176) if spell else Vector2(141,-199))+Vector2(0,index*BADGE_STEP)

func faction_at(local_point):
	for i in data.factions.size():
		if local_point.distance_to(badge_center(i))<=BADGE_SIZE*.5:
			return data.factions[i]
	return ""

const SKILL_SCALE=1.14
const ICON=26*SKILL_SCALE
const GAP=8*SKILL_SCALE
const LABEL_GAP=5*SKILL_SCALE
const PAD_X=9*SKILL_SCALE
const PAD_Y=5*SKILL_SCALE
const SKILL_FONT_SIZE=roundi(17*SKILL_SCALE)
const MAX_SKILLS=6
const TEXT_BOTTOM=165
const BLOCK_GAP=5
const TEXT_SIZE=19
# Ниже у заклинания начинаются рамка и камень редкости.
const SPELL_TEXT_BOTTOM=212
const SKILL_HEIGHT=ICON+2*PAD_Y

func label_rect(caption,y):
	var label_width=ceilf(bold.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,SKILL_FONT_SIZE).x)
	var width=minf(278,ICON+2*PAD_X+LABEL_GAP+label_width)
	return Rect2(-width*.5,y,width,SKILL_HEIGHT)

func draw_label_plate(rect,key,caption):
	plate(rect.position.x,rect.position.y,rect.size.x,rect.size.y,8*SKILL_SCALE,GOLD,.935)
	var icon=Rect2(rect.position+Vector2(PAD_X,PAD_Y),Vector2.ONE*ICON)
	if spell:
		speed_icon(self,icon.get_center(),key,SKILL_HEIGHT-4)
	else:
		var left=countdown if countdown!=null else data.get("countdown")
		Skills.draw_icon(self,key,icon,left,left!=null and left<=1)
	var label_start=icon.end.x+LABEL_GAP
	var label_width=rect.end.x-PAD_X-label_start
	text(caption,label_start+label_width*.5,rect.get_center().y+6*SKILL_SCALE,SKILL_FONT_SIZE,GOLD,bold,label_width)

func draw_speed():
	if !fleeting():
		draw_label_plate(speed_rect,data.speed,Lang.t(data.speed).to_upper())
		return
	for slot in [speed_rect,fleeting_rect()]: plate(slot.position.x,slot.position.y,slot.size.x,slot.size.y,8*SKILL_SCALE,GOLD,.935)
	speed_icon(self,speed_rect.get_center(),data.speed,SKILL_HEIGHT-4)
	Skills.draw_icon(self,"Мимолётность",fleeting_rect().grow(-PAD_Y))

func skill_gap(slots):
	return minf(GAP,(284-slots*SKILL_HEIGHT)/maxi(1,slots-1))

func skill_slot(i):
	var x=skill_rect.position.x+i*(SKILL_HEIGHT+skill_gap(mini(skill_keys().size(),MAX_SKILLS)))
	return Rect2(x,skill_rect.position.y,SKILL_HEIGHT,SKILL_HEIGHT)

func draw_skills(keys,bottom):
	var caption=Skills.caption(keys,MAX_SKILLS)
	var y=bottom-SKILL_HEIGHT
	if keys.size()==1:
		skill_rect=label_rect(caption,y)
		draw_label_plate(skill_rect,keys[0],caption)
		return

	var slots=mini(keys.size(),MAX_SKILLS)
	var row_width=slots*SKILL_HEIGHT+(slots-1)*skill_gap(slots)
	skill_rect=Rect2(-row_width*.5,y,row_width,SKILL_HEIGHT)
	for i in slots:
		var slot=skill_slot(i)
		plate(slot.position.x,y,SKILL_HEIGHT,SKILL_HEIGHT,8*SKILL_SCALE,GOLD,.935)
		if i==slots-1 and caption:
			text(caption,slot.get_center().x,slot.get_center().y+6*SKILL_SCALE,SKILL_FONT_SIZE,GOLD,bold,SKILL_HEIGHT-4)
		else:
			var left=countdown if countdown!=null else data.get("countdown")
			Skills.draw_icon(self,keys[i],slot.grow(-PAD_Y),left,left!=null and left<=1)

static func line_step(n):
	return maxf(23,Fonts.body.get_height(TEXT_SIZE))*n/TEXT_SIZE

# У бойца описание растёт вверх, а у заклинания место ограничено: лишние строки уменьшают шрифт.
func description_size(count):
	var n=TEXT_SIZE
	if spell:
		while n>11 and speed_rect.end.y+BLOCK_GAP+line_step(n)*count>SPELL_TEXT_BOTTOM: n-=1
	return n

func draw_copy(lines,line_height,n):
	term_rects.clear()
	var keys=skill_keys()
	var y=TEXT_BOTTOM
	if spell:
		text(Catalog.title(data),0,speed_rect.position.y-BLOCK_GAP-title.get_descent(31),31,WHITE,title,278,3)
		draw_speed()
		y=speed_rect.end.y+BLOCK_GAP
	else:
		# Выстраиваем блоки снизу вверх, оставляя свободную полосу над характеристиками.
		if lines:
			y-=line_height*lines.size()
			trigger_rect=Rect2(-142,y,284,line_height*lines.size())
		var bottom=y-(BLOCK_GAP if lines else 0)
		if keys:
			draw_skills(keys,bottom)
		text(Catalog.title(data),0,name_bottom-title.get_descent(31),31,WHITE,title,278,3)
	for line in lines:
		draw_description_line(line,y,n)
		y+=line_height

# Измеряем отдельные слова в той же строке и тем же размером, что и описание.
static var glossary_pattern=make_glossary_pattern()

static func make_glossary_pattern():
	var pattern=RegEx.new()
	pattern.compile("(?<![\\p{L}])("+"|".join(Skills.FORMS.keys()+Skills.TIPS.keys()).to_lower()+")(?![\\p{L}])")
	return pattern

# Термины описания на языке игрока. В переводе они пишутся с заглавной буквы, поэтому обычный глагол attack не подсвечивается.
static var glossary={}

static func terms():
	if glossary.get("code")!=Lang.code:
		var keys={}
		for key in Skills.TIPS: keys[Lang.t(key)]=key
		var pattern=RegEx.new()
		pattern.compile("(?<![\\p{L}])("+"|".join(keys.keys())+")(?![\\p{L}])")
		glossary={"code":Lang.code,"keys":keys,"pattern":pattern}
	return glossary

static func find_terms(line):
	var found=[]
	if Lang.code!=Lang.SOURCE:
		var known=terms()
		for item in known.pattern.search_all(line):
			found.append({"key":known.keys[item.get_string()],"start":item.get_start(),"end":item.get_end()})
		return found
	for item in glossary_pattern.search_all(line.to_lower()):
		var key=Skills.FORMS.get(item.get_string(),"")
		for candidate in Skills.TIPS:
			if candidate.to_lower()==item.get_string(): key=candidate
		found.append({"key":key,"start":item.get_start(),"end":item.get_end()})
	return found

func description_parts(line,y,n=TEXT_SIZE):
	var font=Fonts.body
	while n>11 and font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,n).x>283: n-=1
	var width=font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,n).x
	var parts=[]
	for found in find_terms(line):
		var start=font.get_string_size(line.substr(0,found.start),HORIZONTAL_ALIGNMENT_LEFT,-1,n).x
		var end=font.get_string_size(line.substr(0,found.end),HORIZONTAL_ALIGNMENT_LEFT,-1,n).x
		parts.append({"key":found.key,"start":found.start,"end":found.end,"rect":Rect2(-width*.5+start,y,end-start,font.get_height(n))})
	return {"parts":parts,"size":n,"width":width}

func draw_description_line(line,y,size):
	var layout=description_parts(line,y,size)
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

func draw_silence():
	# Полученные после Безмолвия навыки действуют, поэтому их плашку не перечёркиваем.
	var top=skill_rect.end.y if skills!=null and skills else name_bottom
	var area=Rect2(-142,top,284,TEXT_BOTTOM-top)
	if area.size.y<SKILL_HEIGHT: return
	draw_rect(area,Color(DARK,.5))
	# Мазок крупнее блока описания, пропорции картинки сохраняются.
	var height=clampf(area.size.y*1.25,80,160)
	var size=Vector2(height*SILENCE_CROSS.get_width()/SILENCE_CROSS.get_height(),height)
	draw_texture_rect(SILENCE_CROSS,Rect2(area.get_center()-size*.5,size),false)

func _draw():
	if face_down:
		draw_back()
		return
	var lines=Catalog.description(data).split("\n",false)
	var text_size=description_size(lines.size())
	var line_height=line_step(text_size)
	name_bottom=TEXT_BOTTOM
	skill_rect=Rect2()
	if lines: name_bottom-=line_height*lines.size()+BLOCK_GAP
	if skill_keys(): name_bottom-=SKILL_HEIGHT+BLOCK_GAP
	if spell: spell_frame()
	else: fighter_frame()

	var price_at=Vector2(-113,-184) if spell else Vector2(-139,-207)
	if price_look.is_empty(): number(data.energy,price_at,1.2,price_tint())
	else:
		draw_set_transform(price_at,0,Vector2.ONE*price_look.size)
		number(price_look.value,Vector2.ZERO,1.2,price_look.color)
		draw_set_transform(Vector2.ZERO)
	var count=data.factions.size()
	var anchor=badge_center(0)
	draw_texture_rect(SHIELDS[count-1],Rect2(anchor-Vector2(200,280),Vector2(400,560)),false)
	for i in count:
		var size=Vector2.ONE*BADGE_SIZE
		draw_texture_rect(Catalog.Factions.icon(data.factions[i]),Rect2(badge_center(i)-size*.5,size),false)
	draw_copy(lines,line_height,text_size)
	if silenced: draw_silence()
	var gem=GEMS[data.rarity]
	diamond(Vector2(0,232),20,DARK)
	diamond(Vector2(0,232),16,gem)
	diamond(Vector2(0,231),8,gem.lightened(.27))
