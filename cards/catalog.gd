extends RefCounted

const Factions=preload("res://cards/factions.gd")
const Lang=preload("res://i18n/lang.gd")

const LILY = 0
const SNOW = 1
const LOW_BLOW = 13
const TREMOLO = 4
const CHICK = 5
const NEUTRAL = 6
const DIK = 7
const DEREK = 8
const MAYA = 9
const TOGETHER = 10
const JOSY = 11
const TRIAD = 12
const ARIET = 14
const LICE = 15
const NICK = 16
const SECRETS = 17
const TOMMY = 18
const GUESTS = 19
const GUESTS_ALT = 20
const JAW_PUNCH = 21
const WALK = 22
const BEING_A_DIK = 23
const JAMIE = 24
const WATERING = 25
const LEMON = 26
const JACOB = 27
const DEFEND = 28
const RUSTY = 29
const PLAN_B = 30
const JOHN_BOY = 31
const ELENA = 32
const BREAKFAST = 33
const DRAW = 34
const LEON = 35
const HELP_BRO = 36
const COIN = 37
const DEER = 38
const BEE = 39
const SAGE = 40
const BARRAGE = 41
const QUINN = 42
const FOR_TWO = 43
const SARAH = 44
const DEAL = 45
const ACCEPT = 46
const REFUSE = 47
const STANLEY = 48
const STANLEY_CALL = 49
const CALEB = 50
const WHO_FIRST = 51
const PATHS = [CHICK, NEUTRAL, DIK]
const COIN_SIDES = [DEER, BEE]
const ANSWERS = [ACCEPT, REFUSE]

# Только для просмотра. В каждой группе можно открыть любую карту первой.
const RELATED_GROUPS = [[DEREK, MAYA, TOGETHER], [TREMOLO, CHICK], [TREMOLO, NEUTRAL], [TREMOLO, DIK],
	[STANLEY, STANLEY_CALL], [TRIAD, TREMOLO], [TRIAD, MAYA], [TRIAD, JOSY], [ARIET, LICE], [NICK, SECRETS],
	[TOMMY, GUESTS], [TOMMY, GUESTS_ALT], [TOMMY, JAW_PUNCH],
	[BEING_A_DIK, TREMOLO], [BEING_A_DIK, DEREK], [JAMIE, WATERING], [JAMIE, LEMON], [JACOB, DEFEND],
	[RUSTY, PLAN_B], [JOHN_BOY, ELENA], [JOHN_BOY, BREAKFAST], [ELENA, DRAW],
	[LEON, HELP_BRO], [LEON, JAMIE], [HELP_BRO, JAMIE],
	[TOMMY, COIN], [COIN, DEER], [COIN, BEE],
	[SAGE, BARRAGE], [QUINN, FOR_TWO], [SARAH, DEAL], [CALEB, WHO_FIRST]]

static func related_ids(id,groups=RELATED_GROUPS):
	var ids=[id]
	for group in groups:
		if id in group:
			for other in group:
				if other not in ids: ids.append(other)
	return ids

# Ключ — постоянный ID. ID 2 и 3 выведены из обращения.
static var _cards = {
	LILY: {"name":"Лили","portrait_x":0.55,"art":"lily","energy":4,"factions":["purple_rose","hots"],"rarity":"Легендарная",
	"quote":"Люди будут осуждать тебя, что бы ты ни делал.",
	"attack":2,"health":3,"keywords":["Изворотливость"],
	"description":"Розыгрыш: даруйте сильнейшему\nврагу Уязвимость.\nАтака: дайте мне +1|+0\nв этом раунде.",
	"triggers":{"play":[{"target":"strongest_enemy","effect":"grant","skill":"Уязвимость"}],
		"attack":[{"target":"self","effect":"round_power","amount":1}]}},
	SNOW: {"name":"Кинуть снежком","art":"snow","energy":1,"factions":["jocks"],"rarity":"Редкая",
	"quote":"Калеб прав. Нахуй ДИКов! Я не собираюсь отказываться и от этого. Я считаю, что СЕКСи должны нам и Новый год.",
	"speed":"Взрывное","targets":1,"target_side":"any","target_damage":1,"hit_style":"snowball",
	"description":"Нанесите 1 ед. урона любой цели."},
	LOW_BLOW: {"name":"Удар в пах","art":"low_blow","energy":3,"factions":["hots"],"rarity":"Эпическая",
	"quote":"Никогда больше не дерись с моими друзьями!",
	"speed":"Быстрое","targets":1,"target_side":"fighter","target_damage":2,"stun":true,"hit_style":"kick",
	"description":"Нанесите 2 ед. урона любому\nбойцу и Оглушите его."},
	TREMOLO: tremolo("Тремоло",3,3,[], "Розыгрыш: выберите путь —\nТремоло CHICK, Тремоло Neutral\nили Тремоло DIK.",{"play":{"choices":PATHS}}),
	CHICK: tremolo("Тремоло CHICK",2,4,["Стойкость"],"Поддержка: дайте Щит\nподдерживаемому союзнику.",{
		"base":TREMOLO,"triggers":{"attack":[{"target":"right","effect":"barrier"}]}}),
	NEUTRAL: tremolo("Тремоло Neutral",3,3,["Выбор противника"],"",{"base":TREMOLO}),
	DIK: tremolo("Тремоло DIK",4,2,["Быстрая атака"],"Атака: дайте мне +1|+0\nв этом раунде.",{
		"base":TREMOLO,"triggers":{"attack":[{"target":"self","effect":"round_power","amount":1}]}}),
	DEREK: {"name":"Дерек","portrait_x":0.45,"art":"derek","energy":3,"factions":["diks"],"rarity":"Эпическая",
	"quote":"Куда бы Майя ни пошла, я последую за ней",
	"attack":1,"health":3,"keywords":[],
	"description":"Поддержка: дайте союзнику\n+1|+1 до конца раунда. Майе\nвместо этого дайте Щит.\nКогда погибает союзная Майя,\nдаруйте мне +2|+1 и Стойкость.",
	"triggers":{"attack":[{"target":"right","effect":"round_stats","power_bonus":1,"health_bonus":1,"barrier_instead":MAYA}],
		"ally_death":[{"target":"self","fallen":MAYA,"effect":"grant","power":2,"health":1,"skill":"Стойкость"}]}},
	MAYA: {"name":"Майя","portrait_x":0.39,"art":"maya","energy":2,"factions":["hots"],"rarity":"Редкая",
	"quote":"Моё будущее и возможности сейчас меняются — надеюсь, в лучшую сторону.",
	"attack":2,"health":2,"keywords":[],
	"description":"Розыгрыш: вытяните Дерека\nиз колоды и восстановите\n2 ед. вашей Репутации.",
	"triggers":{"play":[{"target":"self","effect":"draw_card","card":DEREK},{"target":"self","effect":"heal","amount":2}]}},
	TOGETHER: {"name":"Вместе и навсегда","art":"always_and_ever","energy":4,"factions":["diks"],"rarity":"Эпическая",
	"quote":"Я здесь, в колледже, на самом деле ради Майи. Куда бы она ни пошла, я пойду за ней.",
	"speed":"Медленное","targets":2,"power_bonus":2,"health_bonus":2,"barrier":true,
	"description":"Дайте двум союзникам +2|+2\nи Щит до конца раунда."},
	JOSY: {"name":"Джози","art":"josy","energy":2,"factions":["hots"],"rarity":"Редкая",
	"quote":"Мы могли открыто говорить о наших отношениях и не бояться быть самими собой. Вот чего я хочу.",
	"attack":1,"health":1,"keywords":["Эзотерика"],
	"description":"Начало раунда: даруйте\nсамому слабому союзнику +1|+1.",
	"triggers":{"round_start":[{"target":"weakest_ally","effect":"grant","power":1,"health":1}]}},
	TRIAD: {"name":"Триада","art":"trouple","energy":6,"factions":["diks","hots"],"rarity":"Легендарная",
	"quote":"Я не люблю тебя сильнее, чем Джози. И не люблю тебя сильнее, чем Майю. Я люблю нас.","bold_suffix":"нас.",
	"attack":6,"health":6,"keywords":["Пробивание","Быстрая атака"],"countdown":3,
	"description":"Отсчитайте 3 раунда, и я погибаю."},
	ARIET: {"name":"Ариет","art":"ariet","energy":1,"factions":["hots"],"rarity":"Редкая",
	"quote":"Ты ведь отец моего ребенка, не так ли?",
	"attack":1,"health":1,"keywords":[],
	"description":"Призыв: выберите до 2\nвражеских бойцов и примените\nк каждому Лобковые вши.",
	"triggers":{"summon":[{"target":"chosen","count":2,"effect":"delayed_damage","card":LICE}]}},
	LICE: {"name":"Лобковые вши","art":"pubic_lice","energy":1,"factions":["hots"],"rarity":"Редкая",
	"quote":"Мандавошки, чувак. Член не чешется? Тогда ты тоже подцепил их.",
	"speed":"Медленное","targets":1,"target_side":"fighter","delay":2,"delayed_damage":2,
	"description":"Отсчитайте 2 раунда\nи нанесите 2 ед. урона\nлюбому бойцу."},
	NICK: {"name":"Ник","art":"nick","energy":3,"factions":["diks"],"rarity":"Обычная",
	"quote":"ДИКи заставили меня почувствовать, что я кто-то.",
	"attack":3,"health":2,"keywords":[],
	"description":"Когда я погибаю: создайте\nв вашей руке Выложить\nвсе секреты.",
	"triggers":{"death":[{"target":"self","effect":"create_card","card":SECRETS}]}},
	SECRETS: {"name":"Выложить все секреты","art":"nick_secrets","energy":4,"factions":["diks"],"rarity":"Эпическая",
	"quote":"И меня легко обвинить! Как будто вы все такие охуенно идеальные?",
	"speed":"Медленное","targets":0,"everyone":true,"target_damage":3,"hit_style":"shockwave",
	"description":"Нанесите 3 ед. урона\nВСЕМ бойцам на поле."},
	TOMMY: {"name":"Томми","art":"tommy","energy":5,"factions":["diks"],"rarity":"Легендарная",
	"quote":"ДИК — это звание, которое зарабатывается ценой жертв и верности.",
	"attack":3,"health":4,"keywords":["Вспыльчивость"],
	"description":"Атака: призовите в атаку\n2 карты Гости вечеринки.",
	"triggers":{"attack":[{"target":"self","effect":"summon_attackers","cards":[GUESTS,GUESTS_ALT]}]}},
	GUESTS: party_guests("party_guests_1",{"token":true}),
	GUESTS_ALT: party_guests("party_guests_2",{"base":GUESTS}),
	JAW_PUNCH: {"name":"Удар в челюсть","art":"jaw_punch","energy":3,"factions":["diks"],"rarity":"Редкая",
	"quote":"Ах ты, ублюдок!",
	"speed":"Быстрое","targets":1,"target_side":"fighter","target_damage":3,"hit_style":"kick",
	"description":"Нанесите 3 ед. урона\nлюбому бойцу."},
	WALK: {"name":"Прогулка позора","art":"walk_of_shame","energy":2,"factions":["diks"],"rarity":"Эпическая",
	"quote":"Она трахалась с ДИКом! Он кончил очень быстро! А теперь она совершает прогууулку! Какую прогулку? Прогулку позооора! Прогулку позооора!",
	"speed":"Взрывное","targets":1,"target_side":"fighter","silence":true,"hit_style":"silence",
	"description":"Наложите Безмолвие\nна выбранного бойца."},
	BEING_A_DIK: {"name":"Being A DIK","art":"being_a_dik","energy":8,"factions":["diks"],"rarity":"Легендарная",
	"quote":"Выживите вместе, как личинки, и вы оба станете ДИКами.",
	"speed":"Медленное","targets":0,"everywhere":{"faction":"diks","power":2,"health":2},"fetch":[TREMOLO,DEREK],
	"description":"Даруйте +2|+2 всем вашим ДИКам\nна поле, в руке и в колоде.\nВытяните Тремоло и Дерека."},
	JAMIE: {"name":"Джейми","portrait_x":0.36,"art":"jamie","energy":1,"factions":["diks"],"rarity":"Обычная",
	"quote":"Видишь ли, моя мама — ботаник, и в детстве я много дней проводил с ней в её саду.",
	"attack":1,"health":1,"keywords":[],
	"description":"Начало раунда: восстановите\n1 ед. вашей Репутации.",
	"triggers":{"round_start":[{"target":"self","effect":"heal","amount":1}]}},
	WATERING: {"name":"Полив","art":"watering","energy":1,"factions":["diks"],"rarity":"Обычная",
	"quote":"Если почва сухая, полей её, но не переусердствуй.",
	"speed":"Взрывное","targets":1,"health_bonus":3,
	"description":"Дайте союзнику +0|+3\nдо конца раунда."},
	LEMON: {"name":"Лимон с дерева","art":"lemon","energy":2,"factions":["diks"],"rarity":"Редкая",
	"quote":"Мне всё ещё это очень нравится, и это довольно успокаивает.",
	"speed":"Быстрое","targets":1,"power_bonus":2,"health_bonus":2,
	"description":"Дайте союзнику +2|+2\nдо конца раунда."},
	JACOB: {"name":"Джейкоб","portrait_x":0.52,"art":"jacob","energy":4,"factions":["diks"],"rarity":"Редкая",
	"quote":"Чувак... Мы прикроем тебя... но не будь идиотом.",
	"attack":3,"health":4,"keywords":["Щит"],
	"description":"Поддержка: до конца раунда\nдайте Щит союзнику,\nкоторого я поддерживаю.",
	"triggers":{"attack":[{"target":"right","effect":"barrier"}]}},
	DEFEND: {"name":"Встать на защиту","art":"jacob_defend","energy":5,"factions":["diks"],"rarity":"Обычная",
	"quote":"Доверяй своим братьям так же, как они доверяют тебе",
	"speed":"Взрывное","targets":2,"barrier":true,"swap":true,
	"description":"Поменяйте местами 2 союзников\nи дайте обоим Щит\nдо конца раунда."},
	RUSTY: {"name":"Расти","portrait_x":0.49,"art":"rusty","energy":6,"factions":["diks"],"rarity":"Легендарная",
	"quote":"Быть президентом — значит принимать важные решения.",
	"attack":2,"health":4,"keywords":[],
	"description":"Когда вы вытягиваете карту ДИК,\nснизьте её стоимость на 1,\nно не ниже 0.\nАтака: дайте другим атакующим\nДИКам +1|+0 до конца раунда.",
	"triggers":{"draw":[{"target":"card","faction":"diks","effect":"discount","amount":1}],
		"attack":[{"target":"other_attackers","faction":"diks","effect":"round_power","amount":1}]}},
	PLAN_B: {"name":"План Б","art":"plan_b","energy":2,"factions":["diks"],"rarity":"Легендарная",
	"quote":"Не нужен нам план Б. Просто поверь. Всё получится.",
	"speed":"Быстрое","targets":0,"self_damage":3,"allies":"diks","power_bonus":2,
	"description":"Нанесите 3 ед. урона своей\nРепутации и дайте всем союзным\nДИКам +2|+0 до конца раунда."},
	JOHN_BOY: {"name":"Джон Бой","art":"john_boy","energy":4,"factions":["diks"],"rarity":"Эпическая",
	"quote":"Елена тоже моя семья.",
	"attack":1,"health":4,"keywords":["Восстановление"],
	"description":"Розыгрыш: полностью восстановите\nздоровье всех союзников.\nКогда вы призываете Елену,\nдаруйте нам обоим +1|+1.",
	"triggers":{"play":[{"target":"allies","effect":"restore"}],
		"ally_summon":[{"target":"self","summoned":ELENA,"effect":"grant","power":1,"health":1},
			{"target":"summoned_ally","summoned":ELENA,"effect":"grant","power":1,"health":1}]}},
	ELENA: {"name":"Елена","portrait_x":0.48,"art":"elena","energy":3,"factions":["hots"],"rarity":"Редкая",
	"quote":"Хочешь попробовать со мной?",
	"attack":2,"health":3,"keywords":[],
	"description":"Розыгрыш: восстановите 2 ед.\nздоровья союзнику. Если это\nДжон Бой, также дайте ему\nЩит до конца раунда.",
	"triggers":{"play":[{"target":"chosen_ally","effect":"restore","amount":2,"barrier_for":JOHN_BOY}]}},
	BREAKFAST: {"name":"Завтрак","art":"breakfast","energy":3,"factions":["diks"],"rarity":"Редкая",
	"quote":"Налетайте, ребята. После всей этой тяжёлой работы мы заслужили право вот так позавтракать вместе.",
	"speed":"Медленное","targets":0,"allies":"all","restore":true,
	"description":"Полностью восстановите\nздоровье всех союзников."},
	DRAW: {"name":"Ничья!","art":"draw","energy":1,"factions":["hots"],"rarity":"Редкая",
	"quote":"Блин! Прости. Я целилась тебе в рот.",
	"speed":"Медленное","targets":1,"target_side":"any","target_damage":1,"kill_damage":1,"hit_style":"water",
	"description":"Нанесите 1 ед. урона любой цели.\nЕсли она погибнет, нанесите\n1 ед. урона вражеской Репутации."},
	LEON: {"name":"Леон","portrait_x":0.37,"art":"leon","energy":4,"factions":["diks"],"rarity":"Эпическая",
	"quote":"Дайте ему время. Однажды ты станешь одним из нас.",
	"attack":3,"health":3,"keywords":["Выбор противника"],
	"description":"Розыгрыш: вытяните Джейми\nиз колоды.\nКогда вы восстанавливаете свою\nРепутацию, дайте мне +1|+0\nдо конца раунда.",
	"triggers":{"play":[{"target":"self","effect":"draw_card","card":JAMIE}],
		"reputation_heal":[{"target":"self","effect":"round_power","amount":1}]}},
	HELP_BRO: {"name":"Выручай, бро","art":"help_bro","energy":2,"factions":["diks"],"rarity":"Обычная",
	"quote":"Да ладно тебе! Я уверен, ты сможешь!",
	"speed":"Взрывное","targets":2,"power_bonus":1,"health_bonus":1,
	"description":"Дайте двум союзникам +1|+1\nдо конца раунда."},
	COIN: tommy_coin("Монета Томми","tommy_coin","Выберите союзника и сторону\nмонеты. Угадали — дайте ему\n+3|+2 в этом раунде.\nИначе нанесите ему 2 ед. урона.",{"play":{"choices":COIN_SIDES}}),
	DEER: tommy_coin("Олень","coin_deer","Если выпадет олень, дайте\nсоюзнику +3|+2 в этом раунде.\nИначе нанесите ему 2 ед. урона.",{"base":COIN,"fell":"Выпал олень"}),
	BEE: tommy_coin("Пчела","coin_bee","Если выпадет пчела, дайте\nсоюзнику +3|+2 в этом раунде.\nИначе нанесите ему 2 ед. урона.",{"base":COIN,"fell":"Выпала пчела"}),
	SAGE: {"name":"Сейдж","portrait_x":0.36,"art":"sage","energy":7,"factions":["hots"],"rarity":"Легендарная",
	"quote":"Впервые в жизни я почувствовала, что кто-то искренне желает меня больше, чем моё тело.",
	"attack":6,"health":5,"keywords":["Ярость"],
	"description":"Когда вы разыгрываете другого\nбойца СЕКСи, даруйте мне +1|+1.\nАтака: если я атакую одна,\nдайте мне Быструю атаку\nдо конца раунда.",
	"triggers":{"ally_play":[{"target":"self","faction":"hots","effect":"grant","power":1,"health":1}],
		"attack":[{"target":"self","alone":true,"effect":"round_skill","skill":"Быстрая атака"}]}},
	BARRAGE: {"name":"Шквал ударов","art":"barrage","energy":3,"factions":["hots"],"rarity":"Эпическая",
	"quote":"Я продолжала бить. Снова и снова.",
	"speed":"Быстрое","targets":1,"target_side":"enemy","target_damage":3,"stun":true,"hit_style":"barrage",
	"description":"Нанесите 3 ед. урона выбранному\nвражескому бойцу. Если он выжил,\nоглушите его до конца раунда."},
	QUINN: {"name":"Квинн","art":"quinn","energy":4,"factions":["hots"],"rarity":"Легендарная",
	"quote":"Шах и мат.",
	"attack":2,"health":3,"keywords":["Изворотливость"],
	"description":"Начало раунда: создайте в руке\nмимолётную карту «На двоих».\nУдар по Репутации: увеличьте\nстоимость следующей карты,\nкоторую разыграет противник,\nна 2 Энергии.",
	"triggers":{"round_start":[{"target":"self","effect":"create_card","card":FOR_TWO,"fleeting":true}],
		"reputation_strike":[{"target":"self","effect":"surcharge","amount":2}]}},
	FOR_TWO: {"name":"На двоих","art":"for_two","energy":2,"factions":["hots"],"rarity":"Эпическая",
	"quote":"Всего один укол… и все наши проблемы исчезнут.",
	"speed":"Быстрое","targets":2,"target_damage":1,"power_bonus":2,"hit_style":"injection",
	"description":"Нанесите по 1 ед. урона двум\nразным союзникам. Дайте каждому\nвыжившему +2|+0 до конца раунда."},
	SARAH: {"name":"Сара","portrait_x":0.60,"art":"sarah","energy":4,"factions":["hots"],"rarity":"Эпическая",
	"quote":"Да ладно, как будто для тебя это новость.",
	"attack":2,"health":2,"keywords":["Изворотливость"],
	"description":"Призыв: создайте в руке\nкарту «Сделка». Каждый раз,\nкогда вы переманиваете врага,\nдаруйте мне +1|+1.\nУдар по Репутации: создайте\nв руке карту «Сделка».",
	"triggers":{"summon":[{"target":"self","effect":"create_card","card":DEAL}],
		"steal":[{"target":"self","effect":"grant","power":1,"health":1}],
		"reputation_strike":[{"target":"self","effect":"create_card","card":DEAL}]}},
	DEAL: deal("Сделка","Противник может взять 3 Энергии,\nчтобы вы переманили его бойца\nв этом раунде. Иначе Оглушите\nбойца и восстановите 3 Репутации.",{"offer":{"energy":3,"heal":3}}),
	ACCEPT: deal("Согласиться","Получите 3 Энергии и позвольте\nпротивнику переманить бойца\nдо конца раунда.",{"base":DEAL}),
	REFUSE: deal("Отказаться","Боец получает Оглушение,\nа противник восстанавливает\n3 ед. своей Репутации.",{"base":DEAL}),
	STANLEY: {"name":"Стэнли","portrait_x":0.56,"art":"stanley","energy":5,"factions":["purple_rose"],"rarity":"Эпическая",
	"quote":"Я буду внимательно следить за тобой, говнюк.",
	"attack":4,"health":6,"keywords":["Стойкость"],
	"description":"Когда я впервые за раунд\nблокирую врага с силой 4\nили меньше, верните его в руку\nи увеличьте стоимость\nна 2 Энергии.",
	"triggers":{"block":[{"target":"blocked_enemy","max_power":4,"once":true,"effect":"recall","surcharge":2}]}},
	STANLEY_CALL: {"name":"Стэнли!","art":"stanley_call","energy":3,"factions":["purple_rose"],"rarity":"Редкая",
	"quote":"Поздравляю, сосунок. Ты первый, кто уйдёт сегодня.",
	"speed":"Быстрое","targets":1,"blocker":true,"call":STANLEY,"health_bonus":3,
	"description":"Поменяйте местами блокирующего\nсоюзника и Стэнли со скамейки.\nЕсли Стэнли там нет, дайте\nсоюзнику +0|+3 до конца раунда."},
	CALEB: {"name":"Калеб","portrait_x":0.53,"art":"caleb","energy":6,"factions":["jocks"],"rarity":"Эпическая",
	"quote":"Хочешь подраться?! Так давай же, сука!",
	"attack":6,"health":7,"keywords":["Устрашение","Таран"],"last_stand":true,
	"description":"Когда я впервые должен погибнуть\nот урона, я выживаю\nс 1 ед. здоровья."},
	WHO_FIRST: {"name":"Кто хочет первым?","art":"who_first","energy":3,"factions":["jocks"],"rarity":"Редкая",
	"quote":"Похоже, у них объявился один крутой парень.",
	"speed":"Медленное","targets":2,"require_all":true,"duel":{"power":2,"health":0},
	"description":"Союзник и враг наносят друг другу\nудар. Если выжил только союзник,\nдайте ему +2|+0 до конца раунда."}
}

# Два варианта отличаются только иллюстрацией.
static func party_guests(art,extra):
	return {"name":"Гости вечеринки","art":art,"energy":1,"factions":["diks"],"rarity":"Обычная",
		"quote":"ДИКи! ДИКи! ДИКи! ДИКи!",
		"attack":1,"health":1,"keywords":["Эфемерность"],"description":""}.merged(extra)

static func tremolo(title,power,life,skills,description,extra):
	return {"name":title,"art":"tremolo","energy":3,"factions":["diks"],"rarity":"Легендарная",
		"quote":"Если пойдёшь за своим сердцем… окажешься именно там, где должен быть",
		"attack":power,"health":life,"keywords":skills,"description":description}.merged(extra)

# Карта и обе стороны монеты. Исход броска добавляет к заклинанию поля win или lose.
static func tommy_coin(title,art,description,extra):
	return {"name":title,"art":art,"energy":2,"factions":["diks"],"rarity":"Легендарная",
		"quote":"Пчела или олень?","speed":"Медленное","targets":1,
		"coin":{"win":{"power_bonus":3,"health_bonus":2},"lose":{"target_damage":2}},
		"description":description}.merged(extra)

# «Сделка» и оба ответа на неё. Ответ выбирает противник, поэтому описания ответов обращены к нему.
static func deal(title,description,extra):
	return {"name":title,"art":"deal","energy":3,"factions":["hots"],"rarity":"Эпическая",
		"quote":"У меня есть кое-что на примете, да. Если тебе интересно, я могу показать тебе.",
		"speed":"Медленное","targets":1,"target_side":"enemy","description":description}.merged(extra)

static func base_id(id):
	return lookup(id).get("base",id)

# Формы, стороны монеты, ответы на «Сделку» и призываемые бойцы (token) появляются только в матче и в просмотре связанных карт.
static func collectible(id):
	return base_id(id)==id and !lookup(id).get("token",false)

static func collection_ids():
	return _cards.keys().filter(collectible)

static func valid_factions(data):
	return Factions.valid(data.factions,2 if data.has("attack") else 1)

static func deck_matches_factions(deck,chosen):
	if !Factions.valid(chosen): return false
	for id in deck:
		if !_cards.has(id): return false
		var data=lookup(id)
		if !collectible(id) or !valid_factions(data) or !Factions.matches(data.factions,chosen): return false
	return true

static func lookup(kind):
	return _cards[kind]

# Тексты карты на языке игрока. Сами данные каталога остаются русскими.
static func title(data):
	return Lang.t(data.name)

static func description(data):
	return Lang.t(data.get("description",""))

static func quote(data):
	return Lang.t(data.quote)

# Данные карты вне поля с учётом сниженной или повышенной стоимости. Запись каталога не меняется.
static func priced(data,grants):
	var discount=0
	for grant in grants: discount+=grant.get("discount",0)
	return data.merged({"energy":data.energy-discount},true) if discount else data
