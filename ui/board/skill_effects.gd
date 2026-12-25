extends Node2D

const Abilities=preload("res://core/match/abilities.gd")
# Номера совпадают с ветвями шейдера. Один прямоугольник на деталь.
enum Part { BOLT, ARMOR, CHAIN, GOLD_CHAIN, OVERWHELM, WARNING }
@onready var field=get_parent()
const CATCH_TIME=.48
var catches=[]
const ARMOR_TIME=1.12
const LOCK=.76
# Высота и отступ совпадают с HEIGHT и INSET в шейдере.
const BOLT_HEIGHT=68.0
const BOLT_INSET=20.0
const BOLT_REACH=7.0
var armor_effects=[]
const BLOCK_TIME=.60
const Fonts=preload("res://ui/fonts.gd")
var impact_layer=Node2D.new()
var blocks=[]

func block_damage(unit):
	# Стойкость может сработать ещё до конца анимации её получения.
	armor_effects=armor_effects.filter(func(effect): return !is_same(effect.unit,unit))
	blocks.append({"unit":unit,"age":0.0})
	field.dirty=true
	impact_layer.queue_redraw()

func advance_blocks(delta):
	for i in range(blocks.size()-1,-1,-1):
		var effect=blocks[i]
		effect.age+=delta
		if effect.age>=BLOCK_TIME or !field.game.units.any(func(u): return is_same(u,effect.unit)):
			blocks.remove_at(i)
	impact_layer.queue_redraw()

func draw_blocks():
	if field.prediction!=null or (field.intro and !field.intro.landed): return
	for effect in blocks:
		var u=effect.unit
		var t=effect.age/BLOCK_TIME
		var fade=1.0-smoothstep(.53,1.0,t)
		var rect=field.unit_stat_cell(u,1).grow(-1.5)
		var center=rect.get_center()
		var direction=-1 if u.side else 1
		var gold=Color("ffd465")
		if u.life>0 or effect.age<.24:
			var pulse=1.0-smoothstep(.05,.58,t)
			impact_layer.draw_rect(rect,Color(gold,.3*pulse))
			impact_layer.draw_rect(rect,Color(Color("fff5ba"),pulse),false,2,true)
			var x=lerpf(rect.position.x+4,rect.end.x-4,smoothstep(0,.48,t))
			impact_layer.draw_line(Vector2(x+3,rect.position.y),Vector2(x-3,rect.end.y),Color(Color.WHITE,.75*pulse),3,true)
		for i in 10:
			var ray=Vector2.from_angle(i*2.4)
			var tip=center+ray*(9+(1.0-(1.0-t)*(1.0-t))*(17+5*(i%4)))
			impact_layer.draw_line(tip-ray*7*fade,tip,Color(gold,fade),2*fade,true)
		var pos=field.unit_center(u)+Vector2(-44,direction*(field.unit_height(u)*.5-32+5*t)-10)
		var box=Rect2(pos,Vector2(88,21))
		impact_layer.draw_rect(box,Color(Color("19140e"),.92*fade))
		impact_layer.draw_rect(box,Color(gold,fade),false,1)
		impact_layer.draw_string(Fonts.display,pos+Vector2(0,15),"−1 к урону",HORIZONTAL_ALIGNMENT_CENTER,88,15,Color(gold,fade))

func armor(unit,delay=0.0):
	armor_effects.append({"unit":unit,"age":-delay})
	field.dirty=true

func armor_progress(unit):
	for effect in armor_effects:
		if is_same(effect.unit,unit): return effect.age/ARMOR_TIME
	return 1.0

func armored(unit):
	return Abilities.has_skill(unit,"Стойкость") and armor_progress(unit)>=LOCK

func capture(target):
	for effect in catches:
		if is_same(effect.target,target):
			effect.age=0.0
			return
	catches.append({"target":target,"age":0.0})
	queue_redraw()

func _process(delta):
	if field.paused: return
	if blocks: advance_blocks(delta)
	if !catches and !armor_effects: return
	for i in range(armor_effects.size()-1,-1,-1):
		var effect=armor_effects[i]
		var before=effect.age
		effect.age+=delta
		if before<LOCK*ARMOR_TIME and effect.age>=LOCK*ARMOR_TIME: field.dirty=true
		if effect.age>=ARMOR_TIME or effect.unit.life<=0: armor_effects.remove_at(i)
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
	impact_layer.z_index=11
	impact_layer.draw.connect(draw_blocks)
	add_child(impact_layer)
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

# Молнии идут по полосе характеристик и не закрывают цифры. На скамейке этой полосы нет.
func lightning(u,center,half,phase,forward):
	for x in [-1,1]:
		var cell=field.unit_stat_cell(u,int(x>0))
		var inner=(cell.end.x if x>0 else cell.position.x)-x*BOLT_INSET
		var outer=center.x+x*(half.x+BOLT_REACH)
		part(Part.BOLT,Vector2((inner+outer)*.5,cell.get_center().y),Vector2(absf(outer-inner),BOLT_HEIGHT),u.wide,phase+x*.19,Vector2(x,-forward))
		if !is_same(field.striker,u) or field.trail<=0: continue
		# При ударе разряд тянется назад вдоль боковой кромки.
		var length=half.y*2+field.trail*50
		var start=center+Vector2(x*half.x,forward*half.y)
		part(Part.BOLT,start-Vector2(0,forward*length*.5),Vector2(length,BOLT_HEIGHT*.5),field.trail,phase+x*.31,Vector2(1,x),-forward*PI*.5)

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
		if result.get("countdown",0)==1:
			part(Part.WARNING,field.countdown_point(u),Vector2(48,48),1.0,0)
		if strength>0 and Abilities.has_skill(result,"Пробивание"):
			for x in [-1,1]:
				var pos=center+Vector2(x*(half.x-10),0)
				part(Part.OVERWHELM,pos,Vector2(23,half.y*1.6),strength,phase,Vector2(x,1 if u.side else -1))
		var progress_armor=armor_progress(result)
		if progress_armor>=0 and progress_armor<1.0:
			var health=field.unit_stat_cell(u,1)
			part(Part.ARMOR,health.get_center(),Vector2(160,118),progress_armor,0)
		var challenge=Abilities.has_skill(result,"Выбор противника")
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
		if quick and strength==1.0: lightning(u,center,half,phase,forward)
		if target!=null and (pulling or progress<1.0):
			var reach=1.0 if pulling else smoothstep(0.0,.32,progress)
			var opacity=.85 if pulling else 1.0-smoothstep(.52,1.0,progress)
			for x in [-1,1]:
				var a=center+Vector2(x*(half.x-3),forward*29)
				var b=target.pos+Vector2(x*(field.card_width(target)*.5-2),-forward*(field.unit_height(target)*.5-8))
				chain(a,a.lerp(b,reach),challenge,opacity)
	draw_set_transform(Vector2.ZERO)
