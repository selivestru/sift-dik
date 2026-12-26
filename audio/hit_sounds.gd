extends Node

# Звуки ударов: в бою по бойцу, по Репутации и сразу по обоим при Пробивании, попадание снежка, удар в пах, волна по полю, усиление от «Being A DIK», гибель эфемерного бойца и бойца с истёкшим Отсчётом. Узел принадлежит полю и встаёт на паузу вместе с ним.
signal played(kind)

const UNIT=preload("res://audio/sfx/unit.wav")
const NEXUS=preload("res://audio/sfx/nexus.wav")
const OVERWHELM=preload("res://audio/sfx/overwhelm.wav")
const SNOW=preload("res://audio/sfx/snow.wav")
const LOW_BLOW=preload("res://audio/sfx/low_blow.wav")
const SHOCKWAVE=preload("res://audio/sfx/shockwave.wav")
const BEING_A_DIK=preload("res://audio/sfx/being_a_dik.wav")
const EPHEMERAL_DEATH=preload("res://audio/sfx/ephemeral_death.wav")
const STREAMS={"unit":UNIT,"nexus":NEXUS,"overwhelm":OVERWHELM,"snow":SNOW,"low_blow":LOW_BLOW,"shockwave":SHOCKWAVE,"being_a_dik":BEING_A_DIK,"ephemeral_death":EPHEMERAL_DEATH}
# Эти записи тише остальных. Пики файлов 0,45 и 0,38, у being_a_dik 0,41, поэтому усиление не даёт искажений.
const GAIN={"shockwave":1.8,"being_a_dik":1.8,"ephemeral_death":2.2}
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

func play(kind):
	played.emit(kind)
	# Без окна звук не нужен: звучащий поток при выходе из теста считается утечкой.
	if DisplayServer.get_name()!="headless": players[kind].play()
