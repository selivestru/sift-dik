extends RefCounted

const ICONS={
	"Оглушение":preload("res://art/skills/stun.webp"),
	"Пробивание":preload("res://art/skills/overwhelm.webp"),
	"Эзотерика":preload("res://art/skills/attune.webp"),
	"Изворотливость":preload("res://art/skills/elusive.webp"),
	"Уязвимость":preload("res://art/skills/vulnerable.webp"),
	"Вспыльчивость":preload("res://art/skills/brash.webp"),
	"Эфемерность":preload("res://art/skills/ephemeral.webp"),
	"Стойкость":preload("res://art/skills/tough.webp"),
	"Быстрая атака":preload("res://art/skills/quick.webp"),
	"Выбор противника":preload("res://art/skills/challenge.webp"),
	"Щит":preload("res://art/skills/barrier.webp")
}
const TIPS={
	"Оглушение":"Выводит бойца из боя. До конца раунда владелец не может отправить его в атаку или защиту. Враг может заставить его блокировать.",
	"Пробивание":"В атаке избыточный урон проходит в Репутацию противника. Если защитник погиб до удара, проходит весь урон.",
	"Отсчёт":"В начале каждого раунда счётчик уменьшается на 1. На нуле срабатывает эффект карты.",
	"Эзотерика":"При призыве восполняет 1 ед. Энергии заклинаний. В резерве помещается до 3 ед.",
	"Начало раунда":"Срабатывает в начале каждого раунда после добора карт.",
	"Самому слабому":"Сначала сравнивается атака, затем текущее здоровье, затем стоимость. Выбирается боец с меньшим значением.",
	"Изворотливость":"Можно заблокировать только бойцом с навыком \"Изворотливость\".",
	"Уязвимость":"Атакующий враг может выбрать этого бойца, и тому придется блокировать.",
	"Вспыльчивость":"Можно заблокировать только бойцом с 3 или более ед. здоровья.",
	"Эфемерность":"Этот боец умирает к концу раунда или когда наносит удар.",
	"Стойкость":"Получает на 1 ед. урона меньше из всех источников.",
	"Быстрая атака":"Атакуя, наносит удар прежде блокирующего бойца.",
	"Выбор противника":"Может выбирать, какой вражеский боец блокирует.",
	"Щит":"Блокирует следующий урон, получаемый целью. Действует до конца раунда.",
	"Поддержка":"Если атакует боец поддержки, боец справа от него получает усиление.",
	"Розыгрыш":"Срабатывает при розыгрыше карты из руки.",
	"Атака":"Этот эффект сработает, когда боец пойдет в атаку.",
	"Призыв":"Срабатывает, когда боец появляется на поле любым способом, не только из руки."
}

static func visible_count(total,limit):
	return total if total<=limit else limit-1

static func slot_keys(keys,limit,index):
	var count=visible_count(keys.size(),limit)
	if index==count: return keys.slice(count)
	return [keys[index]]

static func caption(keys,limit):
	if keys.size()==1: return keys[0].to_upper()
	if keys.size()>limit: return "+"+str(keys.size()-visible_count(keys.size(),limit))
	return ""

static func draw_icon(canvas,key,rect):
	if ICONS.has(key):
		canvas.draw_texture_rect(ICONS[key],rect,false)
	else:
		canvas.draw_circle(rect.get_center(),rect.size.x*.47,Color("101929"))
		canvas.draw_string(preload("res://ui/fonts.gd").display,rect.position+Vector2(0,rect.size.y*.72),key.left(1),HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,15,Color("f4cc84"))

# Значок отложенных эффектов: насекомое с числом раундов или числом эффектов.
static func draw_delay(canvas,center,label,urgent,opacity,grow):
	var radius=10.5+grow
	var edge=Color("ff8a5c") if urgent else Color("b6e35a")
	for side in [-1,1]:
		for i in [-1,0,1]:
			var root=center+Vector2(side*radius*.8,i*radius*.55)
			canvas.draw_line(root,root+Vector2(side*4.5,i*3.0),Color(edge,opacity),1.6,true)
	canvas.draw_circle(center,radius+1.5,Color("050818",.85*opacity),true,-1,true)
	canvas.draw_circle(center,radius,Color("23350f",opacity),true,-1,true)
	canvas.draw_circle(center,radius,Color(edge,opacity),false,2,true)
	var font=preload("res://ui/fonts.gd").display
	var size=17
	while size>9 and font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>radius*2-5: size-=1
	canvas.draw_string(font,center+Vector2(-20,size*.35),label,HORIZONTAL_ALIGNMENT_CENTER,40,size,Color("fff6df",opacity))

static func draw_star(canvas,center,radius,angle,fill=Color("ffcc46"),edge=Color("fff5b4")):
	var points=PackedVector2Array()
	for i in 10:
		points.append(center+Vector2.from_angle(angle-PI*.5+i*PI/5)*radius*(.46 if i%2 else 1.0))
	canvas.draw_colored_polygon(points,fill)
	points.append(points[0])
	canvas.draw_polyline(points,edge,1.2,true)
