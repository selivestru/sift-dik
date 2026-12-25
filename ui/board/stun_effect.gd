extends Node2D

const Skills=preload("res://ui/cards/skills.gd")
const ICON=Skills.ICONS["Оглушение"]
const DELAY=.16
const LAND=.72
const RELEASE=.48
const VIOLET=Color("bd67ff")
var hits=[]
var clock=0.0
var active=false
@onready var field=get_parent()

func _ready():
	z_index=13

func clear():
	hits.clear()
	active=false
	queue_redraw()

func start(source,unit,lane=-1):
	hits.append({"source":source,"unit":unit,"age":0.0,"lane":lane})
	field.dirty=true

func pending(source):
	return hits.any(func(h): return is_same(h.source,source))

func applying(unit):
	return hits.any(func(h): return h.age<LAND and is_same(h.unit,unit))

func holding(unit):
	return hits.any(func(h): return h.lane>=0 and h.age<LAND and is_same(h.unit,unit))

func holds_lane(lane):
	return hits.any(func(h): return h.lane==lane and h.age<LAND and h.unit.side!=field.game.round_owner)

func advance(delta):
	clock=fmod(clock+delta,TAU*10)
	if hits:
		for h in hits: h.age+=delta
		hits=hits.filter(func(h): return h.age<LAND+(.31 if h.lane>=0 else .10))
		field.dirty=true
	var units=field.prediction.units if field.prediction!=null else field.game.units
	var visible_now=units.any(func(u): return u.stunned and u.life>0)
	if field.intro: visible_now=field.intro.elapsed<RELEASE and !field.intro.stunned.is_empty()
	if active or visible_now: queue_redraw()
	active=visible_now

func badge(unit):
	var keys=field.skill_icons(unit)
	var slots=mini(keys.size()+int(!keys.has("Оглушение")),field.skill_slots(unit))
	# Кольцо Отсчёта стоит впереди оглушения.
	var index=int(keys.has("Отсчёт"))
	return field.icon_rect(unit,field.unit_center(unit),index,slots,"Оглушение").get_center()

func spiral(p,r,angle,alpha):
	draw_set_transform(p,angle)
	draw_texture_rect(ICON,Rect2(-Vector2.ONE*r,Vector2.ONE*r*2),false,Color(1,1,1,alpha))
	draw_set_transform(Vector2.ZERO)

func apply_icon(h):
	if h.age<DELAY: return
	var t=(h.age-DELAY)/(LAND-DELAY)
	var rise=smoothstep(0,.28,t)
	var travel=smoothstep(.44,1,t)
	var center=field.unit_center(h.unit)
	var p=center.lerp(badge(h.unit),travel)+Vector2(17*sin(PI*travel),-9*(1-travel))
	var fade=1-smoothstep(.24,.89,t)
	var radius=lerpf(12+24*rise,9.5,travel)
	for i in 5:
		draw_circle(p,radius*(1.6-i*.16),Color(VIOLET,.085*fade*rise))
	draw_arc(center,14+67*(1-pow(1-t,3)),0,TAU,56,Color(VIOLET,fade*rise),3,true)
	draw_circle(p,radius,Color("200931",.84*rise))
	spiral(p,radius,TAU*(1-pow(1-t,3)),rise)

func stars(u,fade=1.0):
	var origin=field.unit_center(u)+Vector2(0,-field.unit_height(u)*.5+(31 if !u.side else 16)-18*(1-fade))
	var orbit=PackedVector2Array()
	for j in 41: orbit.append(origin+Vector2.from_angle(TAU*j/40)*Vector2(31,7))
	draw_polyline(orbit,Color(VIOLET,.65*fade),1.5,true)
	for j in 3:
		var a=clock*2.1+TAU*j/3
		var center=origin+Vector2.from_angle(a)*Vector2(31,7)
		var r=7+sin(a)*1.6
		draw_circle(center,r*1.35,Color(.12,.05,.18,.63*fade))
		Skills.draw_star(self,center,r,a*.5,Color(VIOLET,fade),Color("ffde96",fade))

func _draw():
	if field.intro:
		var fade=1-smoothstep(0,RELEASE,field.intro.elapsed)
		if fade>0:
			for u in field.intro.stunned:
				stars(u,fade)
				spiral(badge(u),9.5*fade,PI*(1-fade),fade)
		return
	if field.game.ending: return
	for i in field.game.units.size():
		var u=field.game.units[i]
		var result=field.prediction.units[i] if field.prediction!=null else u
		if result.stunned and result.life>0 and !applying(result): stars(u)
	for h in hits:
		if h.age<LAND and h.unit.life>0: apply_icon(h)
