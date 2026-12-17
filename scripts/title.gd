extends Node2D

const C = preload("res://scripts/config.gd")
const SpriteAnim = preload("res://scripts/sprite_anim.gd")
const UIStyles = preload("res://scripts/ui_styles.gd")

const MAIN_SCENE := "res://scenes/main.tscn"

@onready var playfield_node: Node2D = $Background/Playfield
@onready var stars_node = $Background/Playfield/Stars
@onready var game_name: AnimatedSprite2D = $HUD/GameName
@onready var start_button: Button = $HUD/StartButton
@onready var options_button: Button = $HUD/OptionsButton
@onready var copyr: Label = $HUD/Copyr
@onready var options_panel: Panel = $HUD/OptionsPanel
@onready var options_title: Label = $HUD/OptionsPanel/VBox/Title
@onready var music_button: Button = $HUD/OptionsPanel/VBox/MusicButton
@onready var fx_button: Button = $HUD/OptionsPanel/VBox/FxButton
@onready var back_button: Button = $HUD/OptionsPanel/VBox/BackButton

var audio: Node
var font_arcade: Font
var sf_title: SpriteFrames
var options_open: bool = false
var main_items: Array = []
var options_items: Array = []
var main_index: int = 0
var options_index: int = 0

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

	UIStyles.label(copyr, 15, font_arcade)
	UIStyles.label(options_title, 20, font_arcade)
	UIStyles.menu_button(start_button, 25, font_arcade)
	UIStyles.menu_button(options_button, 25, font_arcade)
	UIStyles.menu_button(music_button, 18, font_arcade)
	UIStyles.menu_button(fx_button, 18, font_arcade)
	UIStyles.menu_button(back_button, 18, font_arcade)

	copyr.text = "lone"
	copyr.position = Vector2(C.PLAY_X, C.PLAY_H - (C.PLAY_H / 10.0))
	copyr.size = Vector2(C.PLAY_W, 20)
	copyr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	copyr.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	var menu_y := C.PLAY_H / 2.0
	start_button.position = Vector2(C.PLAY_X, menu_y - 40.0)
	start_button.size = Vector2(C.PLAY_W, 40.0)
	options_button.position = Vector2(C.PLAY_X, menu_y + 20.0)
	options_button.size = Vector2(C.PLAY_W, 40.0)

	stars_node.setup(load("res://assets/images/star.png"))
	stars_node.reset()

	_build_menus()
	start_button.pressed.connect(_start_game)
	options_button.pressed.connect(_open_options)
	music_button.pressed.connect(_toggle_music)
	fx_button.pressed.connect(_toggle_fx)
	back_button.pressed.connect(_close_options)
	_close_options()
	if audio:
		audio.stop_bgm()

func _process(delta: float) -> void:
	stars_node.step_motion(delta, true)

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("move_up"):
		_move_cursor(-1)
		_consume_input()
		return
	if event.is_action_pressed("move_down"):
		_move_cursor(1)
		_consume_input()
		return
	if event.is_action_pressed("start_pause") or event.is_action_pressed("shoot"):
		_activate_selected()
		_consume_input()

func _consume_input() -> void:
	var viewport := get_viewport()
	if viewport:
		viewport.set_input_as_handled()

func _build_menus() -> void:
	main_items = [
		{"button": start_button, "key": "start", "action": _start_game},
		{"button": options_button, "key": "options", "action": _open_options},
	]
	options_items = [
		{"button": music_button, "key": "music", "action": _toggle_music},
		{"button": fx_button, "key": "fx", "action": _toggle_fx},
		{"button": back_button, "key": "back", "action": _close_options},
	]

func _active_items() -> Array:
	return options_items if options_open else main_items

func _move_cursor(dir: int) -> void:
	if options_open:
		options_index = wrapi(options_index + dir, 0, options_items.size())
	else:
		main_index = wrapi(main_index + dir, 0, main_items.size())
	_refresh_menu()

func _activate_selected() -> void:
	var items := _active_items()
	if items.is_empty():
		return
	var index := options_index if options_open else main_index
	var item: Dictionary = items[index]
	var action: Callable = item.get("action", Callable())
	if action.is_valid():
		action.call()

func _refresh_menu() -> void:
	start_button.visible = not options_open
	options_button.visible = not options_open
	options_panel.visible = options_open
	for i in range(main_items.size()):
		var item: Dictionary = main_items[i]
		var btn: Button = item.get("button")
		btn.text = _item_text(item, i == main_index)
	for i in range(options_items.size()):
		var item: Dictionary = options_items[i]
		var btn: Button = item.get("button")
		btn.text = _item_text(item, i == options_index)

func _item_text(item: Dictionary, selected: bool) -> String:
	var key := String(item.get("key", ""))
	var value := ""
	if key == "music":
		value = _on_off(_music_on())
	elif key == "fx":
		value = _on_off(_sfx_on())
	var caption := key if value == "" else "%s: %s" % [key, value]
	return "> %s <" % caption if selected else "  %s  " % caption

func _on_off(on: bool) -> String:
	return "on" if on else "off"

func _music_on() -> bool:
	return audio.music_enabled if audio else true

func _sfx_on() -> bool:
	return audio.sfx_enabled if audio else true

func _start_game() -> void:
	var tree := get_tree()
	if tree:
		tree.change_scene_to_file(MAIN_SCENE)

func _open_options() -> void:
	options_open = true
	options_index = 0
	_refresh_menu()

func _toggle_music() -> void:
	if audio:
		audio.set_music_enabled(not audio.music_enabled)
	_refresh_menu()

func _toggle_fx() -> void:
	if audio:
		audio.set_sfx_enabled(not audio.sfx_enabled)
	_refresh_menu()

func _close_options() -> void:
	options_open = false
	options_index = 0
	_refresh_menu()
