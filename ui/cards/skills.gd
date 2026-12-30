extends RefCounted

const Lang=preload("res://i18n/lang.gd")

const ICONS={
	"Безмолвие":preload("res://art/skills/silence.webp"),
	"Оглушение":preload("res://art/skills/stun.webp"),
	"Пробивание":preload("res://art/skills/overwhelm.webp"),
	"Эзотерика":preload("res://art/skills/attune.webp"),
	"Изворотливость":preload("res://art/skills/elusive.webp"),
	"Уязвимость":preload("res://art/skills/vulnerable.webp"),
	"Вспыльчивость":preload("res://art/skills/brash.webp"),
	"Эфемерность":preload("res://art/skills/ephemeral.webp"),
	"Стойкость":preload("res://art/skills/tough.webp"),
	"Быстрая атака":preload("res://art/skills/quick.webp"),
	"Восстановление":preload("res://art/skills/regeneration.webp"),
	"Выбор противника":preload("res://art/skills/challenge.webp"),
	"Щит":preload("res://art/skills/barrier.webp"),
	"Ярость":preload("res://art/skills/fury.webp"),
	"Мимолётность":preload("res://art/skills/fleeting.webp"),
	"Устрашение":preload("res://art/skills/fearsome.webp"),
	"Таран":preload("res://art/skills/impact.webp")
}
const TIPS={
	"Безмолвие":"Снимает с бойца навыки, способности и все действующие эффекты. Ранения остаются. Новые эффекты действуют как обычно.",
	"Оглушение":"Выводит бойца из боя. До конца раунда владелец не может отправить его в атаку или защиту. Враг может заставить его блокировать.",
	"Пробивание":"В атаке избыточный урон проходит в Репутацию противника. Если защитник погиб до удара, проходит весь урон.",
	"Отсчёт":"В начале каждого раунда счётчик уменьшается на 1. На нуле срабатывает эффект карты.",
	"Эзотерика":"При призыве восполняет 1 ед. Энергии заклинаний. В резерве помещается до 3 ед.",
	"Начало раунда":"Срабатывает в начале каждого раунда после добора карт.",
	"Самому слабому":"Сначала сравнивается атака, затем текущее здоровье, затем стоимость. Выбирается боец с меньшим значением.",
	"Изворотливость":"Можно заблокировать только бойцом с навыком \"Изворотливость\".",
	"Уязвимость":"Атакующий враг может выбрать этого бойца, и тому придется блокировать.",
	"Вспыльчивость":"Можно заблокировать только бойцом с 3 или более ед. здоровья.",
	"Устрашение":"Можно заблокировать только бойцом с 3 или более ед. атаки.",
	"Таран":"Когда этот боец наносит удар в атаке, Репутация противника дополнительно теряет 1 ед. Заряды складываются.",
	"Эфемерность":"Этот боец умирает к концу раунда или когда наносит удар.",
	"Стойкость":"Получает на 1 ед. урона меньше из всех источников.",
	"Быстрая атака":"Атакуя, наносит удар прежде блокирующего бойца.",
	"Восстановление":"В конце раунда полностью восполняет здоровье этого бойца.",
	"Выбор противника":"Может выбирать, какой вражеский боец блокирует.",
	"Щит":"Блокирует следующий урон, получаемый целью. Действует до конца раунда.",
	"Поддержка":"Если атакует боец поддержки, боец справа от него получает усиление.",
	"Розыгрыш":"Срабатывает при розыгрыше карты из руки.",
	"Атака":"Этот эффект сработает, когда боец пойдет в атаку.",
	"Призыв":"Срабатывает, когда боец появляется на поле любым способом, не только из руки.",
	"Ярость":"Когда этот боец убивает врага ударом, он навсегда получает +1|+1.",
	"Мимолётность":"Если карту не разыграть, она исчезнет из руки в конце раунда.",
	"Удар по Репутации":"Срабатывает, когда удар этого бойца снижает Репутацию противника.",
	"Переманивание":"Боец переходит на другую сторону со всеми ранениями и эффектами. В конце раунда он возвращается. Если для него нет места, он исчезает, но не погибает."
}
# Другие формы слов в описаниях карт.
const FORMS={"отсчитайте":"Отсчёт","оглушите":"Оглушение","оглушить":"Оглушение","мимолётную":"Мимолётность","быструю атаку":"Быстрая атака","переманиваете":"Переманивание","переманили":"Переманивание","переманить":"Переманивание"}

static func visible_count(total,limit):
	return total if total<=limit else limit-1

static func slot_keys(keys,limit,index):
	var count=visible_count(keys.size(),limit)
	if index==count: return keys.slice(count)
	return [keys[index]]

static func caption(keys,limit):
	if keys.size()==1: return Lang.t(keys[0]).to_upper()
	if keys.size()>limit: return "+"+str(keys.size()-visible_count(keys.size(),limit))
	return ""

const COUNTDOWN="Отсчёт"

# number и urgent нужны только кольцу Отсчёта.
static func draw_icon(canvas,key,rect,number=null,urgent=false,opacity=1.0):
	if key==COUNTDOWN:
		draw_countdown(canvas,rect.get_center(),rect.size.x*.5,number,urgent,opacity)
	elif ICONS.has(key):
		canvas.draw_texture_rect(ICONS[key],rect,false)
	else:
		canvas.draw_circle(rect.get_center(),rect.size.x*.47,Color("101929"))
		canvas.draw_string(preload("res://ui/fonts.gd").display,rect.position+Vector2(0,rect.size.y*.72),Lang.t(key).left(1),HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,15,Color("f4cc84"))

# Отсчёт — разорванное кольцо с числом раундов. На единице краснеет.
static func draw_countdown(canvas,center,radius,number,urgent,opacity=1.0):
	var color=Color("ff6a5c") if urgent else Color("8fd63f")
	var width=maxf(2.0,radius*.2)
	canvas.draw_circle(center,radius,Color("101929",opacity),true,-1,true)
	for i in 4:
		var from=i*PI*.5-PI*.5+.17
		canvas.draw_arc(center,radius-width*.5,from,from+PI*.5-.34,10,Color(color,opacity),width,true)
	if number==null: return
	var font=preload("res://ui/fonts.gd").display
	var size=roundi(radius*1.35)
	# Выравнивание по ширине округляет до пикселя и сдвигает цифру влево,
	# поэтому середину считаем сами по крупному кеглю.
	var advance=font.get_string_size(str(number),HORIZONTAL_ALIGNMENT_LEFT,-1,100).x*size/100.0
	canvas.draw_string(font,center+Vector2(-advance*.5,size*.36),str(number),HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color("fff6df",opacity))

static func draw_star(canvas,center,radius,angle,fill=Color("ffcc46"),edge=Color("fff5b4")):
	var points=PackedVector2Array()
	for i in 10:
		points.append(center+Vector2.from_angle(angle-PI*.5+i*PI/5)*radius*(.46 if i%2 else 1.0))
	canvas.draw_colored_polygon(points,fill)
	points.append(points[0])
	canvas.draw_polyline(points,edge,1.2,true)
