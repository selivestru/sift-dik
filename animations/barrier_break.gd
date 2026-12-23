extends Node2D

const DURATION=.55
const FRACTURE=.105
const GOLD=Color("ffbd32")
const LIGHT=Color("fffbd7")
@onready var field=get_parent()
var effects=[]

func _ready():
	z_index=10

func start(unit):
	effects.append({"unit":unit,"age":0.0})
	field.dirty=true
	queue_redraw()

func flashing(unit):
	return effects.any(func(e): return e.age<.24 and is_same(e.unit,unit))

func clear():
	effects.clear()
	queue_redraw()

func _process(delta):
	if field.paused or !effects: return
	for i in range(effects.size()-1,-1,-1):
		var e=effects[i]
		e.age+=delta
		if e.age>=DURATION or !field.game.units.any(func(u): return is_same(u,e.unit)):
			effects.remove_at(i)
	queue_redraw()

func _draw():
	if field.prediction!=null or field.intro: return
	for e in effects:
		var u=e.unit
		var center=field.unit_center(u)
		var half=Vector2(field.card_width(u),field.unit_height(u))*.5+Vector2.ONE*field.RIM
		var t=clampf((e.age-FRACTURE)/(DURATION-FRACTURE),0,1)
		var fade=1.0-smoothstep(.28,1,t)
		# Трещины начинаются на краях пластины, оставляя цифры открытыми.
		for edge in 4:
			var normal=Vector2.from_angle(edge*PI*.5)
			var tangent=normal.orthogonal()
			var origin=center+normal*half
			var span=absf(tangent.dot(half))
			var a=origin-tangent*span
			for i in 6:
				var seed_value=edge*6+i
				var split=(i+1)/3.0-1.0
				if i<5: split+=sin(seed_value*3.72)*.085
				var b=origin+tangent*span*split
				var point=a.lerp(b,.28+.18*(seed_value%3))
				var depth=8.0+float(seed_value*7%13)
				if edge%2 and i in [1,2,3,4]: depth=4.0
				var tip=point-normal*depth
				if e.age<FRACTURE:
					var reach=smoothstep(0,FRACTURE*.75,e.age)
					draw_line(a,b,Color(GOLD,.65),7,true)
					draw_line(a,b,LIGHT,2.6,true)
					var bend=a.lerp(tip,.55)+tangent*4
					draw_polyline([a,a.lerp(bend,reach),a.lerp(tip,reach)],Color(LIGHT,.95),1.6,true)
				else:
					shard(a,b,tip,normal,tangent,seed_value,t,fade)
				a=b

func shard(a,b,tip,normal,tangent,index,t,fade):
	# Каждый осколок вращается вокруг своего центра и падает под действием тяжести.
	var pivot=(a+b+tip)/3.0
	var velocity=normal*(35+index*13%49)+tangent*(index*23%51-25)
	var pos=pivot+velocity*t+Vector2.DOWN*62*t*t
	var angle=t*(index*11%17-8)
	var size=1.0-.85*t
	var points=PackedVector2Array()
	for vertex in [a,b,tip]:
		points.append(pos+(vertex-pivot).rotated(angle)*size)
	draw_polygon(points,PackedColorArray([Color(LIGHT,fade),Color(GOLD,.9*fade),Color("ff8712",.25*fade)]))
	draw_line(points[0],points[1],Color(LIGHT,fade),1.5*fade,true)
	var spark=pos+velocity*t*.65
	var trail=(velocity+Vector2.DOWN*124*t).normalized()
	draw_line(spark,spark+trail*(4+index%6)*fade,Color(GOLD,fade),1.6*fade,true)
