## Opens each screen and saves a screenshot to user://shots (or the folder given after --).
## Run: godot --path . --rendering-driver opengl3 -s tests/screenshots.gd -- <out dir>
extends SceneTree

var out := "user://shots"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func _shot(name: String) -> void:
	for i in 20:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("shot ", name)


func _run() -> void:
	root.size = Vector2i(1600, 900)
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _shot("1_menu")
	main.mode = "ai"
	main.start_select(0)
	await _shot("2_select")
	main.picks = ["goku", "toga"]
	main.start_battle()
	await _shot("3_battle")
	var b = main.screen
	for t in 40:
		if b.has_method("debug_auto_step"):
			b.debug_auto_step()
		for i in 30:
			await process_frame
	await _shot("4_battle_later")
	quit()
