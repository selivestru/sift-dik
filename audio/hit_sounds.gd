extends Node

# Звуки поля. Карты: взятие из руки, розыгрыш бойца и заклинания, приземление бойца, добор из колоды у игрока и соперника, захват бойца, пополнение резерва Эзотерикой, щелчок уменьшающегося Отсчёта и смены цены вытянутой карты. Удары: в бою по бойцу, по Репутации и сразу по обоим при Пробивании, попадание снежка, удар в пах, волна по полю, усиление от «Being A DIK», гибель эфемерного бойца и бойца с истёкшим Отсчётом, раскол заклинания без цели, жетон восстановления Репутации, сердце лечения бойца, выстрел и рикошет «Ничьей!», усиление и снятие характеристик бойца, бросок «Монеты Томми», серия «Шквала ударов» и укол «На двоих», получение Стойкости и удар по ней, взрыв Ярости. Узел принадлежит полю и встаёт на паузу вместе с ним.
signal played(kind)

const UNIT=preload("res://audio/sfx/unit.wav")
const NEXUS=preload("res://audio/sfx/nexus.wav")
const OVERWHELM=preload("res://audio/sfx/overwhelm.wav")
const SNOW=preload("res://audio/sfx/snow.wav")
const LOW_BLOW=preload("res://audio/sfx/low_blow.wav")
const SHOCKWAVE=preload("res://audio/sfx/shockwave.wav")
const BEING_A_DIK=preload("res://audio/sfx/being_a_dik.wav")
const EPHEMERAL_DEATH=preload("res://audio/sfx/ephemeral_death.wav")
const DRAW_PLAYER=preload("res://audio/sfx/draw_player.wav")
const DRAW_OPPONENT=preload("res://audio/sfx/draw_opponent.wav")
const CARD_GRAB=preload("res://audio/sfx/card_grab.wav")
const ATTUNE=preload("res://audio/sfx/attune.wav")
const COUNTDOWN=preload("res://audio/sfx/countdown.wav")
const SPELL_FIZZLE=preload("res://audio/sfx/spell_fizzle.wav")
const REPUTATION=preload("res://audio/sfx/reputation_coin.wav")
const HEAL=preload("res://audio/sfx/unit_heal.wav")
const WATER_SHOT=preload("res://audio/sfx/water_shot.wav")
const WATER_RICOCHET=preload("res://audio/sfx/water_ricochet.wav")
const COIN_TOSS=preload("res://audio/sfx/coin_toss.wav")
const PRICK=preload("res://audio/sfx/prick.wav")
const FLURRY=preload("res://audio/sfx/flurry.wav")
const BUFF=preload("res://audio/sfx/buff.wav")
const FURY=preload("res://audio/sfx/fury.wav")
const RAM=preload("res://audio/sfx/ram.wav")
const DEBUFF=preload("res://audio/sfx/debuff.wav")
const TOUGHNESS_GAIN=preload("res://audio/sfx/toughness_gain.wav")
const TOUGHNESS_BLOCK=preload("res://audio/sfx/toughness_block.wav")
const HAND_GRAB=preload("res://audio/sfx/hand_grab.wav")
const CARD_PLAY=preload("res://audio/sfx/card_play.wav")
const SPELL_PLAY=preload("res://audio/sfx/spell_play.wav")
const UNIT_LAND=preload("res://audio/sfx/unit_land.wav")
const STREAMS={"unit":UNIT,"nexus":NEXUS,"overwhelm":OVERWHELM,"snow":SNOW,"low_blow":LOW_BLOW,"shockwave":SHOCKWAVE,"being_a_dik":BEING_A_DIK,"ephemeral_death":EPHEMERAL_DEATH,
	"draw_player":DRAW_PLAYER,"draw_opponent":DRAW_OPPONENT,"card_grab":CARD_GRAB,"attune":ATTUNE,"countdown":COUNTDOWN,"spell_fizzle":SPELL_FIZZLE,"reputation":REPUTATION,"heal":HEAL,
	"water_shot":WATER_SHOT,"water_ricochet":WATER_RICOCHET,"coin_toss":COIN_TOSS,"prick":PRICK,"flurry":FLURRY,"buff":BUFF,"debuff":DEBUFF,"fury":FURY,"ram":RAM,
	"toughness_gain":TOUGHNESS_GAIN,"toughness_block":TOUGHNESS_BLOCK,
	"hand_grab":HAND_GRAB,"card_play":CARD_PLAY,"spell_play":SPELL_PLAY,"unit_land":UNIT_LAND}
# Эти записи тише остальных. Пики файлов 0,45 и 0,38, у being_a_dik 0,41, у добора 0,17 и 0,06, у захвата 0,43, у Эзотерики 0,24, у раскола заклинания 0,50, поэтому усиление не даёт искажений. Щелчок Отсчёта слышен каждый раунд, поэтому приглушён. У усиления пик 0,79, его приглушаем, снятие с пиком 0,41 чуть поднимаем. Ярость с пиком 0,80 приглушена: она звучит поверх удара. Получение Стойкости приглушено, а отклик на удар громче: его не должен перекрывать сам удар.
const GAIN={"shockwave":1.8,"being_a_dik":1.8,"ephemeral_death":2.2,"draw_player":3.0,"draw_opponent":8.0,"card_grab":1.5,"attune":2.6,"countdown":.6,"spell_fizzle":1.6,"buff":.75,"debuff":1.1,"fury":.7,"toughness_gain":.6,"toughness_block":.9}
# Удары идут чаще, чем затухает звук, поэтому новый не обрывает предыдущий.
const VOICES=4

var players={}
var volume=1.0:
	set(value):
		volume=clampf(value,0,1)
		for kind in players: players[kind].volume_linear=volume*GAIN.get(kind,1.0)

func _init():
	for kind in STREAMS:
		var player=AudioStreamPlayer.new()
		player.stream=STREAMS[kind]
		player.max_polyphony=VOICES
		players[kind]=player
		add_child(player)

# Карта начала вылетать из колоды. Вызывается отдельно для каждой карты.
func draw_card(side):
	play("draw_opponent" if side else "draw_player")

func play(kind):
	played.emit(kind)
	# Без окна звук не нужен: звучащий поток при выходе из теста считается утечкой.
	if DisplayServer.get_name()!="headless": players[kind].play()
