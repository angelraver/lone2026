extends Node2D

const C = preload("res://scripts/config.gd")
const SpriteAnim = preload("res://scripts/sprite_anim.gd")
const UIStyles = preload("res://scripts/ui_styles.gd")

const MAIN_SCENE := "res://scenes/main.tscn"

@onready var playfield_node: Node2D = $Background/Playfield
@onready var stars_node = $Background/Playfield/Stars
@onready var game_name: AnimatedSprite2D = $HUD/GameName
@onready var press_enter: Label = $HUD/PressEnter
@onready var copyr: Label = $HUD/Copyr
@onready var options_button: Button = $HUD/OptionsButton
@onready var options_panel: Panel = $HUD/OptionsPanel
@onready var music_button: Button = $HUD/OptionsPanel/VBox/MusicButton
@onready var fx_button: Button = $HUD/OptionsPanel/VBox/FxButton
@onready var back_button: Button = $HUD/OptionsPanel/VBox/BackButton

var audio: Node
var font_arcade: Font
var sf_title: SpriteFrames
var options_open: bool = false

func _ready() -> void:
	randomize()
	audio = get_node_or_null("/root/audio_manager")
	font_arcade = load("res://assets/fonts/arcadeClassic.ttf")
	sf_title = SpriteAnim.frames(load("res://assets/images/gamename.png"), 3)

	playfield_node.position = Vector2(C.PLAY_X, C.PLAY_Y)
	var left_panel := get_node_or_null("SidePanels/LeftPanel") as ColorRect
	var right_panel := get_node_or_null("SidePanels/RightPanel") as ColorRect
	if left_panel:
		left_panel.position = Vector2.ZERO
		left_panel.size = Vector2(C.PLAY_X, C.VIEW_H)
	if right_panel:
		right_panel.position = Vector2(C.PLAY_X + C.PLAY_W, 0)
		right_panel.size = Vector2(C.VIEW_W - (C.PLAY_X + C.PLAY_W), C.VIEW_H)

	game_name.sprite_frames = sf_title
	game_name.centered = false
	game_name.position = Vector2(C.PLAY_X + (C.PLAY_W / 2.0) - 150, C.PLAY_H / 4.0)
	game_name.play(&"move")

	UIStyles.label(press_enter, 25, font_arcade)
	UIStyles.label(copyr, 15, font_arcade)
	UIStyles.label(options_button, 15, font_arcade)
	UIStyles.label(music_button, 15, font_arcade)
	UIStyles.label(fx_button, 15, font_arcade)
	UIStyles.label(back_button, 15, font_arcade)
	press_enter.text = "PRESS ENTER"
	press_enter.position = Vector2(0, C.PLAY_H / 2.0)
	press_enter.size = Vector2(C.PLAY_W, 30)
	copyr.text = "lone"
	copyr.position = Vector2(0, C.PLAY_H - (C.PLAY_H / 10.0))
	copyr.size = Vector2(C.PLAY_W, 20)
	for l in [press_enter, copyr]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	stars_node.setup(load("res://assets/images/star.png"))
	stars_node.reset()
	options_button.pressed.connect(_on_options_button_pressed)
	music_button.pressed.connect(_on_music_button_pressed)
	fx_button.pressed.connect(_on_fx_button_pressed)
	back_button.pressed.connect(_on_back_button_pressed)
	_close_options()
	if audio:
		audio.stop_bgm()

func _process(delta: float) -> void:
	stars_node.step_motion(delta, true)

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("start_pause") and not options_open:
		get_tree().change_scene_to_file(MAIN_SCENE)

func _on_options_button_pressed() -> void:
	options_open = not options_open
	options_panel.visible = options_open
	_refresh_options_ui()

func _on_music_button_pressed() -> void:
	if audio:
		audio.set_music_enabled(not audio.music_enabled)
	_refresh_options_ui()

func _on_fx_button_pressed() -> void:
	if audio:
		audio.set_sfx_enabled(not audio.sfx_enabled)
	_refresh_options_ui()

func _on_back_button_pressed() -> void:
	_close_options()

func _close_options() -> void:
	options_open = false
	options_panel.visible = false
	_refresh_options_ui()

func _refresh_options_ui() -> void:
	var music_on := true
	var sfx_on := true
	if audio:
		music_on = audio.music_enabled
		sfx_on = audio.sfx_enabled
	music_button.text = "MUSIC: ON" if music_on else "MUSIC: OFF"
	fx_button.text = "FX: ON" if sfx_on else "FX: OFF"
