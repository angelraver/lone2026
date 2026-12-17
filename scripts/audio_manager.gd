extends Node

@onready var start: AudioStreamPlayer = $Start
@onready var shoot1: AudioStreamPlayer = $Shoot1
@onready var shoot2: AudioStreamPlayer = $Shoot2
@onready var explosion1: AudioStreamPlayer = $Explosion1
@onready var explosion2: AudioStreamPlayer = $Explosion2
@onready var explosion3: AudioStreamPlayer = $Explosion3

var music_enabled: bool = true
var sfx_enabled: bool = true

const SFX_VOLUME_DB: float = linear_to_db(1.0)
const MUSIC_VOLUME_DB: float = linear_to_db(0.7)

var bgm_player: AudioStreamPlayer
var _theme_cache: Dictionary = {}
var _current_music_name: String = ""

func _ready() -> void:
	bgm_player = AudioStreamPlayer.new()
	bgm_player.volume_db = MUSIC_VOLUME_DB
	bgm_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(bgm_player)
	bgm_player.finished.connect(_on_bgm_finished)

	music_enabled = save_manager.obtener_opcion_audio("music_enabled", true)
	sfx_enabled = save_manager.obtener_opcion_audio("sfx_enabled", true)

	for p in [start, shoot1, shoot2, explosion1, explosion2, explosion3]:
		if p:
			p.volume_db = SFX_VOLUME_DB

func set_music_enabled(enabled: bool) -> void:
	music_enabled = enabled
	save_manager.guardar_opcion_audio("music_enabled", enabled)
	if bgm_player == null or bgm_player.stream == null:
		return
	if enabled:
		bgm_player.stream_paused = false
		if not bgm_player.playing:
			bgm_player.play()
	else:
		bgm_player.stream_paused = true

func set_sfx_enabled(enabled: bool) -> void:
	sfx_enabled = enabled
	save_manager.guardar_opcion_audio("sfx_enabled", enabled)

func play_level_music(music_name: String) -> void:
	var name := music_name.strip_edges()
	_current_music_name = name
	if name == "":
		stop_bgm()
		return
	var stream := _get_theme(name)
	if stream == null:
		stop_bgm()
		return
	_play_bgm_stream(stream)

func stop_bgm() -> void:
	_current_music_name = ""
	if bgm_player:
		bgm_player.stop()
		bgm_player.stream = null

func _get_theme(theme_name: String) -> AudioStream:
	if _theme_cache.has(theme_name):
		return _theme_cache[theme_name] as AudioStream
	var path := "res://assets/sounds/themes/%s.ogg" % theme_name
	if not ResourceLoader.exists(path):
		push_warning("AudioManager: missing theme '%s'" % path)
		return null
	var stream := load(path) as AudioStream
	if stream != null:
		_theme_cache[theme_name] = stream
	return stream

func _play_bgm_stream(stream: AudioStream) -> void:
	if bgm_player == null or stream == null:
		return
	if bgm_player.stream != stream:
		bgm_player.stream = stream
		bgm_player.stream_paused = false
		if music_enabled:
			bgm_player.play()
		return
	if music_enabled:
		bgm_player.stream_paused = false
		if not bgm_player.playing:
			bgm_player.play()
	else:
		bgm_player.stream_paused = true

func _on_bgm_finished() -> void:
	if bgm_player == null or bgm_player.stream == null:
		return
	if music_enabled:
		bgm_player.play()

func play_start() -> void:
	if sfx_enabled and start:
		start.play()

func play_shoot() -> void:
	if sfx_enabled and shoot1:
		shoot1.play()

func play_explosion1() -> void:
	if sfx_enabled and explosion1:
		explosion1.play()

func play_explosion2() -> void:
	if sfx_enabled and explosion2:
		explosion2.play()

func play_explosion3() -> void:
	if sfx_enabled and explosion3:
		explosion3.play()
