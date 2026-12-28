extends Node2D

const Abilities=preload("res://core/match/abilities.gd")
# Номера совпадают с ветвями шейдера. Один прямоугольник на деталь.
enum Part { BOLT }
@onready var field=get_parent()
# Высота и отступ совпадают с HEIGHT и INSET в шейдере.
const BOLT_HEIGHT=68.0
const BOLT_INSET=20.0
const BOLT_REACH=7.0
# Герб, пластина Стойкости и её отклик на удар. Слой добавляет поле, он выше огня удара.
var plate=preload("res://animations/armor_plate.gd").new()
var armor_effects:
	get: return plate.gains
var blocks:
	get: return plate.blocks

func block_damage(unit):
	plate.block(unit)
	field.dirty=true

func armor(unit,delay=0.0):
	plate.gain(unit,delay)
	field.dirty=true

func armor_progress(unit):
	return plate.progress(unit)

func armored(unit):
	return Abilities.has_skill(unit,"Стойкость") and armor_progress(unit)>=plate.LOCK

func _process(delta):
	if !field.paused: plate.advance(delta)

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
		var forward=1 if u.side else -1
		if quick and strength==1.0: lightning(u,center,half,phase,forward)
	draw_set_transform(Vector2.ZERO)
