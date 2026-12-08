extends Node
## Sound effects, music and haptics.

const NAMES := ["plop", "click", "erase", "thud", "tap", "star", "win", "fail", "unlock", "coin", "pop", "whoosh", "chest", "levelup"]
var _streams := {}
var _players: Array = []
var _next := 0
var _music: AudioStreamPlayer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for nm in NAMES:
		_streams[nm] = load("res://assets/audio/%s.wav" % nm)
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	var song = load("res://assets/audio/music.ogg")
	if song != null:
		song.loop = true
		_music.stream = song
	_music.volume_db = -15.0
	add_child(_music)

func play(nm: String, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	if not Save.flag("sound") or not _streams.has(nm):
		return
	var p: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[nm]
	p.pitch_scale = pitch
	p.volume_db = volume_db
	p.play()

func refresh_music() -> void:
	if _music.stream == null:
		return
	if Save.flag("music"):
		if not _music.playing:
			_music.play()
	else:
		_music.stop()

func buzz(ms: int) -> void:
	if Save.flag("haptics") and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)

func _notification(what: int) -> void:
	if _music == null:
		return
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_music.stream_paused = true
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_music.stream_paused = false
