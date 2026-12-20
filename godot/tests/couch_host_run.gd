## Opens the phone-controller lobby, writes the room code to <out>/code.txt, and saves
## screenshots every few seconds while phones (a test page) play. Ends after <secs>.
## Run: godot --path . -s tests/couch_host_run.gd -- <out dir> <secs> --peer=localhost:9000
extends SceneTree

var out := "/tmp/couch"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred(float(args[1]) if args.size() > 1 else 60.0)


func _run(secs: float) -> void:
	Rules.solver_iters = 200
	root.size = Vector2i(1600, 900)
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.5).timeout
	main.show_couch(true)
	while not main.couch.online:
		await process_frame
	var f := FileAccess.open(out.path_join("code.txt"), FileAccess.WRITE)
	f.store_string(main.couch.code)
	f.close()
	print("CODE ", main.couch.code)
	var t := 0.0
	var n := 0
	var last := ""
	while t < secs:
		await create_timer(2.0).timeout
		t += 2.0
		var b = main.screen
		var tag := "lobby"
		if b is BattleScreen:
			tag = "t%s_%s" % [b.g.turn, b.phase]
		if tag != last:
			last = tag
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg(out.path_join("%02d_%s.jpg" % [n, tag]), 0.85)
			n += 1
			print("SHOT ", tag)
	quit()
