extends SceneTree

const Card=preload("res://ui/cards/card.gd")
const C=Card.Catalog
const Lang=C.Lang
const Decks=preload("res://cards/decks.gd")
const Rows=preload("res://ui/cards/effect_rows.gd")
const Fixture=preload("res://tests/fixture.gd")
# Формы слов для поиска терминов, замена буквы в поиске и двуязычный заголовок первого запуска.
const INNER=["отсчитайте","оглушите","оглушить","мимолётную","быструю атаку","переманиваете","переманили","переманить","ё","е","Выберите язык"]
var table
var menu
var cyrillic=RegEx.create_from_string("[А-Яа-яЁё]")
var failed=false

func check(ok,note=""):
	if !ok:
		failed=true
		push_error("Язык: ",note," ",get_stack())

func _initialize(): call_deferred("run")

func holders(text):
	return RegEx.create_from_string("%[sd]").search_all(text).map(func(found): return found.get_string())

func translated(text,context=""):
	var result=Lang.t(text,context)
	check(!cyrillic.search(result),"нет перевода: "+text)
	check(holders(text)==holders(result),"другие подстановки: "+text)

# Все русские строки интерфейса и карт должны быть в файле перевода.
func scan(folder):
	for name in DirAccess.get_directories_at(folder): scan(folder+"/"+name)
	var literal=RegEx.create_from_string('"((?:[^"\\\\]|\\\\.)*)"')
	for name in DirAccess.get_files_at(folder):
		if name.get_extension()!="gd": continue
		for line in FileAccess.get_file_as_string(folder+"/"+name).split("\n"):
			if line.strip_edges().begins_with("#"): continue
			for found in literal.search_all(line):
				var text=found.get_string(1).c_unescape()
				if cyrillic.search(text) and text not in INNER: translated(text)

func check_cards():
	for id in C._cards:
		var data=C.lookup(id)
		translated(data.name)
		translated(data.quote)
		if data.has("bold_suffix"): check(C.quote(data).ends_with(Lang.t(data.bold_suffix)),data.name)
		var card=Card.new()
		card.setup(id)
		var text=C.description(data)
		translated(data.description)
		var lines=text.split("\n",false)
		var size=card.description_size(lines.size())
		check(size>=card.description_size(data.description.split("\n",false).size()),"слишком много строк: "+data.name)
		var found=[]
		for line in lines:
			check(Card.Fonts.body.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x<=283,"широкая строка: "+line)
			for part in card.description_parts(line,0,size).parts: found.append(part.key)
		# В обоих языках подсвечиваются одни и те же термины.
		var source=[]
		for line in data.description.split("\n",false):
			for item in Card.glossary_pattern.search_all(line.to_lower()):
				var key=Card.Skills.FORMS.get(item.get_string(),"")
				for candidate in Card.Skills.TIPS:
					if candidate.to_lower()==item.get_string(): key=candidate
				source.append(key)
		for key in source: check(key in found,"%s: не подсвечен термин %s"%[data.name,key])
		for key in found: check(key in source,"%s: лишний термин %s"%[data.name,key])
		card.free()
	# Русский текст не меняется.
	check(C.lookup(C.QUINN).name=="Квинн" and C.title(C.lookup(C.QUINN))=="Quinn")

func press(name):
	var b=root.find_child(name,true,false)
	check(b!=null,name)
	if b: b.pressed.emit()
	await process_frame

func texts():
	return menu.body.find_children("*","Label",true,false).map(func(l): return l.text)+menu.body.find_children("*","Button",true,false).map(func(b): return b.text)

func run():
	Lang.path="user://test_language_%d.cfg"%OS.get_process_id()
	check(Lang.code=="ru" and Lang.t("Щит")=="Щит" and !Lang.restore())
	Lang.apply("en")
	for folder in ["cards","ui","animations"]: scan("res://"+folder)
	translated("Сбросить","deck")
	translated("Выйти","editor")
	check(Lang.t("Сбросить")=="Reset" and Lang.t("Сбросить","deck")=="Discard")
	check(Lang.quoted("a")=="“a”" and Card.Skills.caption(["Щит"],6)=="BARRIER")
	for font in [Card.Fonts.display,Card.Fonts.body]:
		for sign in "“”’'—−•·#": check(font.has_char(sign.unicode_at(0)),"нет знака "+sign)
	check_cards()
	check(Rows.rounds(1)=="1 round" and Rows.rounds(2)=="2 rounds" and Rows.rounds(5)=="5 rounds")
	Lang.apply("ru")
	check(Rows.rounds(1)=="1 раунд" and Rows.rounds(3)=="3 раунда")

	# Стол из теста не спрашивает язык, экран открываем сами.
	table=load("res://table.tscn").instantiate()
	root.add_child(table)
	menu=table.menu
	check(table.language_screen==null)
	menu.library.path="user://test_language_decks_%d.cfg"%OS.get_process_id()
	menu.library.load_failed=false
	menu.library.items=[]
	menu.library.give_starter()
	menu.library.items.append({"name":"Колоды","cards":[C.LILY]})
	table.ask_language()
	await process_frame
	check(table.language_screen.find_children("Language_*","Button",true,false).size()==2)
	await press("Language_en")
	await process_frame
	check(table.language_screen==null and Lang.code=="en" and "Settings" in texts())
	Lang.apply("ru")
	check(Lang.restore() and Lang.code=="en")

	# Названия игрока остаются, название готовой колоды переводится и после сохранения.
	menu.go(menu.Page.DECKS)
	check("Test Deck" in texts() and "Колоды" in texts())
	menu.edit(0)
	check(menu.title_field.text=="Test Deck" and !menu.dirty())
	menu.save_deck()
	check(menu.library.items[0].name==Decks.STARTER)

	menu.go(menu.Page.CARDS)
	var b=menu.browser
	b.search.text="barrier"
	b.refresh()
	check(C.JACOB in b.cards and C.LILY not in b.cards)
	b.clear_filters()
	b.rarity.select(4)
	b.refresh()
	check(b.rarity.text=="Legendary" and C.LILY in b.cards and C.SNOW not in b.cards)
	b.clear_filters()
	b.skill.select(1+Card.Skills.TIPS.keys().find("Изворотливость"))
	b.refresh()
	check(b.skill.text=="Elusive" and C.QUINN in b.cards and C.NICK not in b.cards)
	b.clear_filters()
	for text in texts(): check(!cyrillic.search(text),"меню: "+text)

	menu.go(menu.Page.LANGUAGE)
	await press("Language_ru")
	check(Lang.code=="ru" and menu.page==menu.Page.LANGUAGE and "Язык" in texts() and !menu.cached_browser)
	menu.go(menu.Page.CARDS)
	menu.browser.search.text="щит"
	menu.browser.refresh()
	check(C.JACOB in menu.browser.cards)
	menu.go(menu.Page.LANGUAGE)
	await press("Language_en")

	# Подписи матча на английском, внутренние ключи прежние.
	Fixture.start(table)
	await process_frame
	var field=table.field
	check(!cyrillic.search(field.status_text()),field.status_text())
	check(cyrillic.search(field.action())!=null or field.action()=="…")
	for label in ["Без целей","Завершить раунд","Не блокировать","Ход соперника","В меню","Выбрать цель"]:
		check(Lang.t(label).split(" ").size()==2,label)
	table.open_pause()
	for page in table.pause.Page.values():
		table.pause.show_page(page,false)
		for node in table.pause.content.find_children("*","Button",true,false)+table.pause.content.find_children("*","Label",true,false):
			check(!cyrillic.search(node.text),"пауза: "+node.text)
	# В паузе язык не меняют.
	check(table.pause.find_children("Language_*","Button",true,false).is_empty())
	table.resume_match()
	Lang.apply("ru")
	for path in [Lang.path,menu.library.path]: DirAccess.remove_absolute(path)
	if !failed: print("PASS language")
	quit(int(failed))
