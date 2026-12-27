extends RefCounted

# Подогнано под ephemeral_death.wav: на SPLIT удар, на CRUMBLE второй всплеск. После 1,2 с запись почти не слышна.
const SPLIT=.55
const CRUMBLE=.70
const DURATION=1.20
const EMBER=Color("ff5425")
const HOT=Color("ffdc91")

# Общие края трёх фрагментов в координатах портрета.
const HUB=Vector2(.49,.49)
const CRACKS=[
	[HUB,Vector2(.64,.34),Vector2(.69,.36),Vector2(1,.12)],
	[HUB,Vector2(.58,.69),Vector2(.54,.75),Vector2(.64,1)],
	[HUB,Vector2(.29,.53),Vector2(.25,.47),Vector2(0,.51)]
]
const CORNERS=[[Vector2.ONE],[Vector2(0,1)],[Vector2.ZERO,Vector2.RIGHT]]
const CENTERS=[Vector2(.8,.59),Vector2(.31,.76),Vector2(.41,.21)]
const DIRECTIONS=[Vector2(.95,.15),Vector2(-.72,.68),Vector2(-.32,-.93)]

static func outline(index):
	var points=CRACKS[index].duplicate()
	points.append_array(CORNERS[index])
	var next=CRACKS[(index+1)%3]
	for j in range(next.size()-1,0,-1): points.append(next[j])
	return points

static func draw(field,unit,t):
	if t>=DURATION: return
	if t<SPLIT: field.draw_unit(unit)
	if t<.12: return
	var size=Vector2(field.card_width(unit),field.unit_height(unit))
	var art=Rect2(unit.pos-size*.5,size).grow(field.RIM-field.UNIT_BORDER)
	var rail=field.stat_height(unit.wide)
	art.size.y-=rail
	if !unit.side: art.position.y+=rail
	if t<SPLIT:
		draw_cracks(field,unit,art,t)
		return
	var crop=field.portrait_crop(unit,art.size)
	var texture=field.portraits[unit.card_id]
	var spread=1.0-pow(1.0-clampf((t-SPLIT)/(CRUMBLE-SPLIT),0,1),2)
	var age=maxf(0,t-CRUMBLE)
	var fade=1.0-smoothstep(.15,DURATION-CRUMBLE,age)
	for i in 3:
		var path=outline(i)
		var center=CENTERS[i]
		var push=DIRECTIONS[i]*spread*24
		var angle=(i-1.25)*spread*.19
		for j in path.size():
			var a=path[j]
			var b=path[(j+1)%path.size()]
			var seed_value=float(i*11+j)
			var pivot=(center+a+b)/3.0
			var outward=(pivot-Vector2(.5,.5)).normalized()
			var velocity=outward*(58+42*sin(seed_value*7.3))+Vector2(0,-82+45*cos(seed_value*2.3))
			var drift=velocity*age+Vector2.DOWN*490*age*age
			var spin=age*7*sin(seed_value*4.6)
			var points=PackedVector2Array()
			var uv=PackedVector2Array()
			for vertex in [center,a,b]:
				var offset=((vertex-pivot)*art.size).rotated(spin)+(pivot-center)*art.size
				points.append(art.position+center*art.size+offset.rotated(angle)+push+drift)
				uv.append((crop.position+vertex*crop.size)/texture.get_size())
			field.draw_polygon(points,[Color(1,.92,.86,fade)],uv,texture)
			var rim=(a.x==b.x and a.x in [0.0,1.0]) or (a.y==b.y and a.y in [0.0,1.0])
			field.draw_line(points[1],points[2],Color(field.GOLD if rim else EMBER,fade),2 if rim else 1,true)
			if age>0:
				field.draw_line(points[0],points[1],Color(HOT,fade*.65),1,true)
				var spark=points[0]+outward*age*75
				field.draw_circle(spark,1.8*fade,Color(HOT,fade))

static func draw_cracks(field,unit,art,t):
	var start=field.countdown_point(unit)
	var flash=sin(PI*clampf((t-.12)/.43,0,1))
	field.draw_circle(start,22+flash*9,Color(EMBER,flash*.4))
	if t<.25: return
	field.draw_rect(art,Color("170916",smoothstep(.25,SPLIT,t)*.52))
	for i in 3:
		var path=CRACKS[i].duplicate()
		if i==0:
			path.reverse()
			path[0]=(start-art.position)/art.size
		var progress=clampf((t-.25)/.15 if i==0 else (t-.40)/.15,0,1)
		for j in range(path.size()-1):
			var reach=clampf(progress*(path.size()-1)-j,0,1)
			if reach<=0: break
			var a=art.position+path[j]*art.size
			var b=art.position+path[j].lerp(path[j+1],reach)*art.size
			field.draw_line(a,b,Color(EMBER,.38),7,true)
			field.draw_line(a,b,HOT,1.6,true)
