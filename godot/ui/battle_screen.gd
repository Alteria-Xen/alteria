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
var asking := {}  # {p, q, prev}
var reveal_moves = null
var pending_result = null
var result = null
var turn_log_start := 0
var anim_turn := 0
var hp_prev := []

var _sides: Array[PanelContainer] = []
var _side_boxes: Array[VBoxContainer] = []
var _bars: Array[HpBar] = []
var _stage: VBoxContainer
var _log: RichTextLabel
var _turn_label: Label
var _fx_layer: Control


func _init(m) -> void:
	main = m


func is_ai(i: int) -> bool:
	return main.vs_ai() and i == 1


func players() -> Array:
	return [g.a, g.b]


func keys_for(i: int) -> Dictionary:
	return P1KEYS if i == 0 else P2KEYS


func _ready() -> void:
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
	back.text = "← Characters"
	back.pressed.connect(func():
		main.picks = ["", ""]
		main.start_select(0))
	row.add_child(back)
	var mode_txt: String
	match main.mode:
		"pvp":
			mode_txt = "Two players · P1 keys A S D F · P2 keys J K L ;"
		_:
			mode_txt = "Vs AI%s · your keys A S D F, or click a move" % (" (easy)" if main.mode == "aieasy" else "")
	var ml := Style.label(mode_txt, 15, Style.MUTED)
	ml.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(ml)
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

	_fx_layer = Control.new()
	_fx_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fx_layer)

	start()


func start() -> void:
	_log.clear()
	g = Game.new(main.picks[0], main.picks[1], false, main.vs_ai(), main.skins)
	for l in g.logs:
		_add_log(l.s, l.kind)
	g.logged.connect(_add_log)
	g.asker = self
	g.roller = self
	hp_prev = []
	anim_turn = 0
	result = null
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


func pick_choice(i: int, id: String) -> void:
	if phase != "choices":
		return
	players()[i].choose(id)
	if required(0).is_empty() and required(1).is_empty():
		after_choices()
	else:
		render()


func use_ability(i: int, id: String) -> void:
	if phase != "input" or locked[i] != null or pred_step[i]:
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
	check_both_locked()


func lock_prediction(i: int, guess) -> void:
	if not pred_step[i]:
		return
	preds[i] = guess
	pred_step[i] = false
	check_both_locked()


func check_both_locked() -> void:
	render()
	if locked[0] != null and locked[1] != null and not pred_step[0] and not pred_step[1]:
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
	phase = asking.prev
	asking = {}
	render()
	answered.emit(v)


## Called by the game for a D20 dodge roll: shows the die, then the result.
func on_roll(info: Dictionary) -> void:
	render()
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", Style.box(Color(0.05, 0.04, 0.1, 0.95), Style.GOLD2, 16, 2, 20))
	var v := VBoxContainer.new()
	box.add_child(v)
	var title := Style.title("%s tries to dodge (%s%%)" % [info.who.display_name(), roundi(info.chance * 100)], 20, Style.GOLD1)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var num := Style.title("?", 72, Color.WHITE)
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(num)
	var need := Style.label("Needs %s or more" % info.need, 16, Style.MUTED)
	need.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(need)
	_fx_layer.add_child(box)
	box.reset_size()
	box.position = (size - box.size) / 2
	for k in 12:
		num.text = str(1 + randi() % 20)
		await get_tree().create_timer(0.05 + k * 0.006).timeout
	num.text = str(info.roll)
	num.add_theme_color_override("font_color", Style.GOOD if info.ok else Style.BAD)
	need.text = "Dodged!" if info.ok else "Failed"
	var tw := create_tween()
	num.pivot_offset = num.size / 2
	tw.tween_property(num, "scale", Vector2(1.3, 1.3), 0.1)
	tw.tween_property(num, "scale", Vector2.ONE, 0.15)
	await get_tree().create_timer(0.9).timeout
	box.queue_free()


# ---------------------------------------------------------------- drawing
func render() -> void:
	if not is_inside_tree():
		return
	_turn_label.text = "Turn %s" % g.turn
	for i in 2:
		_render_side(i)
	_render_stage()
	_hp_watch()


func _clear(c: Node) -> void:
	for ch in c.get_children():
		if not ch is HpBar:
			ch.queue_free()
		else:
			c.remove_child(ch)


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
	return not is_ai(i)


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
	out.append([txt, Style.GOOD if good else Style.BAD])
	if p.no_dodge and p.speed != null:
		out.append(["No dodge %s" % p.no_dodge, Style.BAD])
	for st in Rules.STATUSES:
		if p.get(st) > 0:
			out.append(["%s %s %s" % [Style.STATUS_ICON.get(st, ""), Rules.STATUS_NAMES[st], p.get(st)], Style.STATUS_COLORS[st]])
	if p.cursed:
		out.append(["Cursed: %s" % Rules.MOVE_NAMES[p.cursed], Style.BAD])
	for m in p.disabled:
		out.append(["%s disabled %s" % [Rules.MOVE_NAMES[m], p.disabled[m]], Style.BAD])
	if p.extra_taken:
		out.append(["+%s taken" % p.extra_taken, Style.BAD])
	if p.dmg_reduction:
		out.append(["-%s taken" % p.dmg_reduction, Style.GOOD])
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
		out.append(["❄️ Frost %s/3: %s" % [p.frost_stacks, ", ".join(PackedStringArray(fx))], Style.STATUS_COLORS.frost])
	if p.card.get("chaos", false):
		out.append(["Chaos: no Holy or Blacken", Style.GOLD1])
	if not p.ab() and not p.unnegatable():
		out.append(["Abilities off", Style.BAD])
	return out


func _render_side(i: int) -> void:
	var p: Fighter = players()[i]
	var box := _side_boxes[i]
	_clear(box)
	var col := Style.P1 if i == 0 else Style.P2
	_sides[i].add_theme_stylebox_override("panel", Style.box(Style.GLASS, Color(col, 0.55), 14, 2, 12))
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	var tag := PanelContainer.new()
	tag.add_theme_stylebox_override("panel", Style.box(col, Color.TRANSPARENT, 6, 0, 4))
	tag.add_child(Style.label("AI" if is_ai(i) else "P%s" % (i + 1), 15, Color("0c0a18")))
	head.add_child(tag)
	var nm := Style.title(p.display_name(), 22, Style.GOLD1)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(nm)
	box.add_child(head)

	var cv := CardView.new(p.card_id, 0 if p.borrowed else p.skin)
	cv.custom_minimum_size = Vector2(0, 300)
	cv.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var cid := p.card_id
	var csk: int = 0 if p.borrowed else p.skin
	cv.clicked.connect(func(): main.zoom(cid, csk))
	box.add_child(cv)
	_bars[i].set_values(p.hp, p.maxhp, p.armor, _temp_hp(p))
	box.add_child(_bars[i])

	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 6)
	chips.add_theme_constant_override("v_separation", 6)
	for c in side_chips(p):
		chips.add_child(Style.chip(c[0], c[1]))
	box.add_child(chips)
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
	var can_click: bool = phase == "input" and locked[i] == null and can_control(i) and not pred_step[i]
	for m in shown:
		var on: bool = m in avail
		var k = null
		for kk in kmap:
			if kmap[kk] == m:
				k = kk
		var dmg := ""
		if not (m == "B" or (m.length() == 2 and m[0] == "B") or m == "C"):
			dmg = " + ".join(PackedStringArray(p.hands(m).map(func(h): return str(p.atk(h)))))
		var b := Button.new()
		b.text = "%s %s%s%s" % [Rules.move_icon(p, m), Rules.move_name(p, m), ("  " + dmg) if dmg else "", ("  [%s]" % k.to_upper()) if on and k and can_control(i) else ""]
		b.disabled = not on or not can_click
		b.custom_minimum_size = Vector2(120, 44)
		var mm: String = m
		b.pressed.connect(func(): lock_move(i, mm))
		mv.add_child(b)
	box.add_child(mv)

	# optional start-of-turn abilities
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
				st.add_child(_info("%s · %s" % [_names(i), players()[i].display_name()], Style.P1 if i == 0 else Style.P2, 18))
				for c in ch:
					var b := _choice_button(c)
					var cid: String = c.id
					b.pressed.connect(func(): pick_choice(i, cid))
					st.add_child(b)
			st.add_child(_primary("Continue to moves  [Space]", after_choices))
		"ask":
			_render_ask(st)
		"resolving":
			if reveal_moves:
				st.add_child(_reveal_row(false))
			st.add_child(_h3("Resolving…"))
		"freehit":
			var v := 0 if g.a.vulnerable else 1
			st.add_child(_h3("%s is defenceless this turn" % _names(v)))
			st.add_child(_info("%s gets a free hit with their strongest attack." % _names(1 - v)))
			st.add_child(_primary("Resolve  [Space]", do_free_hit))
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
				var banner := Style.title(txt, 52, Style.GOLD2)
				banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				banner.add_theme_color_override("font_outline_color", Color("3a1a05"))
				banner.add_theme_constant_override("outline_size", 8)
				st.add_child(banner)
				banner.pivot_offset = Vector2(300, 30)
				banner.scale = Vector2(0.6, 0.6)
				create_tween().tween_property(banner, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				var row := HBoxContainer.new()
				row.alignment = BoxContainer.ALIGNMENT_CENTER
				row.add_theme_constant_override("separation", 12)
				var re := _primary("Rematch", rematch)
				row.add_child(re)
				var nc := Button.new()
				nc.text = "New characters"
				nc.pressed.connect(func():
					main.picks = ["", ""]
					main.start_select(0))
				row.add_child(nc)
				var mm := Button.new()
				mm.text = "Menu"
				mm.pressed.connect(main.show_menu)
				row.add_child(mm)
				st.add_child(row)
				reveal_moves = null
			else:
				st.add_child(_primary("Next turn  [Space]", continue_reveal))


func _ready_box(i: int) -> Control:
	var ok: bool = locked[i] != null and not pred_step[i]
	var col := Style.P1 if i == 0 else Style.P2
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(250, 120)
	p.add_theme_stylebox_override("panel", Style.box(Color(col, 0.18 if ok else 0.06), Color(col, 0.9 if ok else 0.35), 12, 2, 12))
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(v)
	if pred_step[i]:
		v.add_child(_info("Predict…", Color.WHITE, 26))
		var K := keys_for(i)
		v.add_child(_info("Compass Needle: guess their move\n%s Rock  %s Paper  %s Scissors  %s Block\n%s no prediction" % [K.R.to_upper(), K.P.to_upper(), K.S.to_upper(), K.B.to_upper(), K.extra[0]], Style.MUTED, 14))
		var r := HFlowContainer.new()
		for o in [["R", "Rock"], ["P", "Paper"], ["S", "Scissors"], ["B", "Block"], [null, "Skip"]]:
			var b := Button.new()
			b.text = o[1]
			var gk = o[0]
			b.pressed.connect(func(): lock_prediction(i, gk))
			r.add_child(b)
		v.add_child(r)
	elif ok:
		v.add_child(_info("READY", col, 28))
		v.add_child(_info("%s has locked in" % _names(i)))
	else:
		v.add_child(_info("…", Color.WHITE, 28))
		v.add_child(_info("%s is choosing" % _names(i)))
	return p


func _reveal_row(with_labels: bool) -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 40)
	var animate := anim_turn != g.turn
	anim_turn = g.turn
	for i in 2:
		var v := VBoxContainer.new()
		var hand := Style.label(reveal_moves[i][0], 72)
		hand.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(hand)
		if with_labels:
			v.add_child(_info(reveal_moves[i][1], Style.P1 if i == 0 else Style.P2, 18))
		row.add_child(v)
		if animate:
			v.modulate.a = 0
			var tw := create_tween()
			tw.tween_property(v, "modulate:a", 1.0, 0.25)
		if i == 0:
			var vs := Style.title("VS", 40, Style.GOLD2)
			row.add_child(vs)
	return row


func _render_ask(st: VBoxContainer) -> void:
	var p: Fighter = asking.p
	var q: Dictionary = asking.q
	var i := 0 if p == g.a else 1
	st.add_child(_h3("%s · %s" % [_names(i), p.display_name()], Style.P1 if i == 0 else Style.P2))
	var att := "%s's %s" % [q.att.display_name(), Rules.move_name(q.att, q.m)] if q.get("att") else "An attack"
	match q.kind:
		"choose":
			st.add_child(_info(q.text, Style.INK, 18))
			for o in q.options:
				var b := Button.new()
				b.text = o.label
				var ov = o.id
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
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	row.add_child(_primary(yes + "  [Y]", func(): answer(true)))
	var nb := Button.new()
	nb.text = no + "  [N]"
	nb.custom_minimum_size = Vector2(220, 48)
	nb.pressed.connect(func(): answer(false))
	row.add_child(nb)
	st.add_child(row)


## Floating damage and healing numbers whenever a character's HP changes.
func _hp_watch() -> void:
	var now := [g.a.hp, g.b.hp]
	if hp_prev.is_empty():
		hp_prev = now
		return
	for i in 2:
		var d: int = now[i] - hp_prev[i]
		if d == 0:
			continue
		var side := _sides[i]
		var l := Style.title(("+%s" % d) if d > 0 else str(d), 56 if absi(d) >= 10 else 40, Style.GOOD if d > 0 else Color("ff5a5a"))
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		l.add_theme_constant_override("outline_size", 8)
		_fx_layer.add_child(l)
		var start := side.global_position + Vector2(side.size.x / 2 - 40, 200) - global_position
		l.position = start
		var tw := create_tween().set_parallel()
		tw.tween_property(l, "position", start + Vector2(0, -90), 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(l, "modulate:a", 0.0, 1.1).set_delay(0.4)
		tw.chain().tween_callback(l.queue_free)
		var flash := Color(1.6, 0.6, 0.6) if d < 0 else Color(0.7, 1.5, 0.8)
		side.modulate = flash
		create_tween().tween_property(side, "modulate", Color.WHITE, 0.5)
		if d < 0:
			_shake(side)
	hp_prev = now


func _shake(c: Control) -> void:
	var base := c.position
	var tw := create_tween()
	for k in 5:
		tw.tween_property(c, "position", base + Vector2(randf_range(-8, 8), randf_range(-4, 4)), 0.04)
	tw.tween_property(c, "position", base, 0.05)


# ---------------------------------------------------------------- keyboard
func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey) or not e.pressed or e.echo or e.ctrl_pressed or e.alt_pressed or e.meta_pressed:
		return
	var k := char(e.unicode).to_lower() if e.unicode else ""
	if phase == "ask":
		if asking.q.kind in ["freehit", "choose"]:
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
				after_choices()
			"freehit":
				do_free_hit()
			"reveal":
				continue_reveal()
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
