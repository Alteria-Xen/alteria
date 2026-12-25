## The battle: both players' panels on the sides, the stage and the log in the middle.
## Turn flow: start-of-turn choices -> secret moves (+ optional abilities) -> reveal -> next turn.
class_name BattleScreen
extends Control

const P1KEYS := {"R": "a", "P": "s", "S": "d", "B": "f", "extra": ["1", "2", "3", "4", "5", "6"]}
const P2KEYS := {"R": "j", "P": "k", "S": "l", "B": ";", "extra": ["7", "8", "9", "0", "-", "="]}

signal answered(value)

var main
var g: Game
var phase := ""
var locked := [null, null]
var preds := [null, null]
var pred_step := [false, false]
var _net := false  # running an action from the online room
var cready := [false, false]  # phones: this player pressed Continue to moves
var nready := [false, false]  # phones: this player pressed Next turn
var asking := {}  # {p, q, prev}
var reveal_moves = null
var pending_result = null
var result = null
var turn_log_start := 0
var anim_turn := 0
var hp_prev := []
var _float_at := [0.0, 0.0]
var _cards: Array = [null, null]
var _chips_prev := [[], []]
var _ready_prev := [false, false]
var _banner_shown := false
var _reveal_cache: Control

var _sides: Array[PanelContainer] = []
var _side_boxes: Array[VBoxContainer] = []
var _bars: Array[HpBar] = []
var _stage: VBoxContainer
var _log: RichTextLabel
var _turn_label: Label
var _fx_layer: Control
var _couch_mini: Control
var _net_banner: Label
# phone layout (see _build_phone)
var _slots: Array[VBoxContainer] = []  # top: the opponent, bottom: the player holding the phone
var _dock: PanelContainer  # the big move buttons
var _dock_scroll: ScrollContainer
var _dock_grid: GridContainer
var _log_sheet: Control
var _seat := 0  # two players on one phone: whose turn it is to hold it
var _cover: Control  # hides the screen while the phone changes hands
var _cover_key := -1


func _init(m) -> void:
	main = m


func is_ai(i: int) -> bool:
	return main.vs_ai() and i == 1


func couch() -> bool:
	return main.mode == "couch"


func online() -> bool:
	return main.mode == "online"


## This screen's own player: online, which player you are; otherwise Player 1.
func me() -> int:
	return main.online.me if online() else 0


## Online, a player's action goes to the room first and runs once the host has put it in
## order (see net/online.gd). Returns true if it was sent instead of run.
func _send(type: String, d: Dictionary) -> bool:
	if online() and not _net:
		main.online.act(type, d)
		return true
	return false


## Runs an action from the online room's log.
func apply_net(type: String, d: Dictionary) -> void:
	_net = true
	match type:
		"choice":
			pick_choice(int(d.get("i", 0)), str(d.get("id", "")))
		"cont":
			cont(int(d.get("i", 0)), false)
		"abil":
			use_ability(int(d.get("i", 0)), str(d.get("id", "")))
		"lock":
			var i := int(d.get("i", 0))
			if phase == "input" and locked[i] == null:
				locked[i] = str(d.get("m"))
				preds[i] = d.get("pred")
				pred_step[i] = false
				check_both_locked()
		"free":
			do_free_hit()
		"ans":
			answer(d.get("v"))
		"next":
			next(int(d.get("i", 0)), false)
	_net = false


func players() -> Array:
	return [g.a, g.b]


func keys_for(i: int) -> Dictionary:
	return P1KEYS if i == 0 or online() else P2KEYS


func _ready() -> void:
	if Phone.on:
		_build_phone()
	else:
		_build_desktop()
	_fx_layer = Control.new()
	_fx_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fx_layer)
	start()


## Back to character select (online: out of the room).
func leave() -> void:
	main.picks = ["", ""]
	if online():
		main.online.act("post", {"i": me(), "v": "menu"})
		main.online.leave_soon()
		main.show_menu()
	elif couch():
		main.couch.lobby()
	else:
		main.start_select(0)


func _build_desktop() -> void:
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	add_child(root)

	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", Style.box(Style.GLASS, Color.TRANSPARENT, 0, 0, 10))
	root.add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	bar.add_child(row)
	var back := Button.new()
	back.text = "← New characters" if couch() else ("← Leave game" if online() else "← Characters")
	back.pressed.connect(leave)
	row.add_child(back)
	var mode_txt: String
	match main.mode:
		"pvp":
			mode_txt = "Two players · P1 keys A S D F · P2 keys J K L ;"
		"couch":
			mode_txt = "Phones as controllers · pick moves on your phones"
		"online":
			mode_txt = "Online · room %s · you are Player %s · keys A S D F, or click a move" % [main.online.code.to_upper(), me() + 1]
		_:
			mode_txt = "Vs AI%s · your keys A S D F, or click a move" % (" (easy)" if main.mode == "aieasy" else "")
	var ml := Style.label(mode_txt, 15, Style.MUTED)
	ml.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(ml)
	if couch():
		_couch_mini = CouchMini.new(main.couch)
		row.add_child(_couch_mini)
	if online():
		_net_banner = Style.label(main.online.banner_text, 15, Style.BAD)
		row.add_child(_net_banner)
		main.online.banner.connect(_on_net_banner)
	_turn_label = Style.title("Turn 0", 24)
	row.add_child(_turn_label)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	var mg := MarginContainer.new()
	mg.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for k in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		mg.add_theme_constant_override(k, 12)
	mg.add_child(body)
	root.add_child(mg)

	for i in 2:
		var side := PanelContainer.new()
		side.custom_minimum_size.x = 440
		var sc := ScrollContainer.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		side.add_child(sc)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 8)
		sc.add_child(v)
		_sides.append(side)
		_side_boxes.append(v)
		var hb := HpBar.new()
		_bars.append(hb)
	var center := VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.add_theme_constant_override("separation", 12)
	var stage_panel := PanelContainer.new()
	stage_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var stage_scroll := ScrollContainer.new()
	stage_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	stage_panel.add_child(stage_scroll)
	_stage = VBoxContainer.new()
	_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage.add_theme_constant_override("separation", 12)
	stage_scroll.add_child(_stage)
	center.add_child(stage_panel)
	var log_panel := PanelContainer.new()
	log_panel.custom_minimum_size.y = 220
	_log = RichTextLabel.new()
	_log.scroll_following = true
	_log.selection_enabled = true
	_log.add_theme_font_size_override("normal_font_size", 14)
	log_panel.add_child(_log)
	center.add_child(log_panel)
	body.add_child(_sides[0])
	body.add_child(center)
	body.add_child(_sides[1])


# ---------------------------------------------------------------- phone layout
## Portrait: the opponent on top, the stage in the middle, you and your moves at the bottom.
func _build_phone() -> void:
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	add_child(root)
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", Style.box(Style.GLASS, Color.TRANSPARENT, 0, 0, 8))
	root.add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	bar.add_child(row)
	var back := Button.new()
	back.text = "←"
	back.custom_minimum_size = Vector2(52, 44)
	back.pressed.connect(main.go_back)
	row.add_child(back)
	_turn_label = Style.title("Turn 0", 22)
	_turn_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(_turn_label)
	var lb := Button.new()
	lb.text = "Log"
	lb.custom_minimum_size = Vector2(60, 44)
	lb.pressed.connect(_open_log)
	row.add_child(lb)
	if online():
		_net_banner = Style.label(main.online.banner_text, 15, Style.BAD)
		_net_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_net_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_net_banner.visible = _net_banner.text != ""
		root.add_child(_net_banner)
		main.online.banner.connect(_on_net_banner)

	var mg := MarginContainer.new()
	mg.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for k in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		mg.add_theme_constant_override(k, 8)
	root.add_child(mg)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	mg.add_child(body)
	for i in 2:
		_slots.append(VBoxContainer.new())
		var side := PanelContainer.new()
		var v := VBoxContainer.new()
		side.add_child(v)
		_sides.append(side)
		_side_boxes.append(v)
		_bars.append(HpBar.new())
	var stage_panel := PanelContainer.new()
	stage_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var stage_scroll := ScrollContainer.new()
	stage_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	stage_panel.add_child(stage_scroll)
	_stage = VBoxContainer.new()
	_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage.alignment = BoxContainer.ALIGNMENT_CENTER
	_stage.add_theme_constant_override("separation", 10)
	stage_scroll.add_child(_stage)
	_dock = PanelContainer.new()
	_dock_scroll = ScrollContainer.new()
	_dock_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_dock.add_child(_dock_scroll)
	_dock_grid = GridContainer.new()
	_dock_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dock_grid.add_theme_constant_override("h_separation", 8)
	_dock_grid.add_theme_constant_override("v_separation", 8)
	_dock_scroll.add_child(_dock_grid)
	body.add_child(_slots[0])
	body.add_child(stage_panel)
	body.add_child(_slots[1])
	body.add_child(_dock)

	_log_sheet = ColorRect.new()
	_log_sheet.color = Color(0.04, 0.03, 0.094)
	_log_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	_log_sheet.visible = false
	_log_sheet.z_index = 5
	add_child(_log_sheet)
	var lm := MarginContainer.new()
	lm.set_anchors_preset(Control.PRESET_FULL_RECT)
	for k in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		lm.add_theme_constant_override(k, 14)
	_log_sheet.add_child(lm)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 12)
	lm.add_child(lv)
	var ls := ScrollContainer.new()
	ls.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ls.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lv.add_child(ls)
	_log = RichTextLabel.new()
	_log.fit_content = true
	_log.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log.add_theme_font_size_override("normal_font_size", 16)
	_log.add_theme_font_size_override("bold_font_size", 17)
	ls.add_child(_log)
	var close := Button.new()
	close.text = "← Back to the match"
	close.custom_minimum_size.y = 52
	close.pressed.connect(close_sheet)
	lv.add_child(close)


func _open_log() -> void:
	_log_sheet.visible = true
	var ls: ScrollContainer = _log.get_parent()
	for k in 2:  # wait for the text to be laid out, then show the end
		await get_tree().process_frame
	ls.scroll_vertical = int(ls.get_v_scroll_bar().max_value)


## Closes the log. Returns false if it wasn't open (then "back" leaves the match).
func close_sheet() -> bool:
	var was := _log_sheet != null and _log_sheet.visible
	if was:
		_log_sheet.visible = false
	return was


## Two players sharing one phone: they pass it around to pick in secret.
func passing() -> bool:
	return Phone.on and main.mode == "pvp"


## Which player the phone shows at the bottom.
func viewer() -> int:
	return _seat if passing() else me()


## Who has to pick a move now, or -1 when both have. The first pick alternates each turn,
## so whoever held the phone last keeps it and it changes hands only once a turn.
func _next_seat() -> int:
	for i in ([0, 1] if g.turn % 2 == 1 else [1, 0]):
		if locked[i] == null or pred_step[i]:
			return i
	return -1


func _update_seat() -> void:
	var s := _next_seat() if phase == "input" else -1
	if s < 0:
		if _cover:
			_cover.queue_free()
			_cover = null
		return
	_seat = s
	var key: int = g.turn * 2 + s
	if key == _cover_key:
		return
	_cover_key = key
	if _cover:
		_cover.queue_free()
	var col := Style.P1 if s == 0 else Style.P2
	_cover = ColorRect.new()
	_cover.color = Color("0c0a18")
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cover.z_index = 4
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cover.add_child(center)
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 400
	v.add_theme_constant_override("separation", 20)
	center.add_child(v)
	v.add_child(_h3("Turn %s" % g.turn, Style.MUTED))
	v.add_child(_h3("Player %s picks now" % (s + 1), col))
	v.add_child(_info(players()[s].display_name(), Style.GOLD1, 20))
	v.add_child(_info("Take the phone. Player %s, look away!" % (2 - s), Style.INK, 18))
	var b := Style.gold_button("I'm Player %s" % (s + 1), "", s == 0)
	b.custom_minimum_size = Vector2(320, 68)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(func():
		if _cover:
			_cover.queue_free()
			_cover = null)
	v.add_child(b)
	add_child(_cover)


## A fighter on a phone: a small card (tap to enlarge) with name, HP, attacks and statuses beside it.
func _render_side_phone(i: int) -> void:
	var p: Fighter = players()[i]
	var box := _side_boxes[i]
	_clear(box)
	var slot := _slots[1 if i == viewer() else 0]
	if _sides[i].get_parent() != slot:
		if _sides[i].get_parent():
			_sides[i].get_parent().remove_child(_sides[i])
		slot.add_child(_sides[i])
	var col := Style.P1 if i == 0 else Style.P2
	_style_side(i, col)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var cv := _side_card(i, col)
	cv.custom_minimum_size = Vector2(98, 139)
	cv.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(cv)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	row.add_child(v)
	v.add_child(_side_head(i, col, 18))
	_bars[i].set_values(p.hp, p.maxhp, p.armor, _temp_hp(p))
	if _bars[i].get_parent():
		_bars[i].get_parent().remove_child(_bars[i])
	v.add_child(_bars[i])
	var atk := []
	for m in p.moves():
		if m in Rules.BASIC:
			atk.append("%s %s" % [Rules.move_icon(p, m), p.atk(m)])
	if not atk.is_empty():
		v.add_child(Style.label("   ".join(PackedStringArray(atk)), 16))
	v.add_child(_side_chips(i))
	var info := p.info()
	if not info.is_empty():
		var il := Style.label(" · ".join(PackedStringArray(info)), 14, Style.MUTED)
		il.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(il)


## The moves of the player holding the phone, as big buttons under their card.
func _render_dock() -> void:
	_clear(_dock_grid)
	var i := viewer()
	_dock.visible = phase == "input" and not (locked[i] != null or pred_step[i])
	if not _dock.visible:
		return
	var p: Fighter = players()[i]
	var avail := p.moves()
	var shown := shown_moves(p)
	_dock_grid.columns = 4 if shown.size() == 4 else 3
	for m in shown:
		var b := Button.new()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 104)
		b.disabled = not m in avail
		var v := VBoxContainer.new()
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", -2)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(v)
		v.add_child(_info(Rules.move_icon(p, m), Color.WHITE, 32))
		v.add_child(_info(Rules.move_name(p, m), Style.INK, 14))
		var dmg := _move_damage(p, m)
		if dmg:
			v.add_child(_info(dmg, Style.GOLD2, 18))
		if b.disabled:
			v.modulate.a = 0.35
		var mm: String = m
		b.pressed.connect(func(): lock_move(i, mm))
		_dock_grid.add_child(b)
	var rows := ceili(float(shown.size()) / _dock_grid.columns)
	# two and a bit rows at most, so it's clear there is more to scroll to
	_dock_scroll.custom_minimum_size.y = minf(rows * 112 - 8, 264)


func start() -> void:
	_log.clear()
	g = Game.new(main.picks[0], main.picks[1], false, main.vs_ai(), main.skins, main.online.seed if online() else 0)
	for l in g.logs:
		_add_log(l.s, l.kind)
	g.logged.connect(_add_log)
	g.logged.connect(func(_s, _k): _hp_watch.call_deferred())
	g.asker = self
	g.roller = self
	hp_prev = []
	anim_turn = 0
	result = null
	_banner_shown = false
	_cover_key = -1
	for b in _bars:
		b.shown = -1
	next_turn()


func _add_log(s: String, kind: String) -> void:
	_log.push_color(Style.LOG_COLORS.get(kind, Style.INK))
	if kind == "turn" or kind == "big":
		_log.push_bold()
		_log.add_text(s)
		_log.pop()
	else:
		_log.add_text(s)
	_log.pop()
	_log.newline()


# ---------------------------------------------------------------- turn flow
func required(i: int) -> Array:
	return [] if is_ai(i) else players()[i].choices().filter(func(c): return c.get("required", false))


func optional(i: int) -> Array:
	return [] if is_ai(i) else players()[i].choices().filter(func(c): return not c.get("required", false))


func next_turn() -> void:
	turn_log_start = g.logs.size()
	cready = [false, false]
	nready = [false, false]
	var r = g.begin_turn()
	if r != null:
		return game_over(r)
	g.sync_all()
	if not required(0).is_empty() or not required(1).is_empty():
		phase = "choices"
		render()
	else:
		after_choices()


func after_choices() -> void:
	g.sync_all()
	var r = g.result()
	if r != null:
		return game_over(r)
	if g.needs_free_hit():
		phase = "freehit"
		render()
		return
	locked = [null, null]
	preds = [null, null]
	pred_step = [false, false]
	phase = "input"
	if main.vs_ai():
		locked[1] = "AI"  # the AI decides at reveal, after the human's abilities
	render()


## "Continue to moves". With phones each player continues on their own phone, unless
## forced from the main screen.
func cont(i: int, force: bool) -> void:
	if phase != "choices":
		return
	if _send("cont", {"i": i}):
		return
	if not (couch() or online()) or (force and couch()):
		return after_choices()
	cready[i] = true
	if (cready[0] or required(0).is_empty()) and (cready[1] or required(1).is_empty()):
		after_choices()
	else:
		render()


## "Next turn" after a reveal. With phones both players press it, unless forced here.
func next(i: int, force: bool) -> void:
	if phase != "reveal":
		return
	if _send("next", {"i": i}):
		return
	if (couch() or online()) and not (force and couch()):
		nready[i] = true
		if not (nready[0] and nready[1]):
			render()
			return
	continue_reveal()


func pick_choice(i: int, id: String) -> void:
	if phase != "choices":
		return
	if _send("choice", {"i": i, "id": id}):
		return
	players()[i].choose(id)
	if required(0).is_empty() and required(1).is_empty():
		after_choices()
	else:
		render()


func use_ability(i: int, id: String) -> void:
	if phase != "input" or locked[i] != null or pred_step[i]:
		return
	if _send("abil", {"i": i, "id": id}):
		return
	players()[i].choose(id)
	g.sync_all()
	var r = g.result()
	if r != null:
		return game_over(r)
	if g.needs_free_hit():
		phase = "freehit"
		render()
		return
	# a locked move may no longer be legal
	for j in 2:
		if locked[j] != null and locked[j] != "AI" and not locked[j] in players()[j].moves():
			locked[j] = null
			pred_step[j] = false
	render()


func do_free_hit() -> void:
	if phase != "freehit":
		return
	if _send("free", {}):
		return
	phase = "resolving"
	reveal_moves = null
	render()
	g.after_choices()
	var r = await g.resolve_free_hit()
	phase = "reveal"
	pending_result = r
	render()


func lock_move(i: int, m: String) -> void:
	if phase != "input" or locked[i] != null or pred_step[i]:
		return
	locked[i] = m
	if players()[i].needs_prediction() and not is_ai(i):
		pred_step[i] = true
		render()
		return
	if online():
		locked[i] = null
		_send("lock", {"i": i, "m": m, "pred": null})
		return
	check_both_locked()


func lock_prediction(i: int, guess) -> void:
	if not pred_step[i]:
		return
	if online():
		var m = locked[i]
		locked[i] = null
		pred_step[i] = false
		render()
		_send("lock", {"i": i, "m": m, "pred": guess})
		return
	preds[i] = guess
	pred_step[i] = false
	check_both_locked()


func check_both_locked() -> void:
	render()
	if locked[0] != null and locked[1] != null and not pred_step[0] and not pred_step[1]:
		if online():
			reveal()  # both games must reveal at the same point in the action log
			return
		await get_tree().create_timer(0.25).timeout
		reveal()


func reveal() -> void:
	if phase != "input":
		return
	g.after_choices()
	if g.needs_free_hit():
		phase = "freehit"
		render()
		return
	if main.vs_ai():
		g.solve()
		locked[1] = g.ai_pick(g.b, "easy" if main.mode == "aieasy" else "normal")
	var pr := {}
	for i in 2:
		var p: Fighter = players()[i]
		if not is_ai(i) and p.needs_prediction():
			pr[p] = preds[i]
	var x: String = locked[0]
	var y: String = locked[1]
	reveal_moves = [[Rules.move_icon(g.a, x), Rules.move_name(g.a, x)], [Rules.move_icon(g.b, y), Rules.move_name(g.b, y)]]
	phase = "resolving"
	render()
	var r = await g.resolve(x, y, pr)
	phase = "reveal"
	pending_result = r
	render()


func continue_reveal() -> void:
	if phase != "reveal":
		return
	reveal_moves = null
	if pending_result != null:
		return game_over(pending_result)
	next_turn()


func game_over(r) -> void:
	phase = "over"
	result = r
	_add_log("Draw!" if r == 0.5 else "%s wins!" % ("Player 1" if r == 1.0 else ("The AI" if main.vs_ai() else "Player 2")), "big")
	render()


func rematch() -> void:
	start()


## Called by the game when a human player has to decide something mid-turn.
func ask(p: Fighter, q: Dictionary):
	asking = {"p": p, "q": q, "prev": phase}
	phase = "ask"
	render()
	var v = await answered
	return v


func answer(v) -> void:
	if phase != "ask":
		return
	if _send("ans", {"v": v}):
		return
	phase = asking.prev
	asking = {}
	render()
	answered.emit(v)


## Called by the game for a D20 dodge roll: shows the die, then the result.
func on_roll(info: Dictionary) -> void:
	render()
	await D20Roll.play(self, info)


func render() -> void:
	if not is_inside_tree():
		return
	_turn_label.text = "Turn %s" % g.turn
	if passing():
		_update_seat()
	for i in 2:
		if Phone.on:
			_render_side_phone(i)
		else:
			_render_side(i)
	if Phone.on:
		_render_dock()
	_render_stage()
	_hp_watch()
	if couch() and main.couch:
		main.couch.push()
	if online():
		main.online.kick()


func _clear(c: Node) -> void:
	for ch in c.get_children():
		if ch is HpBar or ch.has_meta("keep"):
			c.remove_child(ch)
		else:
			ch.queue_free()


func key_map(p: Fighter, i: int) -> Dictionary:
	var K := keys_for(i)
	var out := {}
	var x := 0
	for m in p.moves():
		if K.has(m):
			out[K[m]] = m
		elif x < K.extra.size():
			out[K.extra[x]] = m
			x += 1
	return out


func can_control(i: int) -> bool:
	if online():
		return i == me()
	if passing():
		return i == _seat
	return not is_ai(i) and not couch()


func side_chips(p: Fighter) -> Array:
	var out := []
	var txt: String
	if p.speed != null:
		match p.speed[0]:
			"chance":
				txt = "Dodge %s%%%s" % [roundi(minf(0.95, p.speed[1] + p.dodge_bonus) * 100), (" · fails %s" % p.fails) if p.fails else ""]
			"count":
				txt = "Dodges left: %s" % p.dodges_left
			_:
				txt = ("Dodge in %s" % p.dodge_cd) if p.dodge_cd else "Dodge ready"
	elif p.noblock:
		txt = "No block"
	elif p.block_uses != null and p.block_uses <= 0:
		txt = "Block used up"
	elif p.can_block():
		txt = "Block ready"
	elif p.blk_cd > 0:
		txt = "Block in %s" % p.blk_cd
	else:
		txt = "Block disabled"
	var good: bool = p.can_block() or (p.speed != null and (p.dodges_left or p.speed[0] != "count"))
	out.append([txt, Style.GOOD if good else Style.BAD, "good" if good else "bad"])
	if p.no_dodge and p.speed != null:
		out.append(["No dodge %s" % p.no_dodge, Style.BAD, "bad"])
	for st in Rules.STATUSES:
		if p.get(st) > 0:
			out.append(["%s %s %s" % [Style.STATUS_ICON.get(st, ""), Rules.STATUS_NAMES[st], p.get(st)], Style.STATUS_COLORS[st], st])
	if p.cursed:
		out.append(["Cursed: %s" % Rules.MOVE_NAMES[p.cursed], Style.BAD, "bad"])
	for m in p.disabled:
		out.append(["%s disabled %s" % [Rules.MOVE_NAMES[m], p.disabled[m]], Style.BAD, "bad"])
	if p.extra_taken:
		out.append(["+%s taken" % p.extra_taken, Style.BAD, "bad"])
	if p.dmg_reduction:
		out.append(["-%s taken" % p.dmg_reduction, Style.GOOD, "good"])
	if p.frost_stacks > 0:
		var fx := []
		if p.speed != null and p.speed[0] == "chance":
			fx.append("-%s%% dodge" % roundi(100 * p.frost_pen()))
		if p.speed == null and not p.noblock:
			fx.append("block CD +1")
		if p.frostbite > 0:
			fx.append("5 dmg/turn (%s left)" % p.frostbite)
		if p.frost_stacks >= 3:
			fx.append("attacks -5")
		out.append(["❄️ Frost %s/3: %s" % [p.frost_stacks, ", ".join(PackedStringArray(fx))], Style.STATUS_COLORS.frost, "frost"])
	if p.card.get("chaos", false):
		out.append(["Chaos: no Holy or Blacken", Style.GOLD1, ""])
	if not p.ab() and not p.unnegatable():
		out.append(["Abilities off", Style.BAD, "bad"])
	return out


## The moves to show for a character: the ones it can use now, plus the basic ones it
## can't use right now (greyed out).
static func shown_moves(p: Fighter) -> Array:
	var avail := p.moves()
	var shown := avail.duplicate()
	var has_pairs := avail.any(func(m): return m.length() == 2 and m[0] != "B")
	var has_block_combo := avail.any(func(m): return m.length() == 2 and m[0] == "B")
	for m in ["R", "P", "S", "B"]:
		if m in avail:
			continue
		if m != "B" and has_pairs:
			continue
		if m == "B" and (p.speed != null or p.noblock or has_block_combo):
			continue
		shown.append(m)
	return shown


## web .side: dark glass, a thin border in the player's colour, a thick top edge and a soft glow
func _style_side(i: int, col: Color) -> void:
	var sb := Style.box(Color(0.07, 0.063, 0.15, 0.9), Color(col, 0.45), 14, 1, 8 if Phone.on else 12)
	sb.border_width_top = 4
	sb.border_color = Color(col, 0.6)
	sb.shadow_color = Color(col, 0.18)
	sb.shadow_size = 22
	_sides[i].add_theme_stylebox_override("panel", sb)


## The player tag and the character's name.
func _side_head(i: int, col: Color, sz := 22) -> Control:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	var tag := PanelContainer.new()
	tag.add_theme_stylebox_override("panel", Style.box(col, Color.TRANSPARENT, 6, 0, 4))
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tag.add_child(Style.label("AI" if is_ai(i) else "P%s%s" % [i + 1, " · you" if online() and i == me() else ""], 15, Color("0c0a18")))
	head.add_child(tag)
	var nm := Style.title(players()[i].display_name(), sz, Style.GOLD1)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(nm)
	return head


func _side_card(i: int, col: Color) -> CardView:
	var p: Fighter = players()[i]
	var cid := p.card_id
	var csk: int = 0 if p.borrowed else p.skin
	var cv := CardView.new(cid, csk)
	cv.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	cv.clicked.connect(func(): main.zoom(cid, csk))
	cv.foil = 1.0
	cv.idle_sway = true
	cv.take_motion(_cards[i])
	# glow behind the card in the player's colour, red and faster when HP is low
	var low := p.hp <= p.maxhp * 0.3
	cv.aura = Color(Style.BAD, 0.55) if low else Color(col, 0.35)
	cv.aura_pulse = 1.6 if low else 0.5
	cv.set_status(_status_color(p))
	cv.set_element(Cards.get_card(p.card_id).get("element"))
	_cards[i] = cv
	return cv


func _side_chips(i: int) -> Control:
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 6)
	chips.add_theme_constant_override("v_separation", 6)
	var now_chips := []
	for c in side_chips(players()[i]):
		var ch := Style.chip(c[0], c[1])
		chips.add_child(ch)
		now_chips.append(c[0])
		if not c[0] in _chips_prev[i]:
			Fx.defer(ch, Fx.pop)  # web chipIn
	_chips_prev[i] = now_chips
	return chips


## A move's damage as text, like "20" or "15 + 25"; empty for blocks.
func _move_damage(p: Fighter, m: String) -> String:
	if m == "B" or (m.length() == 2 and m[0] == "B") or m == "C":
		return ""
	return " + ".join(PackedStringArray(p.hands(m).map(func(h): return str(p.atk(h)))))


func _render_side(i: int) -> void:
	var p: Fighter = players()[i]
	var box := _side_boxes[i]
	_clear(box)
	var col := Style.P1 if i == 0 else Style.P2
	_style_side(i, col)
	box.add_child(_side_head(i, col))
	var cv := _side_card(i, col)
	cv.custom_minimum_size = Vector2(0, 380)
	box.add_child(cv)
	_bars[i].set_values(p.hp, p.maxhp, p.armor, _temp_hp(p))
	box.add_child(_bars[i])
	box.add_child(_side_chips(i))
	var info := p.info()
	if not info.is_empty():
		var il := Style.label(" · ".join(PackedStringArray(info)), 14, Style.MUTED)
		il.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(il)

	# moves
	var mv := HFlowContainer.new()
	mv.add_theme_constant_override("h_separation", 6)
	mv.add_theme_constant_override("v_separation", 6)
	var kmap := key_map(p, i)
	var avail := p.moves()
	var shown := shown_moves(p)
	var can_click: bool = phase == "input" and locked[i] == null and can_control(i) and not pred_step[i]
	for m in shown:
		var on: bool = m in avail
		var k = null
		for kk in kmap:
			if kmap[kk] == m:
				k = kk
		var dmg := _move_damage(p, m)
		var b := Button.new()
		b.text = "%s %s%s%s" % [Rules.move_icon(p, m), Rules.move_name(p, m), ("  " + dmg) if dmg else "", ("  [%s]" % k.to_upper()) if on and k and can_control(i) else ""]
		b.disabled = not on or not can_click
		b.custom_minimum_size = Vector2(120, 44)
		var mm: String = m
		b.pressed.connect(func(): lock_move(i, mm))
		mv.add_child(b)
	box.add_child(mv)

	_add_abilities(i, box)


## The optional start-of-turn abilities, and the extra panel some characters have.
func _add_abilities(i: int, box: VBoxContainer) -> void:
	var p: Fighter = players()[i]
	var opts := optional(i)
	if not opts.is_empty() and (phase == "input" or phase == "choices"):
		box.add_child(Style.label("Abilities this turn (public; use before you lock in)", 14, Style.GOLD2))
		var can: bool = phase == "input" and locked[i] == null and not pred_step[i]
		for c in opts:
			var b := _choice_button(c)
			b.disabled = not can
			var cid2: String = c.id
			b.pressed.connect(func(): use_ability(i, cid2))
			box.add_child(b)
	var pn = p.panel()
	if pn != null and not pn.items.is_empty():
		box.add_child(Style.label(pn.title, 14, Style.GOLD2))
		var row := HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 8)
		for it in pn.items:
			var w := VBoxContainer.new()
			var mini := CardView.new(it.card_id)
			mini.custom_minimum_size = Vector2(70, 99)
			mini.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			var icid: String = it.card_id
			mini.clicked.connect(func(): main.zoom(icid))
			w.add_child(mini)
			var l := Style.label(it.label + (("\n" + it.note) if it.note else ""), 11, Style.MUTED)
			l.custom_minimum_size.x = 70
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			w.add_child(l)
			row.add_child(w)
		box.add_child(row)


## The colour of the most visible status on a fighter, for the glow on its card's edges.
func _status_color(p: Fighter) -> Color:
	for st in ["burn", "poison", "para", "soak", "blacken", "holy"]:
		if p.get(st) > 0:
			return Color(Style.STATUS_COLORS[st], 0.55)
	if p.frost_stacks > 0:
		return Color(Style.STATUS_COLORS.frost, 0.5)
	return Color(0, 0, 0, 0)


func _temp_hp(p: Fighter) -> int:
	return p.beh.temp if p.beh is TogaLayer else 0


func _choice_button(c: Dictionary) -> Button:
	var b := Button.new()
	b.text = c.label + (("\n" + c.desc) if c.get("desc", "") != "" else "")
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, 40)
	return b


func _names(i: int) -> String:
	if online():
		return "You" if i == me() else "Your opponent"
	return "AI" if is_ai(i) else "Player %s" % (i + 1)


func _h3(text: String, color := Style.GOLD2) -> Label:
	var l := Style.title(text, 24, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _info(text: String, color := Style.MUTED, sz := 16) -> Label:
	var l := Style.label(text, sz, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _primary(text: String, f: Callable) -> Button:
	var b := Style.gold_button(text)
	b.custom_minimum_size = Vector2(260, 48)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(f)
	return b


func _render_stage() -> void:
	_clear(_stage)
	var st := _stage
	match phase:
		"choices":
			st.add_child(_h3("Start of turn: pick a target"))
			st.add_child(_info("These are public. If you continue without picking, the strongest attack is chosen."))
			for i in 2:
				if is_ai(i):
					continue
				var ch := required(i)
				if ch.is_empty():
					continue
				if online() and i != me():
					st.add_child(_info("Your opponent is making a start-of-turn choice…"))
					continue
				st.add_child(_info("%s · %s" % [_names(i), players()[i].display_name()], Style.P1 if i == 0 else Style.P2, 18))
				for c in ch:
					var b := _choice_button(c)
					var cid: String = c.id
					b.pressed.connect(func(): pick_choice(i, cid))
					st.add_child(b)
			if online() and cready[me()]:
				st.add_child(_info("Waiting for your opponent…"))
			else:
				st.add_child(_primary("Continue to moves" + Phone.key("Space"), _ui_cont))
		"ask":
			_render_ask(st)
			if couch():
				st.add_child(_info("Answer on your phone (or here)."))
		"resolving":
			if reveal_moves:
				st.add_child(_reveal_row(false))
			st.add_child(_h3("Resolving…"))
		"freehit":
			var v := 0 if g.a.vulnerable else 1
			st.add_child(_h3("%s is defenceless this turn" % _names(v)))
			st.add_child(_info("%s gets a free hit with their strongest attack." % _names(1 - v)))
			st.add_child(_primary("Resolve" + Phone.key("Space"), do_free_hit))
		"input" when Phone.on:
			_render_input_phone(st)
		"input":
			st.add_child(_h3("Pick your moves in secret"))
			if not optional(0).is_empty() or not optional(1).is_empty():
				st.add_child(_info("Optional abilities are on the player panels. Use them before locking in."))
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 14)
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			for i in 2:
				row.add_child(_ready_box(i))
			st.add_child(row)
			if main.mode == "pvp":
				st.add_child(_info("P1: A S D F + 1–6   ·   P2: J K L ; + 7–="))
			elif couch():
				st.add_child(_info("Pick your move on your phone. Moves stay secret until both are locked in."))
		"reveal", "over":
			if reveal_moves:
				st.add_child(_reveal_row(true))
			var lines: Array = g.logs.slice(turn_log_start).filter(func(l): return not l.kind in ["turn", "rev", "roll"])
			var sum := RichTextLabel.new()
			sum.fit_content = true
			sum.bbcode_enabled = false
			sum.add_theme_font_size_override("normal_font_size", 16)
			for k in mini(12, lines.size()):
				sum.push_color(Style.LOG_COLORS.get(lines[k].kind, Style.INK))
				sum.add_text(lines[k].s)
				sum.pop()
				sum.newline()
			if lines.size() > 12:
				sum.add_text("… (see log)")
			st.add_child(sum)
			if phase == "over":
				var r = result
				var txt := "Draw!" if r == 0.5 else "%s wins!" % ("Player 1" if r == 1.0 else _names(1))
				if online() and r != 0.5:
					txt = "You win!" if (r == 1.0) == (me() == 0) else "Your opponent wins!"
				var bs := 34 if Phone.on else 52
				var banner := Style.title(txt.to_upper(), bs, Color.WHITE)
				banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				banner.add_theme_color_override("font_outline_color", Color("6d3a08"))
				banner.add_theme_constant_override("outline_size", 6)
				banner.add_theme_color_override("font_shadow_color", Color(1, 0.55, 0.15, 0.5))
				banner.add_theme_constant_override("shadow_outline_size", 12)
				banner.add_theme_constant_override("shadow_offset_y", 0)
				banner.material = ShaderMaterial.new()
				banner.material.shader = preload("res://ui/gold_text.gdshader")
				banner.material.set_shader_parameter("shine", -1.0)
				var asc := Style.title_font.get_ascent(bs)
				banner.resized.connect(func():
					banner.material.set_shader_parameter("y0", asc - bs * 0.72)
					banner.material.set_shader_parameter("y1", asc))
				st.add_child(banner)
				if not _banner_shown:
					_banner_shown = true
					Fx.defer(banner, Fx.boom.bind(0.0, 1.25, 0.6))
					var sw := banner.create_tween()
					sw.tween_interval(0.6)
					sw.tween_method(func(x): banner.material.set_shader_parameter("shine", x), -200.0, 900.0, 1.0)
					sw.tween_callback(func(): banner.material.set_shader_parameter("shine", -1.0))
				if online():
					_render_post_vote(st)
					reveal_moves = null
					return
				var row := Phone.row()
				var re := _primary("Rematch", rematch)
				row.add_child(re)
				var nc := Button.new()
				nc.text = "New characters"
				nc.custom_minimum_size.y = 48
				nc.pressed.connect(func():
					main.picks = ["", ""]
					if couch():
						main.couch.lobby()
					else:
						main.start_select(0))
				row.add_child(nc)
				var mm := Button.new()
				mm.text = "Menu"
				mm.custom_minimum_size.y = 48
				mm.pressed.connect(func():
					if couch():
						main.couch.stop()
					main.show_menu())
				row.add_child(mm)
				st.add_child(row)
				reveal_moves = null
			elif online() and nready[me()]:
				st.add_child(_info("Waiting for your opponent…"))
			else:
				st.add_child(_primary("Next turn" + Phone.key("Space"), _ui_next))
				if couch() and (nready[0] or nready[1]):
					st.add_child(_info("Waiting for %s to press Next turn on their phone…" % _names(0 if not nready[0] else 1)))


func _on_net_banner(t: String) -> void:
	_net_banner.text = t
	if Phone.on:
		_net_banner.visible = t != ""


func _ui_cont() -> void:
	cont(me(), couch())


func _ui_next() -> void:
	next(me(), couch())


const POST_LABELS := {"rematch": "Rematch", "repick": "New characters", "menu": "Main menu"}


## Online, after a match: both players vote. Main menu goes at once (for both);
## otherwise once both have voted, New characters beats Rematch.
func _render_post_vote(st: VBoxContainer) -> void:
	var post: Array = main.online.post
	var mine = post[me()]
	var theirs = post[1 - me()]
	var row := Phone.row()
	for v in ["rematch", "repick", "menu"]:
		var label: String = POST_LABELS[v] + (" ✓" if mine == v else "")
		var b: Button
		if v == "rematch":
			b = _primary(label, _post_vote.bind(v))
		else:
			b = Button.new()
			b.text = label
			b.custom_minimum_size = Vector2(0, 48)
			b.pressed.connect(_post_vote.bind(v))
		if theirs == v:
			b.add_theme_color_override("font_color", Style.P2 if me() == 0 else Style.P1)
		row.add_child(b)
	st.add_child(row)
	st.add_child(_info("You picked: %s   ·   Your opponent picked: %s" % [POST_LABELS.get(mine, "…"), POST_LABELS.get(theirs, "still choosing…")], Style.INK))
	if mine != null and theirs == null:
		st.add_child(_info("Waiting for your opponent. You can still change your pick."))
	elif mine != null and theirs != null:
		st.add_child(_info("Starting…"))
	st.add_child(_info("New characters wins over Rematch. Main menu ends the match for both players right away.", Style.MUTED, 14))


func _post_vote(v: String) -> void:
	if phase != "over" or main.online.post[me()] == v:
		return
	main.online.act("post", {"i": me(), "v": v})
	if v == "menu":
		main.online.leave_soon()
		main.show_menu()


## Phone: the stage while picking. The moves themselves are in the dock below.
func _render_input_phone(st: VBoxContainer) -> void:
	var i := viewer()
	if pred_step[i]:
		st.add_child(_ready_box(i))
		return
	if locked[i] != null:
		st.add_child(_info("You have locked in. Waiting for your opponent…" if online() else "Locked in", Style.INK, 20))
		return
	var col := Style.P1 if i == 0 else Style.P2
	st.add_child(_h3("Player %s: pick your move" % (i + 1) if passing() else "Pick your move", col if passing() else Style.GOLD2))
	if online():
		st.add_child(_info("Your opponent is ready." if locked[1 - i] != null else "Your opponent is choosing too."))
	elif passing():
		st.add_child(_info("Tap a move below. It stays secret until you have both picked."))
	else:
		st.add_child(_info("Tap a move below. Tap a card to read it."))
	_add_abilities(i, st)


func _ready_box(i: int) -> Control:
	var ok: bool = locked[i] != null and not pred_step[i]
	var col := Style.P1 if i == 0 else Style.P2
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(250, 120)
	p.add_theme_stylebox_override("panel", Style.box(Color(col, 0.18 if ok else 0.06), Color(col, 0.9 if ok else 0.35), 12, 2, 12))
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(v)
	if pred_step[i] and couch():
		v.add_child(_info("Predict…", Color.WHITE, 26))
		v.add_child(_info("%s is making a prediction on their phone" % _names(i)))
	elif pred_step[i]:
		v.add_child(_info("Predict…", Color.WHITE, 26))
		var K := keys_for(i)
		v.add_child(_info("Compass Needle: guess their move" if Phone.on else "Compass Needle: guess their move\n%s Rock  %s Paper  %s Scissors  %s Block\n%s no prediction" % [K.R.to_upper(), K.P.to_upper(), K.S.to_upper(), K.B.to_upper(), K.extra[0]], Style.MUTED, 14))
		var r := HFlowContainer.new()
		r.alignment = FlowContainer.ALIGNMENT_CENTER
		for o in [["R", "Rock"], ["P", "Paper"], ["S", "Scissors"], ["B", "Block"], [null, "Skip"]]:
			var b := Button.new()
			b.text = o[1]
			b.custom_minimum_size = Vector2(76, 52) if Phone.on else Vector2.ZERO
			var gk = o[0]
			b.pressed.connect(func(): lock_prediction(i, gk))
			r.add_child(b)
		v.add_child(r)
	elif ok:
		v.add_child(_info("READY", col, 28))
		v.add_child(_info("You have locked in" if online() and i == me() else "%s has locked in" % _names(i)))
		var glow: StyleBoxFlat = p.get_theme_stylebox("panel")
		glow.shadow_color = Color(col, 0.35)
		glow.shadow_size = 14
		if not _ready_prev[i]:
			Fx.defer(p, Fx.pop.bind(0.92, 0.25, false))  # web readyPop
	else:
		v.add_child(_info("…", Color.WHITE, 28))
		v.add_child(_info("You are choosing" if online() and i == me() else "%s is choosing" % _names(i)))
	_ready_prev[i] = ok
	return p


## The two revealed moves. The row is kept across re-renders of the same turn so its
## fly-in animation isn't cut short.
func _reveal_row(with_labels: bool) -> Control:
	if _reveal_cache and is_instance_valid(_reveal_cache) and _reveal_cache.get_meta("turn") == g.turn \
			and _reveal_cache.get_meta("moves") == reveal_moves:
		if with_labels:
			for k in 2:
				_reveal_cache.get_meta("labels")[k].text = reveal_moves[k][1]
		return _reveal_cache
	if _reveal_cache and is_instance_valid(_reveal_cache):
		_reveal_cache.queue_free()
	var row := HBoxContainer.new()
	row.set_meta("keep", true)
	row.set_meta("turn", g.turn)
	row.set_meta("moves", reveal_moves)
	var labels := []
	row.set_meta("labels", labels)
	_reveal_cache = row
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	var w := 150.0 if Phone.on else 220.0
	if Phone.on:
		row.add_theme_constant_override("separation", 4)
	var animate := anim_turn != g.turn
	anim_turn = g.turn
	for i in 2:
		var col := Style.P1 if i == 0 else Style.P2
		var v := VBoxContainer.new()
		# the hand sits on a soft glow in the player's colour (web: drop-shadow glow)
		var hb := Control.new()
		hb.custom_minimum_size = Vector2(w, 120)
		var glow := TextureRect.new()
		glow.texture = Fx.glow_texture()
		glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		glow.modulate = Color(col, 0.55)
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		glow.material = add
		glow.position = Vector2(w / 2 - 70, -10)
		glow.size = Vector2(140, 140)
		hb.add_child(glow)
		var hand := Style.label(reveal_moves[i][0], 84)
		hand.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hand.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hand.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hb.add_child(hand)
		v.add_child(hb)
		var ml := _info(reveal_moves[i][1] if with_labels else " ", col, 18)
		v.add_child(ml)
		labels.append(ml)
		var h := Fx.holder(v)
		h.custom_minimum_size.x = w  # both sides the same width, so VS stays in the middle
		row.add_child(h)
		if animate:
			# web inLeft / inRight: thrown in spinning from the sides
			var sgn := -1.0 if i == 0 else 1.0
			Fx.defer(v, Fx.enter.bind(Vector2(180 * sgn, 0), 30.0 * sgn, 0.6, 0.5, 0.0, Tween.TRANS_BACK))
		if i == 0:
			var vs := Style.title("VS", 40, Style.GOLD2)
			vs.add_theme_color_override("font_shadow_color", Color(1, 0.45, 0, 0.9))
			vs.add_theme_constant_override("shadow_outline_size", 9)
			vs.add_theme_constant_override("shadow_offset_y", 0)
			vs.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			vs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			vs.custom_minimum_size = Vector2(70 if Phone.on else 90, 120)
			vs.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			row.add_child(vs)
			if animate:
				Fx.defer(vs, Fx.boom.bind(0.35))
				Fx.after(vs, 0.45, func(): Fx.burst(_fx_layer, vs.get_global_rect().get_center() - _fx_layer.get_global_rect().position, 90))
	return row


func _render_ask(st: VBoxContainer) -> void:
	var p: Fighter = asking.p
	var q: Dictionary = asking.q
	var i := 0 if p == g.a else 1
	st.add_child(_h3("%s · %s" % [_names(i), p.display_name()], Style.P1 if i == 0 else Style.P2))
	if online() and i != me():
		st.add_child(_info("Your opponent is deciding (dodge, block ability or choice)…"))
		return
	var att := "%s's %s" % [q.att.display_name(), Rules.move_name(q.att, q.m)] if q.get("att") else "An attack"
	match q.kind:
		"choose":
			st.add_child(_info(q.text, Style.INK, 18))
			for o in q.options:
				var b := Button.new()
				b.text = o.label
				var ov = o.id
				b.custom_minimum_size.y = 48
				b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				b.pressed.connect(func(): answer(ov))
				st.add_child(b)
			return
		"freehit":
			st.add_child(_info("%s is defenceless. Pick your free attack:" % q.dfd.display_name(), Style.INK, 18))
			for m in Rules.BASIC:
				var lbl = p.free_hit_label(m)
				var b := _primary(lbl if lbl else "%s: %s damage" % [Rules.MOVE_NAMES[m], p.atk(m)], func(): answer(m))
				st.add_child(b)
			return
	var msg: String
	var yes: String
	var no := "Take %s damage" % q.dmg
	if q.kind == "dodge":
		if q.chance >= 1:
			var left := (" (%s left)" % p.dodges_left) if p.speed[0] == "count" else (" (then on cooldown for %s turns)" % p.speed[1])
			msg = "%s is about to hit you for %s. Spend a guaranteed dodge%s?" % [att, q.dmg, left]
			yes = "Dodge"
		else:
			var need := 20 - roundi(20 * (1 - q.chance))
			msg = "%s is about to hit you for %s. Try to dodge? %s%% (D20 roll of %s or more). If it fails you take %s." % [att, q.dmg, roundi(q.chance * 100), 21 - need, q.dmg + 10 * (q.fails + 1)]
			yes = "Roll to dodge"
	else:
		msg = "%s is about to hit you for %s. Use %s?" % [att, q.dmg, q.label]
		yes = "Use it"
	st.add_child(_info(msg, Style.INK, 18))
	var row := Phone.row()
	row.add_child(_primary(yes + Phone.key("Y"), func(): answer(true)))
	var nb := Button.new()
	nb.text = no + Phone.key("N")
	nb.custom_minimum_size = Vector2(220, 48)
	nb.pressed.connect(func(): answer(false))
	row.add_child(nb)
	st.add_child(row)


## Floating damage and healing numbers whenever a character's HP changes, with a hit burst,
## a red (or green) flash on the card and a shake (web: hpWatch + FX.float).
func _hp_watch() -> void:
	if g == null or not is_inside_tree():
		return
	var now := [g.a.hp, g.b.hp]
	if hp_prev.is_empty():
		hp_prev = now
		return
	for i in 2:
		var d: int = now[i] - hp_prev[i]
		if d == 0:
			continue
		_bars[i].set_values(players()[i].hp, players()[i].maxhp, players()[i].armor, _temp_hp(players()[i]))
		# numbers on the same side queue up 0.32 s apart so they don't overlap
		var t := Time.get_ticks_msec() / 1000.0
		var at := maxf(t, _float_at[i])
		_float_at[i] = at + 0.32
		if at > t:
			Fx.after(self, at - t, _float.bind(i, d))
		else:
			_float(i, d)
	hp_prev = now


func _card_rect(i: int) -> Rect2:
	var c: Control = _cards[i] if _cards[i] and is_instance_valid(_cards[i]) else _sides[i]
	var r := c.get_global_rect()
	r.position -= _fx_layer.get_global_rect().position
	return r


func _float(i: int, d: int) -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame  # let a fresh render lay out first
	if not is_inside_tree():
		return
	var r := _card_rect(i)
	var dmg := d < 0
	var l := Style.title(("+%s" % d) if not dmg else str(d), (30 if absi(d) < 10 else 46) if dmg else 46, Color("ff4b3a") if dmg else Color("5bff9a"))
	l.add_theme_color_override("font_outline_color", Color("2a0000") if dmg else Color("003318"))
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_shadow_color", Color(1, 0.24, 0.12, 0.8) if dmg else Color(0.24, 1, 0.55, 0.7))
	l.add_theme_constant_override("shadow_outline_size", 14)
	l.add_theme_constant_override("shadow_offset_y", 0)
	_fx_layer.add_child(l)
	l.reset_size()
	var cpos := Vector2(r.position.x + r.size.x / 2 + randf_range(-0.15, 0.15) * r.size.x, r.position.y + r.size.y * 0.42)
	l.position = cpos - l.size / 2
	l.pivot_offset = l.size / 2
	# web floatUp: pop in big, settle, drift up and fade over 1.4 s
	l.scale = Vector2.ONE * 0.4
	l.modulate.a = 0
	var base := l.position
	var tw := l.create_tween()
	tw.tween_property(l, "modulate:a", 1.0, 0.2)
	tw.parallel().tween_property(l, "scale", Vector2.ONE * 1.25, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "position", base + Vector2(0, -0.3 * l.size.y), 0.2)
	tw.tween_property(l, "scale", Vector2.ONE, 0.2)
	tw.parallel().tween_property(l, "position", base + Vector2(0, -0.4 * l.size.y), 0.2)
	tw.tween_property(l, "position", base + Vector2(0, -1.6 * l.size.y), 1.0).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 1.0).set_ease(Tween.EASE_IN)
	tw.tween_callback(l.queue_free)
	if dmg:
		Fx.burst(_fx_layer, Vector2(r.position.x + r.size.x / 2, r.position.y + r.size.y * 0.45))
		Fx.flash(_fx_layer, r, Color(1, 0.24, 0.16, 0.8), 0.5)
		Fx.shake(_sides[i])
	else:
		Fx.flash(_fx_layer, r, Color(0.35, 1, 0.6, 0.7), 0.7)


# ---------------------------------------------------------------- keyboard
func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey) or not e.pressed or e.echo or e.ctrl_pressed or e.alt_pressed or e.meta_pressed:
		return
	var k := char(e.unicode).to_lower() if e.unicode else ""
	if phase == "ask":
		if asking.q.kind in ["freehit", "choose"]:
			return
		if online() and (0 if asking.p == g.a else 1) != me():
			return
		if k == "y":
			answer(true)
		elif k == "n":
			answer(false)
		get_viewport().set_input_as_handled()
		return
	if e.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		match phase:
			"choices":
				if not (online() and cready[me()]):
					_ui_cont()
			"freehit":
				do_free_hit()
			"reveal":
				if not (online() and nready[me()]):
					_ui_next()
		return
	if phase != "input" or k == "":
		return
	for i in 2:
		if not can_control(i):
			continue
		var K := keys_for(i)
		if pred_step[i]:
			var gm := {K.R: "R", K.P: "P", K.S: "S", K.B: "B"}
			if gm.has(k):
				lock_prediction(i, gm[k])
				get_viewport().set_input_as_handled()
				return
			if k == K.extra[0]:
				lock_prediction(i, null)
				get_viewport().set_input_as_handled()
				return
			continue
		var kmap := key_map(players()[i], i)
		if kmap.has(k):
			lock_move(i, kmap[k])
			get_viewport().set_input_as_handled()
			return


func _exit_tree() -> void:
	if _reveal_cache and is_instance_valid(_reveal_cache) and not _reveal_cache.is_inside_tree():
		_reveal_cache.free()
