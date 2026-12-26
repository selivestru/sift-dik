extends RefCounted

# Гибель эфемерного бойца, подогнана под ephemeral_death.wav: пока нарастает треск,
# сетка трещин расходится по всей карте, на ударе карта разлетается на мелкие осколки.
# Модель уже считает бойца погибшим, поэтому до раскола карту на экране держит этот файл.
const CRACKED=.50
const SPLIT=.55
const DURATION=1.40
# Второй всплеск звука: осколки начинают крошиться.
const CRUMBLE=.70
const PIECES=85
# Соседи смыкаются, когда большая часть осколков уже разлетелась.
const CLEARED=1.0
const EMBER=Color("ff5425")
const HOT=Color("ffdc91")
var field
var entries=[]
var rng=RandomNumberGenerator.new()

func start(unit,rate=1.0):
	if find(unit)!=null: return
	var size=Vector2(field.card_width(unit),field.unit_height(unit))+Vector2.ONE*2*field.RIM
	var entry={"unit":unit,"age":0.0,"rate":rate,"pieces":[],"rect":Rect2()}
	entry.cells=cells(size)
	entry.cracks=cracks(entry.cells,size)
	entries.append(entry)
	field.dirty=true

func clear():
	entries.clear()

func find(unit):
	for entry in entries:
		if is_same(entry.unit,unit): return entry
	return null

func active():
	return !entries.is_empty()

# Карта ещё цела, на ней растут трещины.
func holding(unit):
	var entry=find(unit)
	return entry!=null and entry.age<SPLIT

func blocking():
	return entries.any(func(e): return e.age<CLEARED)

func advance(delta):
	if !entries: return
	# Погибшие одновременно звучат как один.
	if entries.any(func(e): return e.age==0.0): field.sounds.play("ephemeral_death")
	for entry in entries:
		var before=entry.age
		entry.age+=delta*entry.rate
		if before<SPLIT and entry.age>=SPLIT: split(entry)
	entries=entries.filter(func(e): return e.age<DURATION)
	field.dirty=true

# Перед расколом карта мелко дрожит.
func shake(unit):
	var entry=find(unit)
	if entry==null or entry.age>=SPLIT: return Vector2.ZERO
	return Vector2(sin(entry.age*171),cos(entry.age*143))*2.2*smoothstep(.22,SPLIT,entry.age)

# Оставляет часть многоугольника по одну сторону прямой.
static func clip(points,origin,normal):
	var result=[]
	for i in points.size():
		var a=points[i]
		var b=points[(i+1)%points.size()]
		var da=(a-origin).dot(normal)
		var db=(b-origin).dot(normal)
		if da<=0: result.append(a)
		if (da<0 and db>0) or (da>0 and db<0): result.append(a.lerp(b,da/(da-db)))
	return result

# Разбиение Вороного: каждому осколку достаётся область вокруг своей точки.
func cells(size):
	var columns=maxi(2,roundi(sqrt(PIECES*size.x/size.y)))
	var rows=maxi(2,roundi(float(PIECES)/columns))
	var step=size/Vector2(columns,rows)
	var sites=[]
	for y in rows:
		for x in columns:
			sites.append((Vector2(x,y)+Vector2(rng.randf_range(.05,.95),rng.randf_range(.05,.95)))*step)
	# Границы ячейки задают только соседи по триангуляции Делоне.
	var near=[]
	for i in sites.size(): near.append({})
	var triangles=Geometry2D.triangulate_delaunay(PackedVector2Array(sites))
	for i in range(0,triangles.size(),3):
		for j in 3:
			var a=triangles[i+j]
			var b=triangles[i+(j+1)%3]
			near[a][b]=true
			near[b][a]=true
	var result=[]
	for i in sites.size():
		var site=sites[i]
		var cell=[Vector2.ZERO,Vector2(size.x,0),size,Vector2(0,size.y)]
		for j in near[i]:
			var other=sites[j]
			cell=clip(cell,(site+other)*.5,other-site)
		if cell.size()>2: result.append(cell)
	return result

# Общие края осколков. Время появления — путь по трещинам от центра карты.
static func cracks(shapes,size):
	var points=[]
	var ids={}
	var links={}
	for cell in shapes:
		var path=[]
		for p in cell:
			var key=Vector2i((p*4).round())
			if !ids.has(key):
				ids[key]=points.size()
				points.append(p)
			path.append(ids[key])
		for i in path.size():
			var a=points[path[i]]
			var b=points[path[(i+1)%path.size()]]
			var border=(absf(a.x-b.x)<.1 and (a.x<.1 or a.x>size.x-.1)) or (absf(a.y-b.y)<.1 and (a.y<.1 or a.y>size.y-.1))
			if path[i]!=path[(i+1)%path.size()] and !border:
				links[Vector2i(mini(path[i],path[(i+1)%path.size()]),maxi(path[i],path[(i+1)%path.size()]))]=true
	var around=[]
	var reach=[]
	for p in points:
		around.append([])
		reach.append(INF)
	for link in links:
		around[link.x].append(link.y)
		around[link.y].append(link.x)
	var root=-1
	for i in points.size():
		if around[i] and (root<0 or points[i].distance_to(size*.5)<points[root].distance_to(size*.5)): root=i
	if root<0: return []
	reach[root]=0.0
	var queue=[root]
	while queue:
		var i=queue.pop_front()
		for j in around[i]:
			var path=reach[i]+points[i].distance_to(points[j])
			if path<reach[j]-.001:
				reach[j]=path
				queue.append(j)
	var result=[]
	var longest=.001
	for link in links:
		var a=link.x if reach[link.x]<=reach[link.y] else link.y
		var b=link.y if a==link.x else link.x
		if reach[a]==INF: reach[a]=0.0
		var finish=reach[a]+points[a].distance_to(points[b])
		longest=maxf(longest,finish)
		result.append({"a":points[a]/size,"b":points[b]/size,"from":reach[a],"to":finish})
	for crack in result:
		crack.from/=longest
		crack.to/=longest
	return result

func frame_rect(unit):
	var size=Vector2(field.card_width(unit),field.unit_height(unit))+Vector2.ONE*2*field.RIM
	return Rect2(field.unit_center(unit)-size*.5,size)

# Портрет и полоса характеристик разлетаются отдельными кусочками.
func split(entry):
	var unit=entry.unit
	var rect=frame_rect(unit)
	entry.rect=rect
	var inner=rect.grow(-field.UNIT_BORDER)
	var rail=field.stat_rail(inner,unit.side,unit.wide)
	var art=inner
	art.size.y-=rail.size.y
	if !unit.side: art.position.y+=rail.size.y
	var seam=Vector2(0,rail.position.y if unit.side else rail.end.y)
	var toward=Vector2.DOWN if unit.side else Vector2.UP
	var crop=field.portrait_crop(unit,art.size)
	var texture_size=field.portraits[unit.card_id].get_size()
	var scale=rect.size/source_size(entry.cells)
	for cell in entry.cells:
		var shape=cell.map(func(p): return rect.position+p*scale)
		for part in 2:
			var points=clip(shape,seam,-toward if part else toward)
			if points.size()<3: continue
			var center=Vector2.ZERO
			for p in points: center+=p/points.size()
			var piece={"center":center,"points":points.map(func(p): return p-center),"rail":part==1,"uv":[],"color":Color.WHITE}
			if part:
				piece.color=Color("987348")
				for i in 2:
					if field.stat_cell(rail,unit.wide,i).grow(1).has_point(center): piece.color=Color("9f263e") if i else Color("bc6013")
			for p in points:
				var at=(p.clamp(art.position,art.end)-art.position)/art.size
				piece.uv.append((crop.position+at*crop.size)/texture_size)
			var away=(center-rect.get_center())/(rect.size*.5)
			piece.velocity=away*rng.randf_range(110,330)+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(10,90)+Vector2(0,-45)
			piece.spin=rng.randf_range(-11,11)
			piece.life=rng.randf_range(.5,DURATION-SPLIT)
			entry.pieces.append(piece)

static func source_size(shapes):
	var result=Vector2.ZERO
	for cell in shapes:
		for p in cell: result=result.max(p)
	return result

# Рисуется поверх целой карты, вместе с ней.
func draw_cracks(unit):
	var entry=find(unit)
	if entry==null or entry.age>=SPLIT: return
	var rect=frame_rect(unit)
	var progress=pow(clampf((entry.age-.03)/(CRACKED-.03),0,1),1.25)
	var heat=smoothstep(.30,SPLIT,entry.age)
	field.draw_rect(rect.grow(-field.UNIT_BORDER),Color("170916",.38*smoothstep(.05,CRACKED,entry.age)))
	var lines=PackedVector2Array()
	var glow=PackedColorArray()
	var core=PackedColorArray()
	var main=PackedVector2Array()
	var main_colors=PackedColorArray()
	for crack in entry.cracks:
		var reach=clampf((progress-crack.from)/maxf(.001,crack.to-crack.from),0,1)
		if reach<=0: continue
		lines.append(rect.position+crack.a*rect.size)
		lines.append(rect.position+crack.a.lerp(crack.b,reach)*rect.size)
		glow.append(Color(EMBER,.16+.24*heat))
		core.append(Color(EMBER.lerp(HOT,.45+.55*heat),.8))
		# Первые трещины у центра толще остальных.
		if crack.from<.32:
			main.append_array(lines.slice(-2))
			main_colors.append(HOT.lerp(Color.WHITE,heat*.6))
	if lines.is_empty(): return
	field.draw_multiline_colors(lines,glow,2.6+1.4*heat)
	field.draw_multiline_colors(lines,core,.7+.3*heat,true)
	if main: field.draw_multiline_colors(main,main_colors,1.4+.4*heat,true)

func draw():
	for entry in entries:
		if entry.age<SPLIT: continue
		var age=entry.age-SPLIT
		if age<.14:
			var flash=1.0-age/.14
			field.draw_rect(entry.rect.grow(age*90),Color(HOT,.5*flash*flash))
		draw_pieces(entry,age,false)
		draw_pieces(entry,age,true)

func draw_pieces(entry,age,rail):
	var points=PackedVector2Array()
	var colors=PackedColorArray()
	var uv=PackedVector2Array()
	var indices=PackedInt32Array()
	var edges=PackedVector2Array()
	var edge_colors=PackedColorArray()
	# Быстрый разлёт, который гасит воздух, затем падение.
	var travel=(1.0-exp(-age*3.4))/3.4
	var heat=1.0-smoothstep(0,.45,age)
	for piece in entry.pieces:
		if piece.rail!=rail or age>=piece.life: continue
		var fade=1.0-smoothstep(piece.life*.5,piece.life,age)
		var size=1.0-.65*smoothstep(CRUMBLE-SPLIT,piece.life,age)
		var center=piece.center+piece.velocity*travel+Vector2(0,210)*age*age
		var first=points.size()
		var tint=Color(piece.color.lerp(HOT,.35*heat),fade)
		for i in piece.points.size():
			points.append(center+piece.points[i].rotated(piece.spin*travel*2)*size)
			colors.append(tint)
			uv.append(piece.uv[i])
			if i>1: indices.append_array([first,first+i-1,first+i])
		for i in piece.points.size():
			edges.append(points[first+i])
			edges.append(points[first+(i+1)%piece.points.size()])
			edge_colors.append(Color(EMBER.lerp(HOT,heat),fade*(.25+.6*heat)))
	if indices.is_empty(): return
	var texture=RID() if rail else field.portraits[entry.unit.card_id].get_rid()
	RenderingServer.canvas_item_add_triangle_array(field.get_canvas_item(),indices,points,colors,uv,PackedInt32Array(),PackedFloat32Array(),texture)
	field.draw_multiline_colors(edges,edge_colors,1.0,true)
