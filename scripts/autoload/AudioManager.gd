extends Node

var _bgm_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _current_bgm: String = ""
var _cache: Dictionary = {}


func _ready() -> void:
	if AudioServer.get_driver_name() == "Dummy":
		return
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.volume_db = -10.0
	add_child(_bgm_player)
	for i in range(6):
		var p := AudioStreamPlayer.new()
		p.volume_db = -5.0
		add_child(p)
		_sfx_players.append(p)


func _load_wav(name: String, loop: bool) -> AudioStream:
	var key := "%s_%s" % [name, str(loop)]
	if _cache.has(key):
		return _cache[key]
	var path := "res://assets/audio/%s.wav" % name
	if not ResourceLoader.exists(path):
		return null
	var stream := load(path)
	if stream is AudioStreamWAV and loop:
		var dup: AudioStreamWAV = stream.duplicate()
		dup.loop_mode = AudioStreamWAV.LOOP_FORWARD
		dup.loop_end = dup.data.size() / 2
		_cache[key] = dup
		return dup
	_cache[key] = stream
	return stream


func play_bgm(bgm_name: String) -> void:
	if _bgm_player == null or bgm_name == _current_bgm:
		return
	_current_bgm = bgm_name
	var stream := _load_wav(bgm_name, true)
	if stream != null:
		_bgm_player.stream = stream
		_bgm_player.play()


func play_sfx(sfx_name: String) -> void:
	if _sfx_players.is_empty():
		return
	var stream := _load_wav(sfx_name, false)
	if stream == null:
		return
	for p in _sfx_players:
		if not p.playing:
			p.stream = stream
			p.play()
			return
	_sfx_players[0].stream = stream
	_sfx_players[0].play()
