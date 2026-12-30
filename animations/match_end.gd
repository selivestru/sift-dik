extends Node2D

# Экран конца партии: появляется герб, крылья расправляются, затем проступает итог.
# Всё рисуется кодом, время отсчитывает поле через advance().

const Fonts=preload("res://ui/fonts.gd")
const CENTER=Vector2(640,350)
const MENU=Rect2(534,646,212,50)
const WINGS_START=.55
const TITLE_START=1.45
const BUTTONS_START=2.0
const DONE=2.5

# light — свечение и надпись, main — крылья и кристалл, metal — оправа.
const Lang=preload("res://i18n/lang.gd")
const PALETTES={
	"Победа":{"light":Color("fff2c4"),"main":Color("65ddf1"),"deep":Color("14679a"),
		"metal":Color("dbba7b"),"text":Color("ffd86a"),"back":Color("081426")},
	"Поражение":{"light":Color("ffd9d2"),"main":Color("ff5360"),"deep":Color("8c1226"),
		"metal":Color("b58a7c"),"text":Color("ff4a55"),"back":Color("17070c")},
	"Ничья":{"light":Color("ffffff"),"main":Color("b9c8da"),"deep":Color("4a5a72"),
		"metal":Color("c3c7cf"),"text":Color("cdd6e4"),"back":Color("0b1019")},
}

var field
var result=""
var age=0.0
var pointer=Vector2(-500,-500)
var palette=PALETTES["Ничья"]
var glow=GradientTexture2D.new()
var title=Node2D.new()
var title_material=ShaderMaterial.new()

func _init():
	hide()
	glow.width=256
	glow.height=256
	glow.fill=GradientTexture2D.FILL_RADIAL
	glow.fill_from=Vector2(.5,.5)
	glow.fill_to=Vector2(1,.5)
	glow.gradient=Gradient.new()
	glow.gradient.offsets=PackedFloat32Array([0,.45,1])
	glow.gradient.colors=PackedColorArray([Color(1,1,1,1),Color(1,1,1,.35),Color(1,1,1,0)])
	title_material.shader=preload("res://shaders/title_gradient.gdshader")
	title.material=title_material
	title.draw.connect(draw_title)
	add_child(title)

func open(outcome):
	result=outcome
	palette=PALETTES.get(outcome,PALETTES["Ничья"])
	age=0.0
	pointer=Vector2(-500,-500)
	title_material.set_shader_parameter("top_color",palette.light)
	title_material.set_shader_parameter("bottom_color",palette.text)
	title_material.set_shader_parameter("top_y",-42.0)
	title_material.set_shader_parameter("bottom_y",30.0)
	show()
	advance(0)

func close():
	result=""
	age=0.0
	hide()

func advance(delta):
	age+=delta
	# Надпись «вдавливается» в табличку чуть позже раскрытия крыльев.
	var t=phase(TITLE_START,.45)
	title.position=CENTER
	title.scale=Vector2.ONE*lerpf(1.55,1.0,ease_out(t))
	title.modulate.a=t
	queue_redraw()
	title.queue_redraw()

func finished():
	return age>=DONE

func phase(start,length):
	return clampf((age-start)/length,0.0,1.0)

func ease_out(t):
	return 1.0-pow(1.0-t,3)

# Проскакивает конечное положение и возвращается.
func overshoot(t):
	var u=t-1.0
	return 1.0+u*u*(2.4*u+1.4)

func _draw():
	if result=="": return
	var screen=field.area if field else Rect2(0,0,1280,800)
	var dim=phase(0,.5)
	draw_rect(screen,Color(palette.back,.9*dim))
	var burst=phase(TITLE_START,.15)*(1.0-phase(TITLE_START+.15,.7))
	var breath=.04*sin(age*1.8)
	draw_glow(CENTER+Vector2(0,10),Vector2(1180,760)*(1.0+breath),Color(palette.deep,.6*dim))
	draw_glow(CENTER,Vector2(820,430),Color(palette.main,(.2+.35*burst+breath)*dim))
	draw_rays(phase(WINGS_START,.9))
	var rise=phase(.1,.55)
	var size=overshoot(rise)
	var base=Transform2D(0,Vector2.ONE*maxf(.01,size),0,CENTER+Vector2(0,(1.0-ease_out(rise))*70))
	var alpha=phase(.1,.25)
	draw_streaks(phase(WINGS_START+.35,.8))
	draw_wings(base,alpha)
	draw_emblem(base,alpha)
	draw_set_transform(Vector2.ZERO)
	draw_glow(CENTER,Vector2(1000,120+260*burst),Color(palette.light,.7*burst))
	draw_sparks(screen,phase(TITLE_START,.6))
	draw_buttons(phase(BUTTONS_START,.4))
	draw_set_transform(Vector2.ZERO)

func draw_glow(center,size,color):
	draw_texture_rect(glow,Rect2(center-size*.5,size),false,color)

func draw_rays(t):
	if t<=0: return
	for i in 14:
		var angle=TAU*i/14.0+age*.06
		var width=.035+.025*(i%3)
		var far=520.0+90.0*(i%2)
		draw_polygon(PackedVector2Array([CENTER,CENTER+Vector2.from_angle(angle-width)*far,CENTER+Vector2.from_angle(angle+width)*far]),
			PackedColorArray([Color(palette.light,.13*t),Color(palette.main,0),Color(palette.main,0)]))

func bezier(a,b,c,t):
	return a.lerp(b,t).lerp(b.lerp(c,t),t)

# Одно перо: изогнутый клинок, сужающийся к острию.
func draw_blade(transform,length,width,alpha):
	const STEPS=12
	var bend=Vector2(length*.55,width*.55)
	var tip=Vector2(length,-width*1.25)
	var upper=PackedVector2Array()
	var lower=PackedVector2Array()
	for i in STEPS:
		var t=float(i)/STEPS
		var point=bezier(Vector2.ZERO,bend,tip,t)
		var normal=(bezier(Vector2.ZERO,bend,tip,t+.01)-point).normalized().orthogonal()
		var half=width*.5*(1.0-t*t)+1.0
		upper.append(point+normal*half)
		lower.append(point-normal*half)
	var shape=upper.duplicate()
	shape.append(tip)
	for i in range(STEPS-1,-1,-1): shape.append(lower[i])
	var colors=PackedColorArray()
	for point in shape:
		var t=clampf(point.x/length,0,1)
		colors.append(Color(palette.deep.lerp(palette.main,t),(.35+.45*t)*alpha))
	draw_set_transform_matrix(transform)
	draw_polygon(shape,colors)
	var edge=upper.duplicate()
	edge.append(tip)
	draw_polyline(edge,Color(palette.light,.9*alpha),2.0,true)
	edge=lower.duplicate()
	edge.append(tip)
	draw_polyline(edge,Color(palette.main,.8*alpha),1.4,true)
	draw_line(Vector2.ZERO,bezier(Vector2.ZERO,bend,tip,.72),Color(palette.light,.35*alpha),1.2,true)

func draw_wings(base,alpha):
	# Корень пера, угол в сложенном и раскрытом виде, длина, ширина.
	const FEATHERS=[
		[Vector2(250,-22),1.25,-.40,330.0,44.0],
		[Vector2(262,4),1.45,-.16,320.0,40.0],
		[Vector2(250,30),1.65,.09,270.0,34.0],
	]
	for side in [-1,1]:
		var mirror=base*Transform2D(Vector2(side,0),Vector2(0,1),Vector2.ZERO)
		for i in FEATHERS.size():
			var f=FEATHERS[i]
			var t=phase(WINGS_START+i*.1,.75)
			var open_amount=overshoot(t)
			var wave=.018*sin(age*2.1-i*.7)*t
			var angle=lerpf(f[1],f[2],open_amount)+wave
			var stretch=lerpf(.45,1.0,ease_out(t))
			draw_blade(mirror*Transform2D(angle,f[0]),f[3]*stretch,f[4],alpha*lerpf(.25,1.0,t))

func metal_colors(points,top,bottom):
	var colors=PackedColorArray()
	for point in points:
		var t=clampf(inverse_lerp(top,bottom,point.y),0,1)
		var color=palette.metal.lightened(.5).lerp(palette.metal,clampf(t*2.4,0,1))
		colors.append(color.lerp(palette.metal.darkened(.65),clampf(t*1.6-.6,0,1)))
	return colors

func metal(points,top,bottom,alpha):
	var colors=metal_colors(points,top,bottom)
	for i in colors.size(): colors[i].a=alpha
	draw_polygon(points,colors)
	var edge=points.duplicate()
	edge.append(points[0])
	draw_polyline(edge,Color(palette.back,alpha),2.0,true)

func mirrored(points):
	var other=PackedVector2Array()
	for i in range(points.size()-1,-1,-1): other.append(Vector2(-points[i].x,points[i].y))
	return other

func gem(center,half,alpha):
	var top=center+Vector2(0,-half.y)
	var right=center+Vector2(half.x,-half.y*.3)
	var bottom=center+Vector2(0,half.y)
	var left=center+Vector2(-half.x,-half.y*.3)
	draw_polygon(PackedVector2Array([top,center,left]),PackedColorArray([Color(palette.light,alpha),Color(palette.main,alpha),Color(palette.main,alpha)]))
	draw_polygon(PackedVector2Array([top,right,center]),PackedColorArray([Color(palette.main,alpha),Color(palette.deep,alpha),Color(palette.main,alpha)]))
	draw_polygon(PackedVector2Array([left,center,bottom]),PackedColorArray([Color(palette.main,alpha),Color(palette.light,alpha),Color(palette.deep,alpha)]))
	draw_polygon(PackedVector2Array([center,right,bottom]),PackedColorArray([Color(palette.main,alpha),Color(palette.deep,alpha),Color(palette.deep,alpha)]))
	draw_polyline(PackedVector2Array([top,right,bottom,left,top]),Color(palette.light,alpha),1.6,true)

func draw_emblem(base,alpha):
	draw_set_transform_matrix(base)
	# Верхние рога и нижние серпы лежат под табличкой.
	var horn=PackedVector2Array([Vector2(28,-72),Vector2(96,-92),Vector2(122,-150),Vector2(118,-112),
		Vector2(178,-118),Vector2(138,-96),Vector2(128,-66),Vector2(64,-56)])
	var claw=PackedVector2Array([Vector2(30,70),Vector2(132,74),Vector2(236,66),Vector2(158,92),
		Vector2(104,112),Vector2(92,142),Vector2(132,166),Vector2(78,160),Vector2(48,118)])
	metal(horn,-150,-56,alpha)
	metal(mirrored(horn),-150,-56,alpha)
	metal(claw,66,166,alpha)
	metal(mirrored(claw),66,166,alpha)
	var frame=PackedVector2Array([Vector2(0,-108),Vector2(62,-80),Vector2(262,-72),Vector2(352,-90),
		Vector2(336,-46),Vector2(410,0),Vector2(336,46),Vector2(352,90),Vector2(262,74),Vector2(62,82),
		Vector2(0,112),Vector2(-62,82),Vector2(-262,74),Vector2(-352,90),Vector2(-336,46),Vector2(-410,0),
		Vector2(-336,-46),Vector2(-352,-90),Vector2(-262,-72),Vector2(-62,-80)])
	metal(frame,-108,112,alpha)
	var plate=PackedVector2Array([Vector2(0,-78),Vector2(66,-58),Vector2(300,-52),Vector2(372,0),
		Vector2(300,52),Vector2(66,58),Vector2(0,78),Vector2(-66,58),Vector2(-300,52),Vector2(-372,0),
		Vector2(-300,-52),Vector2(-66,-58)])
	var dark=PackedColorArray()
	for point in plate:
		dark.append(Color(palette.back.darkened(.55).lerp(palette.deep.darkened(.7),clampf(point.y/90.0+.3,0,1)),alpha))
	draw_polygon(plate,dark)
	plate.append(plate[0])
	draw_polyline(plate,Color(palette.metal.lightened(.45),alpha),2.4,true)
	var drop=PackedVector2Array([Vector2(0,80),Vector2(52,106),Vector2(30,170),Vector2(0,212),
		Vector2(-30,170),Vector2(-52,106)])
	metal(drop,80,212,alpha)
	draw_glow(Vector2(0,138),Vector2(150,190)*(1.0+.08*sin(age*3.0)),Color(palette.main,.55*alpha))
	gem(Vector2(0,138),Vector2(27,54),alpha)
	gem(Vector2(0,-102),Vector2(13,24),alpha)

# Потоки ветра, расходящиеся из-под крыльев.
func draw_streaks(t):
	if t<=0: return
	for side in [-1,1]:
		for i in 5:
			var points=PackedVector2Array()
			var colors=PackedColorArray()
			for step in 25:
				var u=step/24.0
				var x=side*(90+u*520*ease_out(t))
				var y=60+i*21+sin(u*5.0-age*2.4+i)*13*u-u*u*(70-i*18)
				points.append(CENTER+Vector2(x,y))
				colors.append(Color(palette.light,sin(PI*u)*.24*t))
			draw_polyline_colors(points,colors,1.0+(i%2)*1.5,true)

func draw_sparks(screen,t):
	if t<=0: return
	for i in 46:
		var speed=16.0+i%7*9
		# Победные искры взлетают, пепел поражения опадает.
		var direction=1.0 if result=="Поражение" else -1.0
		var y=screen.position.y+fposmod(i*137.0+direction*age*speed,screen.size.y)
		var x=screen.position.x+fposmod(i*311.0,screen.size.x)+sin(age*.9+i)*14
		var twinkle=.45+.55*absf(sin(age*(1.1+i%4*.35)+i))
		var point=Vector2(x,y)
		draw_circle(point,1.2+i%3*.8,Color(palette.light,t*twinkle*.8),true,-1,true)
		if i%11==0:
			var arm=10.0*twinkle
			draw_line(point-Vector2(arm,0),point+Vector2(arm,0),Color(palette.light,t*twinkle),1.0,true)
			draw_line(point-Vector2(0,arm),point+Vector2(0,arm),Color(palette.light,t*twinkle),1.0,true)

func draw_buttons(t):
	if t<=0: return
	draw_set_transform(Vector2(0,(1.0-ease_out(t))*24))
	var over=finished() and MENU.has_point(pointer)
	var box=StyleBoxFlat.new()
	box.bg_color=Color(palette.deep.darkened(.35 if over else .65),t)
	box.border_color=Color(palette.light if over else palette.metal,t)
	box.set_border_width_all(2)
	box.set_corner_radius_all(8)
	draw_style_box(box,MENU)
	draw_string(Fonts.display,Vector2(MENU.position.x,MENU.get_center().y+8),Lang.t("В меню"),
		HORIZONTAL_ALIGNMENT_CENTER,MENU.size.x,22,Color("f8eed9",t))

func draw_title():
	if result=="": return
	var text=Lang.t(result).to_upper()
	var size=92 if text.length()<8 else 76
	var spacing=14.0
	var width=0.0
	for letter in text: width+=Fonts.display.get_string_size(letter,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x+spacing
	var pen=Vector2(-(width-spacing)*.5,size*.33)
	for letter in text:
		title.draw_char_outline(Fonts.display,pen,letter,size,8,Color(.02,.02,.04))
		title.draw_char(Fonts.display,pen,letter,size,Color.WHITE)
		pen.x+=Fonts.display.get_string_size(letter,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x+spacing
