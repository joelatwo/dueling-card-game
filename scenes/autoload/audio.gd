extends Node
## Autoload "Audio": background music and sound effects.

const SFX := {
	"win": "res://assets/slash.ogg",
	"lose": "res://assets/enemy_attack.ogg",
	"tie": "res://assets/block.ogg",
	"ability": "res://assets/axe.ogg",
	"click": "res://assets/enemy_block.ogg",
}

var music: AudioStreamPlayer
var _players := []
var music_on := true
var sfx_on := true


func _ready() -> void:
	music = AudioStreamPlayer.new()
	var stream = load("res://assets/8_bit_iced_village_lofi.mp3")
	if stream is AudioStreamMP3:
		stream.loop = true
	music.stream = stream
	music.volume_db = -14.0
	add_child(music)
	for i in 4:
		var p := AudioStreamPlayer.new()
		p.volume_db = -6.0
		add_child(p)
		_players.append(p)
	if not Game.autopilot:
		music.play()


func play(name: String) -> void:
	if not sfx_on or not SFX.has(name):
		return
	for p in _players:
		if not p.playing:
			p.stream = load(SFX[name])
			p.play()
			return


func click() -> void:
	play("click")


func toggle_music() -> void:
	music_on = not music_on
	if music_on:
		music.play()
	else:
		music.stop()
