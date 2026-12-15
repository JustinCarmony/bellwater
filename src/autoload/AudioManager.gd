extends Node
## AudioManager — SoundFont .ogg music player (duplicates streams before changing .loop) + SFX pool.

var _bgm_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _current_track: String = ""
const SFX_POOL_SIZE: int = 8


func _ready() -> void:
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "BGMPlayer"
	add_child(_bgm_player)

	for i in range(SFX_POOL_SIZE):
		var sp := AudioStreamPlayer.new()
		sp.name = "SFXPlayer_%d" % i
		add_child(sp)
		_sfx_players.append(sp)
	apply_volumes()


func apply_volumes() -> void:
	var m_vol := clampf(float(GameState.settings.get("music_volume", 0.85)), 0.0, 1.0)
	var s_vol := clampf(float(GameState.settings.get("sfx_volume", 0.90)), 0.0, 1.0)
	if _bgm_player:
		_bgm_player.volume_db = linear_to_db(maxf(0.0001, m_vol))
	for sp in _sfx_players:
		sp.volume_db = linear_to_db(maxf(0.0001, s_vol))


func play_music(track_id: String, should_loop: bool = true) -> void:
	if track_id == "" or (track_id == _current_track and _bgm_player.playing):
		return
	var path := "res://assets/audio/music/%s.ogg" % track_id
	if not ResourceLoader.exists(path):
		return
	var loaded := ResourceLoader.load(path)
	if loaded == null:
		return
	# Duplicate cached OGG resource before toggling .loop so cached streams are never mutated!
	var stream: AudioStream = loaded
	if stream is AudioStreamOggVorbis:
		var ogg := stream as AudioStreamOggVorbis
		if ogg.loop != should_loop:
			var dup := ogg.duplicate() as AudioStreamOggVorbis
			dup.loop = should_loop
			stream = dup
	_current_track = track_id
	_bgm_player.stream = stream
	apply_volumes()
	if DisplayServer.get_name() != "headless":
		_bgm_player.play()


func stop_music() -> void:
	_current_track = ""
	if _bgm_player:
		_bgm_player.stop()


func play_sfx(sfx_id: String) -> void:
	if sfx_id == "" or DisplayServer.get_name() == "headless":
		return
	var path := "res://assets/audio/sfx/%s.ogg" % sfx_id
	if not ResourceLoader.exists(path):
		return
	var loaded := ResourceLoader.load(path) as AudioStream
	if loaded == null:
		return
	for sp in _sfx_players:
		if not sp.playing:
			sp.stream = loaded
			sp.play()
			return
	_sfx_players[0].stream = loaded
	_sfx_players[0].play()


func get_current_track() -> String:
	return _current_track
