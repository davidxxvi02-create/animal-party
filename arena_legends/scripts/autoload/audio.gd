extends Node
## Efectos de sonido (pool de reproductores) y música con fundido.

const SFX := [
	"swing_light", "swing_heavy", "hit_light", "hit_heavy", "sword_clang", "gunshot",
	"magic_cast", "magic_hit", "jump", "double_jump", "land", "dodge", "ko",
	"ui_move", "ui_confirm", "ui_back", "countdown", "go", "victory",
]
const MENU_MUSIC := preload("res://assets/music/menu.ogg")
const BATTLE_MUSIC := preload("res://assets/music/battle.ogg")

var sfx_volume := 1.0
var music_volume := 0.55

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _music: AudioStreamPlayer
var _music_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in SFX:
		_streams[StringName(n)] = load("res://assets/sfx/%s.wav" % n)
	for i in 14:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	add_child(_music)


func play(sfx: StringName, volume_db := 0.0, pitch_var := 0.07) -> void:
	var s: AudioStream = _streams.get(sfx)
	if s == null:
		return
	var p: AudioStreamPlayer = null
	for i in _players.size():
		var cand := _players[(_next + i) % _players.size()]
		if not cand.playing:
			p = cand
			break
	if p == null:
		p = _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = s
	p.volume_db = volume_db + linear_to_db(maxf(sfx_volume, 0.001))
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.play()


func play_music(stream: AudioStream) -> void:
	if stream == null:
		return
	if _music.stream == stream and _music.playing:
		return
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	if _music_tween:
		_music_tween.kill()
	_music.stream = stream
	_music.volume_db = -40.0
	_music.play()
	_music_tween = create_tween()
	_music_tween.tween_property(_music, "volume_db", linear_to_db(maxf(music_volume, 0.001)), 0.8)


func stop_music(fade := 0.6) -> void:
	if _music_tween:
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.tween_property(_music, "volume_db", -40.0, fade)
	_music_tween.tween_callback(_music.stop)
