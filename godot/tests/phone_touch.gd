## Uses the phone screens with real touch events (taps and drags) and saves screenshots.
## Run: godot --path . --rendering-driver opengl3 -s tests/phone_touch.gd -- <out dir> --phone
extends SceneTree

const SIZE := Vector2i(540, 1200)

var out := "user://phone"
var main
var fails := 0


func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func _wait(s: float) -> void:
	await create_timer(s).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))


func _check(ok: bool, what: String) -> void:
	print("ok   " if ok else "FAIL ", what)
	if not ok:
		fails += 1


func _touch(at: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.position = at
	e.pressed = down
	Input.parse_input_event(e)
	await process_frame


## Where a control is on the screen, in pixels.
func _at(c: Control) -> Vector2:
	return root.get_final_transform() * c.get_global_rect().get_center()


func _tap(c: Control) -> void:
	var at := _at(c)
	await _touch(at, true)
	await _touch(at, false)
	await _wait(0.45)


func _drag(from: Vector2, by: Vector2) -> void:
	await _touch(from, true)
	for k in 10:
		var e := InputEventScreenDrag.new()
		e.position = from + by * (k + 1) / 10.0
		e.relative = by / 10.0
		Input.parse_input_event(e)
		await process_frame
	await _touch(from + by, false)
	await _wait(0.3)


## The first visible button whose text (or a label inside it) contains `text`.
func _button(text: String, under: Node = null) -> BaseButton:
	for b in (under if under else main).find_children("*", "BaseButton", true, false):
		if not b.is_visible_in_tree() or b.is_queued_for_deletion():
			continue
		var all: String = b.text
		for l in b.find_children("*", "Label", true, false):
			all += " " + l.text
		if all.to_lower().contains(text.to_lower()):
			return b
	return null


func _wide(name: String) -> void:
	for c in main.find_children("*", "Control", true, false):
		if c.is_visible_in_tree() and (c is Button or c is Label) and c.get_global_rect().end.x > main.size.x + 1:
			_check(false, "%s: '%s' runs off the right edge" % [name, c.text])


func _run() -> void:
	Rules.solver_iters = 200
	root.size = SIZE
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _wait(1.6)
	await _shot("1_menu")
	_wide("menu")
	await _tap(_button("Online"))
	await _shot("2_online")
	_wide("online")
	main.go_back()
	await _wait(0.8)
	await _tap(_button("Two players"))
	await _wait(1.5)
	var sel = main.screen
	_check(sel is SelectScreen, "Two Players opens character select")
	await _shot("3_select")
	_wide("select")
	await _drag(Vector2(270, 900), Vector2(0, -500))
	_check(sel._scroll.scroll_vertical > 200, "the card list scrolls with a finger (%s)" % sel._scroll.scroll_vertical)
	_check(sel.sel == "", "scrolling doesn't open a card")
	sel._scroll.scroll_vertical = 0
	await _wait(0.2)
	sel._scroll.ensure_control_visible(sel._tiles["chronos"])
	await _wait(0.2)
	await _tap(sel._tiles["chronos"])
	_check(sel.sel == "chronos" and sel._sheet.visible, "tapping a card opens it")
	await _shot("4_card")
	_wide("card")
	main.go_back()
	_check(not sel._sheet.visible and main.screen == sel, "back closes the card first")
	sel._select("destroyah", 1)
	await _wait(0.2)
	await _tap(sel._pick_btn)
	await _wait(0.4)
	main.screen._select("khion", 0)
	await _wait(0.2)
	await _tap(main.screen._pick_btn)
	await _wait(0.6)
	var b = main.screen
	_check(b is BattleScreen, "the battle starts")
	_check(b._cover != null and b._seat == 0, "turn 1: player 1 is asked to take the phone")
	await _shot("5_pass")
	await _tap(_button("I'm Player 1"))
	await _shot("6_pick")
	_wide("pick")
	await _tap(_button("Scissors", b._dock))
	_check(b.locked[0] == "S" and b.locked[1] == null and b._cover != null and b._seat == 1, "player 1 locks in, then player 2 is asked to take it")
	await _tap(_button("I'm Player 2"))
	await _shot("7_pick2")
	await _tap(_button("Rock", b._dock))
	await _wait(2.0)
	await _shot("8_reveal")
	_wide("reveal")
	var n := 0
	while b.phase != "reveal" and n < 20:
		n += 1
		if b.phase == "ask":
			await _shot("8_ask")
			_wide("ask")
			b.answer(b.asking.q.options[0].id if b.asking.q.kind == "choose" else false)
		await _wait(0.5)
	b._open_log()
	await _wait(0.3)
	await _shot("9_log")
	main.go_back()
	_check(not b._log_sheet.visible, "back closes the log")
	await _tap(b._cards[0])
	_check(main._zoom != null, "tapping a small card enlarges it")
	await _shot("10_zoom")
	main.go_back()
	main.go_back()
	_check(main._confirm != null, "back in a match asks first")
	await _shot("11_leave")
	main.go_back()
	await _wait(0.3)
	await _tap(_button("Next turn"))
	_check(b.g.turn == 2, "Next turn goes on")
	if b.phase == "input":
		_check(b._seat == 1, "turn 2: player 2 keeps the phone and picks first")
	D20Roll.play(b, {"who": b.g.b, "roll": 20, "need": 11, "ok": true, "chance": 0.5})
	await _wait(2.0)
	await _shot("12_d20")
	await _wait(1.5)
	b.game_over(1.0)
	await _wait(1.0)
	await _shot("13_over")
	_wide("over")
	main.mode = "ai"
	for m in [["beheaded", "nyxara"], ["defect", "iris"], ["lucy", "megaman"], ["erza", "sonic"]]:
		if not (Cards.has(m[0]) and Cards.has(m[1])):
			print("skip ", m)
			continue
		main.picks = m
		main.start_battle()
		await _wait(0.5)
		if main.screen.phase == "choices":
			await _shot("14_%s_choices" % m[0])
			main.screen.after_choices()
			await _wait(0.3)
		await _shot("14_%s" % m[0])
		_wide(m[0])
	print("PHONE TOUCH OK" if fails == 0 else "PHONE TOUCH FAILED %d" % fails)
	quit()
