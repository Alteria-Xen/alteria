## Plays full games through the battle screen (not just the engine) to catch UI script errors.
## Run: godot --headless --path . -s tests/ui_smoke.gd -- <games> <seed> [mode] [--phone]
extends SceneTree

var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	_run.call_deferred()


func _drive(b) -> bool:
	var i := 0 if (b.phase == "input" and b.locked[0] == null) or b.pred_step[0] else 1
	match b.phase:
		"choices":
			for j in 2:
				var req: Array = b.required(j)
				if not req.is_empty():
					var c: Dictionary = req[0]
					var opts: Array = c.get("options", [])
					b.pick_choice(j, opts[rng.randi() % opts.size()].id if not opts.is_empty() else c.id)
					return true
			b.after_choices()
		"freehit":
			b.do_free_hit()
		"ask":
			var q: Dictionary = b.asking.q
			match q.kind:
				"choose":
					b.answer(q.options[rng.randi() % q.options.size()].id)
				"freehit":
					b.answer(Rules.BASIC[rng.randi() % 3])
				_:
					b.answer(rng.randf() < 0.5)
		"input":
			for j in 2:
				if not b.can_control(j):
					continue
				if b.pred_step[j]:
					b.lock_prediction(j, ["R", "P", "S", "B", null][rng.randi() % 5])
					return true
				if b.locked[j] == null:
					var opt: Array = b.optional(j)
					if not opt.is_empty() and rng.randf() < 0.3:
						b.use_ability(j, opt[rng.randi() % opt.size()].id)
						return true
					var ms: Array = b.players()[j].moves()
					b.lock_move(j, ms[rng.randi() % ms.size()])
					return true
		"reveal":
			b.continue_reveal()
		"over":
			return false
	return true


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var games := int(a[0]) if a.size() > 0 else 20
	rng.seed = int(a[1]) if a.size() > 1 else 1
	var mode := a[2] if a.size() > 2 else "pvp"
	Rules.solver_iters = 200
	root.size = Vector2i(540, 1200) if Phone.on else Vector2i(1600, 900)
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var ids: Array = Cards.ids().filter(func(id):
		var c: Dictionary = Cards.get_card(id)
		return not c.get("form", false) and not c.get("hidden", false))
	var done := 0
	for n in games:
		main.mode = mode
		main.picks = [ids[rng.randi() % ids.size()], ids[rng.randi() % ids.size()]]
		main.skins = [0, 0]
		main.start_battle()
		var b = main.screen
		await process_frame
		var steps := 0
		while steps < 2000:
			steps += 1
			if b.phase == "resolving":
				await create_timer(0.05).timeout
				continue
			if not _drive(b):
				break
			await process_frame
		print("game %d %s vs %s -> %s (%d steps, turn %d)" % [n, main.picks[0], main.picks[1], b.result, steps, b.g.turn])
		done += 1
	print("UI SMOKE OK ", done)
	quit()
