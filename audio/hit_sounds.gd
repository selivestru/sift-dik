extends Node

# Звуки ударов: в бою по бойцу и по Репутации, попадание снежка и удар в пах. Узел принадлежит полю и встаёт на паузу вместе с ним.
signal played(kind)

const UNIT=preload("res://audio/sfx/unit.wav")
const NEXUS=preload("res://audio/sfx/nexus.wav")
const SNOW=preload("res://audio/sfx/snow.wav")
const LOW_BLOW=preload("res://audio/sfx/low_blow.wav")
const STREAMS={"unit":UNIT,"nexus":NEXUS,"snow":SNOW,"low_blow":LOW_BLOW}
# Удары идут чаще, чем затухает звук, поэтому новый не обрывает предыдущий.
const VOICES=4

var players={}
var volume=1.0:
	set(value):
		volume=clampf(value,0,1)
		for player in players.values(): player.volume_linear=volume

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
