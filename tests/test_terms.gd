extends SceneTree

const Card=preload("res://ui/cards/card.gd")
var failed=false

func check(ok):
	if !ok:
		failed=true
		push_error("Термины описания: ",get_stack())

func _initialize():
	var card=Card.new()
	card.setup(5)
	check(card.data.description.replace("\n"," ")=="Поддержка: дайте Щит поддерживаемому союзнику.")
	check(Card.Skills.TIPS["Поддержка"]=="Если атакует боец поддержки, боец справа от него получает усиление.")
	var layout=card.description_parts(card.data.description.get_slice("\n",0),0)
	check(layout.parts.size()==2)
	if layout.parts.size()==2:
		card.term_rects=layout.parts
		check(card.skill_tip(layout.parts[0].rect.get_center())==["Поддержка"])
		check(card.skill_tip(layout.parts[1].rect.get_center())==["Щит"])
		check(card.skill_tip(Vector2(0,100)).is_empty())
	check(card.description_parts("щиток и атаке",0).parts.is_empty())
	check(card.description_parts("Розыгрыш: Атака",0).parts.size()==2)
	card.setup(Card.Catalog.JOSY)
	for line in card.data.description.split("\n"):
		check(card.description_parts(line,0).parts.size()==1)
	card.setup(Card.Catalog.TRIAD)
	layout=card.description_parts(card.data.description,0)
	check(layout.parts.size()==1 and layout.parts[0].key=="Отсчёт")
	card.free()
	if !failed: print("PASS terms")
	quit(int(failed))
