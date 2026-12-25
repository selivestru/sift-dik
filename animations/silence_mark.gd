extends Node2D

# Безмолвие: значок летит к бойцу, ложится на портрет печатью и гаснет.
const ICON=preload("res://art/skills/silence.webp")
const TINT=Color("b04dff")
const SIZE=64.0
@onready var styles=get_parent()

func icon(p,size,alpha):
	draw_circle(p,size*.62,Color("1a0b2b",.85*alpha),true,-1,true)
	draw_arc(p,size*.62,0,TAU,48,Color(TINT,alpha),2,true)
	draw_texture_rect(ICON,Rect2(p-Vector2.ONE*size*.42,Vector2.ONE*size*.84),false,Color(1,1,1,alpha))

func _draw():
	var flights=styles.flights
	var field=styles.field
	if field.intro: return
	for f in flights.active:
		if f.get("style","")!=styles.SILENCE or f.age>=flights.HIT: continue
		var t=flights.progress(f)
		for i in range(10,0,-1):
			var u=t-i*.028
			if u>0: draw_circle(styles.point(f,u),13*(1-i/11.0),Color(TINT,.5*(1-i/11.0)),true,-1,true)
		icon(styles.point(f,t),lerpf(30,46,t),1.0)
	for m in styles.marks:
		if m.style!=styles.SILENCE or !styles.alive(m.target): continue
		var t=m.age/styles.LIFE[m.style]
		var p=field.unit_center(m.target)
		var fade=1.0-smoothstep(.6,1.0,t)
		var size=Vector2(field.card_width(m.target),field.unit_height(m.target))
		draw_rect(Rect2(p-size*.5,size),Color("1a0b2b",.55*fade))
		var ring=smoothstep(0,.6,t)
		draw_arc(p,SIZE*.6+44*ring,0,TAU,64,Color(TINT,1-ring),3,true)
		# Печать падает сверху: сначала крупная, затем обычного размера.
		icon(p,SIZE*(1+.7*pow(1-minf(1,t/.18),2)),fade)
