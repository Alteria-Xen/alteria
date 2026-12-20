## Opens each screen and saves screenshots (also mid-animation) to the folder given after --.
## Run: godot --path . --rendering-driver opengl3 -s tests/screenshots.gd -- <out dir>
extends SceneTree

var out := "user://shots"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func _shot(name: String, frames := 20) -> void:
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("shot ", name)


func _wait(s: float) -> void:
	await create_timer(s).timeout


func _run() -> void:
	Rules.solver_iters = 200
	root.size = Vector2i(1600, 900)
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _shot("1_menu", 60)
	main.mode = "pvp"
	main.start_select(0)
	await process_frame
	main.screen._select("toga", 1)
	await _shot("2_select")
	main.picks = ["destroyah", "khion"]
	main.start_battle()
	await _shot("3_battle")
	var b = main.screen
	b.lock_move(0, "S")
	b.lock_move(1, "R")
	await _wait(0.5)
	await _shot("4_reveal_mid", 1)
	await _wait(0.6)
	await _shot("5_reveal_hit", 1)
	await _wait(1.5)
	await _shot("6_reveal_done", 1)
	D20Roll.play(b, {"who": b.g.b, "roll": 14, "need": 11, "ok": true, "chance": 0.5})
	await _wait(0.6)
	await _shot("7_d20_rolling", 1)
	await _wait(1.0)
	await _shot("8_d20_landed", 1)
	await _wait(2.0)
	b.game_over(1.0)
	await _wait(0.8)
	await _shot("9_over", 1)
	quit()
