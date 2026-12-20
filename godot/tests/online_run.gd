## Plays online games between two copies of the game, each driving its own player with random
## inputs. Prints a line per finished game (turns, HP, a hash of the battle log) so the two
## copies can be compared: they must match exactly.
## Run two copies:
##   godot --path . -s tests/online_run.gd -- host <dir> <games> <seed> --peer=localhost:9000
##   godot --path . -s tests/online_run.gd -- guest <dir> <games> <seed> --peer=localhost:9000
extends SceneTree

var rng := RandomNumberGenerator.new()
var main


func _initialize() -> void:
	_run.call_deferred()


func _drive(b: BattleScreen) -> void:
	var i := b.me()
	match b.phase:
		"choices":
			var req: Array = b.required(i)
			if not req.is_empty() and rng.randf() < 0.7:
				b.pick_choice(i, req[rng.randi() % req.size()].id)
			elif not b.cready[i]:
				b._ui_cont()
		"freehit":
			if rng.randf() < 0.3:
				b.do_free_hit()
		"ask":
			if (0 if b.asking.p == b.g.a else 1) != i:
				return
			var q: Dictionary = b.asking.q
			match q.kind:
				"choose":
					b.answer(q.options[rng.randi() % q.options.size()].id)
				"freehit":
					b.answer(Rules.BASIC[rng.randi() % 3])
				_:
					b.answer(rng.randf() < 0.5)
		"input":
			if b.pred_step[i]:
				b.lock_prediction(i, ["R", "P", "S", "B", null][rng.randi() % 5])
			elif b.locked[i] == null:
				var opt: Array = b.optional(i)
				if not opt.is_empty() and rng.randf() < 0.3:
					b.use_ability(i, opt[rng.randi() % opt.size()].id)
				else:
					var ms: Array = b.players()[i].moves()
					b.lock_move(i, ms[rng.randi() % ms.size()])
		"reveal":
			if not b.nready[i]:
				b._ui_next()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var role := a[0]
	var dir := a[1]
	var games := int(a[2])
	rng.seed = int(a[3]) + (0 if role == "host" else 1000)
	DirAccess.make_dir_recursive_absolute(dir)
	Rules.solver_iters = 200
	root.size = Vector2i(1600, 900)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.3).timeout
	main.show_online()
	await create_timer(0.3).timeout
	if role == "host":
		main.online.create()
		while not main.online.on:
			await process_frame
		var f := FileAccess.open(dir.path_join("code.txt"), FileAccess.WRITE)
		f.store_string(main.online.code)
		f.close()
		_shot(dir, "host_lobby")
	else:
		var code := ""
		while code == "":
			await create_timer(0.3).timeout
			if FileAccess.file_exists(dir.path_join("code.txt")):
				code = FileAccess.get_file_as_string(dir.path_join("code.txt")).strip_edges()
		main.online.join(code)
	var done := 0
	var last_over := -1
	var t0 := Time.get_ticks_msec()
	var shots := {}
	while done < games and Time.get_ticks_msec() - t0 < 400000:
		await create_timer(0.05).timeout
		var s = main.screen
		if s is SelectScreen:
			if s.sel == "" or not s._pick_btn.disabled:
				var ids := SelectScreen.pickable()
				s._select(ids[rng.randi() % ids.size()], 0)
				await create_timer(0.2).timeout
				if not shots.has("select"):
					shots.select = true
					await _shot(dir, role + "_select")
				s._confirm()
		elif s is OnlineScreen and s.waiting and not shots.has("wait"):
			shots.wait = true
			await _shot(dir, role + "_wait")
		elif s is BattleScreen and s.g:
			var b: BattleScreen = s
			if b.phase == "over":
				var key := b.get_instance_id()
				if key != last_over:
					last_over = key
					done += 1
					var h := ""
					for l in b.g.logs:
						h += l.s + "\n"
					print("GAME %d %s vs %s result=%s turn=%d hp=%d/%d log=%s" % [done, main.picks[0], main.picks[1], b.result, b.g.turn, b.g.a.hp, b.g.b.hp, h.md5_text()])
					if not shots.has("over"):
						shots.over = true
						await _shot(dir, role + "_over")
					if done < games:
						b._post_vote("rematch" if done % 2 == 1 else "repick")
			else:
				if not shots.has(b.phase) and b.phase in ["input", "reveal", "ask", "choices"]:
					shots[b.phase] = true
					await _shot(dir, role + "_" + b.phase)
				_drive(b)
	print("ONLINE DONE ", done, " applied=", main.online.applied)
	await create_timer(1.0).timeout
	quit()


func _shot(dir: String, name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(dir.path_join(name + ".jpg"), 0.85)
