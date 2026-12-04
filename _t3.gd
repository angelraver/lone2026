extends Node
func _ready():
	var scene = load("res://scenes/main.tscn").instantiate()
	add_child(scene)
	await get_tree().process_frame
	scene._handle_enter(); scene._on_tick()
	scene.global_time = 3.0; scene.mark_time = 0.0; scene._on_tick()
	# force game over
	scene.lives = 0
	scene.mark_time = 0.0
	scene.global_time = 10.0
	scene._on_tick()
	print("after death", scene.screen_name, scene.game_over, "mark", scene.mark_time)
	scene.global_time = 15.0
	scene._on_tick()
	print("after wait", scene.screen_name)
	get_tree().quit()
