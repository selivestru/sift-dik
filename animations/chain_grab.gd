extends Node2D

# Захват защитника через «Выбор противника» или Уязвимость. Пока врага держат мышью,
# цепи провисают между картами. При захвате они натягиваются, дёргают врага и сгорают.
const Abilities=preload("res://core/match/abilities.gd")
const TAIL=.75
# За сколько цепь долетает до врага, которого держат мышью и которого уже захватили.
const THROW=.16
const SNAP=.05
# Место для свечения и искр вокруг цепей.
const MARGIN=60.0
const SPARKS=20
const GOLD_TINT=Color("ffb93e")
const VIOLET_TINT=Color("a94dff")
var field
# time отрицательно, пока врага держат мышью.
var active=[]
var rng=RandomNumberGenerator.new()

func _ready():
	# Ниже карт руки и чисел урона.
	z_index=11

func find(target):
	for effect in active:
		if is_same(effect.target,target): return effect
	return null

func add(target):
	var view=ColorRect.new()
	view.mouse_filter=Control.MOUSE_FILTER_IGNORE
	view.show_behind_parent=true
	view.material=ShaderMaterial.new()
	view.material.shader=preload("res://shaders/chain_grab.gdshader")
	view.hide()
	add_child(view)
	var effect={"target":target,"caller":null,"time":-1.0,"reach":0.0,"sway":0.0,"tint":GOLD_TINT,"sparks":[],"view":view}
	active.append(effect)
	return effect

func capture(target):
	var effect=find(target)
	if effect==null: effect=add(target)
	effect.time=0.0
	effect.caller=field.game.unit_at_lane(1-target.side,target.lane)
	effect.tint=tint_of(effect.caller)
	effect.sparks.clear()
	for side in [-1,1]:
		for i in SPARKS:
			effect.sparks.append({"side":side,"velocity":Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(110,560),
				"width":rng.randf_range(.8,1.7),"life":rng.randf_range(.22,.62),"color":effect.tint.lerp(Color.WHITE,rng.randf()*.6)})
	refresh()

func clear():
	for effect in active: effect.view.queue_free()
	active.clear()
	queue_redraw()

func tint_of(caller):
	return GOLD_TINT if Abilities.has_skill(caller,"Выбор противника") else VIOLET_TINT

# Атакующий, к которому сейчас подносят врага.
func pulling():
	var game=field.game
	if !(field.drag is Dictionary) or field.fight_slot<0 or field.drag.side==game.round_owner: return null
	var caller=game.unit_at_lane(game.round_owner,field.fight_slot)
	return caller if caller!=null and game.can_force(caller,field.drag) else null

func advance(delta):
	var caller=pulling()
	if caller!=null:
		var held=find(field.drag)
		if held==null: held=add(field.drag)
		held.time=-1.0
		held.caller=caller
		held.tint=tint_of(caller)
	if !active: return
	for i in range(active.size()-1,-1,-1):
		var effect=active[i]
		if effect.time>=0:
			effect.time+=delta
			effect.reach=move_toward(effect.reach,1.0,delta/SNAP)
			effect.caller=field.game.unit_at_lane(1-effect.target.side,effect.target.lane)
		else:
			var held=caller!=null and is_same(effect.target,field.drag)
			effect.sway+=delta
			effect.reach=move_toward(effect.reach,1.0 if held else 0.0,delta/THROW)
		if finished(effect):
			effect.view.queue_free()
			active.remove_at(i)
	refresh()

func finished(effect):
	if effect.caller==null or effect.caller.life<=0 or effect.target.life<=0: return true
	if field.striker!=null or field.game.ending or field.intro: return true
	if effect.time<0: return effect.reach<=0
	return effect.time>=TAIL or !effect.target.forced

func half(unit):
	return Vector2(field.card_width(unit),field.unit_height(unit))*.5+Vector2.ONE*field.RIM

func refresh():
	field.dirty=true
	queue_redraw()
	for effect in active:
		var a=field.unit_center(effect.caller)
		var b=field.unit_center(effect.target)
		var near=half(effect.caller)
		var far=half(effect.target)
		var way=signf(b.y-a.y)
		a.y+=way*near.y
		b.y-=way*far.y
		var wide=maxf(near.x,far.x)
		var area=Rect2(a,Vector2.ZERO).expand(b).grow_individual(wide,0,wide,0).grow(MARGIN)
		var view=effect.view
		view.show()
		view.position=area.position
		view.size=area.size
		var data=view.material
		data.set_shader_parameter("from_edge",a-area.position)
		data.set_shader_parameter("to_edge",b-area.position)
		data.set_shader_parameter("widths",Vector2(near.x,far.x))
		data.set_shader_parameter("tint",effect.tint)
		data.set_shader_parameter("time",effect.time)
		data.set_shader_parameter("reach",effect.reach)
		data.set_shader_parameter("sway",effect.sway)

# Врага дёргает к атакующему, атакующий подаётся назад.
func tug(unit):
	for effect in active:
		if effect.time<0 or effect.caller==null: continue
		var power=30.0 if is_same(unit,effect.target) else (11.0 if is_same(unit,effect.caller) else 0.0)
		if power==0: continue
		var t=effect.time-.04
		var spring=effect.time/.04 if t<0 else cos(t*17)*exp(-t*8.5)
		return Vector2(0,signf(effect.caller.pos.y-effect.target.pos.y)*power*spring*(1-smoothstep(.55,TAIL,effect.time)))
	return Vector2.ZERO

func _draw():
	for effect in active:
		if effect.time<0: continue
		var t=effect.time
		var slow=exp(-t*5.0)
		var size=half(effect.target)
		# Без рывка карты, иначе искры прыгают вместе с ней.
		var edge=effect.target.pos+Vector2(0,signf(effect.caller.pos.y-effect.target.pos.y)*size.y)
		for s in effect.sparks:
			if t>=s.life: continue
			var p=edge+Vector2(s.side*size.x*.72,310*t*t)+s.velocity*(1-slow)/5.0
			var tip=(s.velocity*slow+Vector2(0,620*t))*.022
			var color=Color(s.color,1-smoothstep(s.life*.45,s.life,t))
			draw_line(p-tip,p+tip+Vector2(.5,0),Color(color,color.a*.25),s.width*3,true)
			draw_line(p-tip,p+tip+Vector2(.5,0),color,s.width,true)
