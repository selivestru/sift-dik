extends Node2D

const Abilities=preload("res://core/match/abilities.gd")
# Номера совпадают с ветвями шейдера. Один прямоугольник на деталь.
enum Part { BOLT, PLATE, CHAIN, GOLD_CHAIN }
@onready var field=get_parent()
const CATCH_TIME=.48
var catches=[]

func capture(target):
	for effect in catches:
		if is_same(effect.target,target):
			effect.age=0.0
			return
	catches.append({"target":target,"age":0.0})
	queue_redraw()

func _process(delta):
	if !catches or field.paused: return
	for i in range(catches.size()-1,-1,-1):
		var effect=catches[i]
		effect.age+=delta
		if effect.age>=CATCH_TIME or !effect.target.forced: catches.remove_at(i)
	queue_redraw()

func catch_progress(target):
	for effect in catches:
		if is_same(target,effect.target): return effect.age/CATCH_TIME
	return 1.0

func _ready():
	material=ShaderMaterial.new()
	material.shader=preload("res://shaders/skill_parts.gdshader")

static func attack_strength(unit,attacker):
	if unit.lane<0: return .44
	return 1.0 if unit.side==attacker else 0.0

func part(kind,pos,size,strength,seed_value,flip=Vector2.ONE,angle=0.0):
	draw_set_transform(pos,angle,flip)
	var data=Color(kind/10.0,strength,fposmod(seed_value,1.0),size.x/512.0)
	draw_texture_rect(field.white_pixel,Rect2(-size*.5,size),false,data)

func chain(a,b,gold,strength):
	var delta=b-a
	if delta.length()<7: return
	part(Part.GOLD_CHAIN if gold else Part.CHAIN,(a+b)*.5,Vector2(delta.length(),19),strength,0,Vector2.ONE,delta.angle())

func _draw():
	var game=field.game
	if game.ending or field.intro: return
	for i in game.units.size():
		var u=game.units[i]
		var result=field.prediction.units[i] if field.prediction!=null else u
		if result.life<=0: continue
		var center=field.unit_center(u)
		var half=Vector2(field.card_width(u),field.unit_height(u))*.5+Vector2.ONE*field.RIM
		var strength=attack_strength(u,game.round_owner)
		var phase=i*.317
		var quick=Abilities.has_skill(result,"Быстрая атака")
		var tough=Abilities.has_skill(result,"Стойкость")
		var challenge=Abilities.has_skill(result,"Выбор противника")
		var vulnerable=Abilities.has_skill(result,"Уязвимость")
		var forward=1 if u.side else -1
		var target=null
		var pulling=false
		if strength==1.0 and field.striker==null:
			target=game.unit_at_lane(1-u.side,u.lane)
			if target!=null and !target.forced: target=null
			if field.drag is Dictionary and field.fight_slot==u.lane and game.can_force(u,field.drag):
				target=field.drag
				pulling=true
		var progress=catch_progress(target)
		for x in [-1,1]:
			var edge=center+Vector2(x*half.x,0)
			if quick and strength>0:
				var moving=is_same(field.striker,u)
				var length=half.y*2+field.trail*64 if moving else half.y*2
				var shift=Vector2(0,-forward*(length-half.y*2)*.5)
				part(Part.BOLT,edge+shift,Vector2(30,length),1.0 if moving else strength,phase+x*.19,Vector2(x,forward))
			for y in [-1,1]:
				var corner=center+half*Vector2(x,y)
				if tough:
					part(Part.PLATE,corner-Vector2(x,y)*2,Vector2(32,32),1,phase,Vector2(-x,-y))
				if vulnerable:
					# Цепь проходит через угол, вдали от цифр и подписи навыка.
					var offset=17 if tough else 13
					chain(corner+Vector2(-x*offset,y*3),corner+Vector2(x*3,-y*offset),false,1.0)
		if target!=null and (pulling or progress<1.0):
			var reach=1.0 if pulling else smoothstep(0.0,.32,progress)
			var opacity=.85 if pulling else 1.0-smoothstep(.52,1.0,progress)
			for x in [-1,1]:
				var a=center+Vector2(x*(half.x-3),forward*29)
				var b=target.pos+Vector2(x*(field.card_width(target)*.5-2),-forward*(field.unit_height(target)*.5-8))
				chain(a,a.lerp(b,reach),challenge,opacity)
	draw_set_transform(Vector2.ZERO)
