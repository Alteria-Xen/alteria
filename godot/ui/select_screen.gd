## Character select: grouped grid on the left, the selected card's details on the right.
class_name SelectScreen
extends Control

const GROUPS := ["Standard", "Power", "Technical", "Speed"]
const SPEED_NOTE := "Every time an attack would hit you, you choose whether to dodge (or spend a guaranteed dodge). Dodges are only offered against attacks, not ability or status damage."

var main
var who: int
var sel := ""
var sel_skin := 0
var _grid_box: VBoxContainer
var _scroll: ScrollContainer
var _detail: VBoxContainer
var _pick_btn: Button
var _search: LineEdit
var _tiles := {}
var _tile_cards := {}  # id -> its CardView
var _sheet: Control  # phone: the selected card, full screen over the list


var _hovered := ""


func _init(m, w: int) -> void:
	main = m
	who = w


static func pickable() -> Array:
	var ids := Cards.ids().filter(func(id):
		var c := Cards.get_card(id)
		return not c.get("form", false) and not c.get("hidden", false))
	ids.sort_custom(func(a, b): return Cards.get_card(a).name.naturalnocasecmp_to(Cards.get_card(b).name) < 0)
	return ids


func _ready() -> void:
	if Phone.on:
		_build_phone()
		return
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	add_child(root)

	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", Style.box(Style.GLASS, Color.TRANSPARENT, 0, 0, 12))
	root.add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	bar.add_child(row)
	var back := Button.new()
	back.text = "← Leave game" if main.mode == "online" else "← Menu"
	back.pressed.connect(main.show_menu)
	row.add_child(back)
	var title := Style.title(_title_text(), 26, Style.P1 if who == 0 else Style.P2)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	_search = LineEdit.new()
	_search.placeholder_text = "Search…"
	_search.custom_minimum_size.x = 240
	_search.text_changed.connect(func(_t): _render_grid())
	row.add_child(_search)
	var rnd := Button.new()
	rnd.text = "🎲 Random"
	rnd.pressed.connect(func():
		var ids := pickable()
		_select(ids[randi() % ids.size()], 0))
	row.add_child(rnd)
	_pick_btn = Style.gold_button("Pick")
	_pick_btn.custom_minimum_size = Vector2(160, 44)
	_pick_btn.disabled = true
	_pick_btn.pressed.connect(_confirm)
	row.add_child(_pick_btn)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	var m := MarginContainer.new()
	m.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for k in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		m.add_theme_constant_override(k, 16)
	m.add_child(body)
	root.add_child(m)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(_scroll)
	_grid_box = VBoxContainer.new()
	_grid_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid_box.add_theme_constant_override("separation", 14)
	_scroll.add_child(_grid_box)

	var dp := PanelContainer.new()
	dp.custom_minimum_size.x = 460
	body.add_child(dp)
	var ds := ScrollContainer.new()
	ds.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dp.add_child(ds)
	_detail = VBoxContainer.new()
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.add_theme_constant_override("separation", 10)
	ds.add_child(_detail)
	_detail.add_child(Style.label("Click a card to see it. Double-click to pick.", 16, Style.MUTED))

	_render_grid()


func _title_text() -> String:
	if main.mode == "online":
		return "Pick your character"
	if main.vs_ai() and who == 1:
		return "Pick the AI's character"
	return "Player %s: pick a character" % (who + 1)


## Phone: the list fills the screen; tapping a card opens it on a sheet with the Pick button.
func _build_phone() -> void:
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 8)
	add_child(root)
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", Style.box(Style.GLASS, Color.TRANSPARENT, 0, 0, 10))
	root.add_child(bar)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	bar.add_child(col)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	var back := Button.new()
	back.text = "←"
	back.custom_minimum_size = Vector2(52, 44)
	back.pressed.connect(main.go_back)
	row.add_child(back)
	var title := Style.title(_title_text(), 21, Style.P1 if who == 0 else Style.P2)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(title)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 12)
	col.add_child(row2)
	_search = LineEdit.new()
	_search.placeholder_text = "Search…"
	_search.custom_minimum_size.y = 44
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.text_changed.connect(func(_t): _render_grid())
	row2.add_child(_search)
	var rnd := Button.new()
	rnd.text = "🎲 Random"
	rnd.pressed.connect(func():
		var ids := pickable()
		_select(ids[randi() % ids.size()], 0))
	row2.add_child(rnd)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(_scroll)
	_grid_box = VBoxContainer.new()
	_grid_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid_box.add_theme_constant_override("separation", 10)
	_scroll.add_child(_grid_box)

	_sheet = ColorRect.new()
	_sheet.color = Color(0.04, 0.03, 0.094)
	_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sheet.visible = false
	add_child(_sheet)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for k in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		m.add_theme_constant_override(k, 14)
	_sheet.add_child(m)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 12)
	m.add_child(sv)
	var ds := ScrollContainer.new()
	ds.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ds.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sv.add_child(ds)
	_detail = VBoxContainer.new()
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.add_theme_constant_override("separation", 10)
	ds.add_child(_detail)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	sv.add_child(buttons)
	var close := Button.new()
	close.text = "← All cards"
	close.custom_minimum_size = Vector2(130, 56)
	close.pressed.connect(close_sheet)
	buttons.add_child(close)
	_pick_btn = Style.gold_button("Pick")
	_pick_btn.custom_minimum_size = Vector2(160, 56)
	_pick_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pick_btn.pressed.connect(_confirm)
	buttons.add_child(_pick_btn)

	_render_grid.call_deferred()  # after layout, which decides the number of columns


## Closes the card sheet. Returns false if it wasn't open (then "back" leaves the screen).
func close_sheet() -> bool:
	var was := _sheet != null and _sheet.visible
	if was:
		_sheet.visible = false
	return was


func _phone_tile(id: String) -> Button:
	var c := Cards.get_card(id)
	var tile := Button.new()
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.custom_minimum_size = Vector2(0, 232)
	_style_tile(tile, id)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	v.add_theme_constant_override("separation", 3)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(v)
	var cv := CardView.new()
	cv.custom_minimum_size.y = 180
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(cv)
	var nm := Style.label(c.name, 14)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.max_lines_visible = 2
	nm.add_theme_constant_override("line_spacing", -4)
	nm.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(nm)
	tile.pressed.connect(func(): _select(id, sel_skin if id == sel else 0))
	_tiles[id] = tile
	_tile_cards[id] = cv
	_art_queue.append(id)
	return tile


## Phone: loads the pictures of the list one per frame, so the screen opens at once.
var _art_queue: Array[String] = []

func _process(_delta: float) -> void:
	if not _art_queue.is_empty():
		var id: String = _art_queue.pop_front()
		_tile_cards[id].show_card(id, sel_skin if id == sel else 0)


func _render_grid() -> void:
	for c in _grid_box.get_children():
		c.queue_free()
	_tiles.clear()
	_tile_cards.clear()
	_art_queue.clear()
	var q := _search.text.strip_edges().to_lower()
	var ids := pickable()
	var groups: Array = GROUPS.duplicate()
	for id in ids:
		var cls: String = Cards.get_card(id)["class"]
		if not cls in groups:
			groups.append(cls)
	for cls in groups:
		var in_group := ids.filter(func(id):
			var c := Cards.get_card(id)
			if c["class"] != cls:
				return false
			var alt := Cards.skin_art(id, 1)
			return q == "" or c.name.to_lower().contains(q) or (not alt.is_empty() and alt.name.to_lower().contains(q)))
		if in_group.is_empty():
			continue
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 12)
		var col: Color = Style.CLASS_COLORS.get(cls, Color("8a74c9"))
		var badge := PanelContainer.new()
		badge.add_theme_stylebox_override("panel", Style.box(col, col.lightened(0.4), 8, 2, 6))
		badge.add_child(Style.title(cls.to_upper(), 18, Color.WHITE))
		head.add_child(badge)
		head.add_child(Style.label("%s character%s" % [in_group.size(), "" if in_group.size() == 1 else "s"], 14, Style.MUTED))
		# each class sits on its own dark glass panel (web .group)
		var group := PanelContainer.new()
		group.add_theme_stylebox_override("panel", Style.box(Color(0.04, 0.03, 0.094, 0.62), Color(1, 1, 1, 0.08), 14, 1, 12))
		var gv := VBoxContainer.new()
		gv.add_theme_constant_override("separation", 10)
		group.add_child(gv)
		gv.add_child(head)
		_grid_box.add_child(group)
		if Phone.on:
			var grid := GridContainer.new()
			grid.columns = maxi(3, int(size.x / 160))
			grid.add_theme_constant_override("h_separation", 8)
			grid.add_theme_constant_override("v_separation", 8)
			gv.add_child(grid)
			for id in in_group:
				grid.add_child(_phone_tile(id))
			continue
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 10)
		flow.add_theme_constant_override("v_separation", 10)
		gv.add_child(flow)
		for id in in_group:
			flow.add_child(_tile(id))


func _tile(id: String) -> Control:
	var c := Cards.get_card(id)
	var tile := PanelContainer.new()
	tile.custom_minimum_size = Vector2(128, 0)
	tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_tile(tile, id)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(v)
	var cv := CardView.new(id, sel_skin if id == sel else 0)
	cv.custom_minimum_size = Vector2(116, 164)
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cv.foil = 0.6
	v.add_child(cv)
	var alt := Cards.skin_art(id, 1)
	var nm := Style.label(c.name, 13, Style.INK)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.custom_minimum_size.x = 116
	v.add_child(nm)
	if not alt.is_empty() and alt.name != c.name:
		var an := Style.label(alt.name, 11, Style.MUTED)
		an.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(an)
	var e = c.get("element")
	if e and Style.ELEM_ICON.has(e):
		var badge := Style.label(Style.ELEM_ICON[e], 16)
		badge.position = Vector2(6, 4)
		badge.tooltip_text = e
		tile.add_child(badge)
	tile.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_select(id, sel_skin if id == sel else 0)
			if ev.double_click:
				_confirm())
	# hover: lift, grow a little and glow gold (web: .tile:hover)
	tile.mouse_entered.connect(func():
		_hovered = id
		_style_tile(tile, id)
		tile.z_index = 1
		Fx.center_pivot(tile)
		tile.create_tween().tween_property(tile, "scale", Vector2.ONE * 1.04, 0.12))
	tile.mouse_exited.connect(func():
		if _hovered == id:
			_hovered = ""
		_style_tile(tile, id)
		tile.z_index = 0
		tile.create_tween().tween_property(tile, "scale", Vector2.ONE, 0.12))
	_tiles[id] = tile
	_tile_cards[id] = cv
	return tile


func _style_tile(tile: Control, id: String) -> void:
	var border := Color("2c2650")
	var bw := 2
	var glow := Color.TRANSPARENT
	var glow_size := 0
	if id == sel:
		border = Style.GOLD2
		bw = 3
		glow = Color(0.95, 0.76, 0.31, 0.7)
		glow_size = 14
	elif main.picks[0] == id:
		border = Style.P1
	if id == _hovered and id != sel:
		border = Style.GOLD2
		glow = Color(0.95, 0.76, 0.31, 0.45)
		glow_size = 10
	var b := Style.box(Color("120f24"), border, 10, bw, 6)
	b.shadow_color = glow if glow_size else Color(0, 0, 0, 0.45)
	b.shadow_size = glow_size if glow_size else 6
	b.shadow_offset = Vector2.ZERO if glow_size else Vector2(0, 4)
	if tile is Button:
		for s in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			tile.add_theme_stylebox_override(s, b)
	else:
		tile.add_theme_stylebox_override("panel", b)


func _select(id: String, skin: int) -> void:
	var old := sel
	sel = id
	sel_skin = skin
	_pick_btn.disabled = false
	for k in [old, id]:
		if _tiles.has(k):
			_style_tile(_tiles[k], k)
			var cv: CardView = _tile_cards[k]
			cv.show_card(k, sel_skin if k == sel else 0)
	_render_detail()
	if _sheet:
		_sheet.visible = true


func _render_detail() -> void:
	for c in _detail.get_children():
		c.queue_free()
	var c := Cards.get_card(sel)
	var alt := Cards.skin_art(sel, sel_skin)
	_detail.add_child(Style.title(alt.name if not alt.is_empty() else c.name, 26, Style.GOLD1))
	var skins: Array = c.get("skins", [])
	if not skins.is_empty():
		var row := HFlowContainer.new()
		var opts := [[0, "Standard art"]]
		for i in skins.size():
			opts.append([i + 1, ("Alt art: " + skins[i].name) if i == 0 else skins[i].get("label", skins[i].name)])
		for o in opts:
			var b := Button.new()
			b.text = o[1]
			b.toggle_mode = true
			b.button_pressed = sel_skin == o[0]
			var k: int = o[0]
			b.pressed.connect(func(): _select(sel, k))
			row.add_child(b)
		_detail.add_child(row)
	var cv := CardView.new(sel, sel_skin)
	cv.custom_minimum_size = Vector2(0, 520)
	cv.foil = 1.0
	cv.idle_sway = true
	cv.set_element(c.get("element"))
	cv.clicked.connect(func(): main.zoom(sel, sel_skin))
	cv.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_detail.add_child(cv)
	var text := Style.label(c.text, 15)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.add_child(text)
	var notes := []
	if c.get("note"):
		notes.append(c.note)
	if c.get("dodge"):
		notes.append(SPEED_NOTE)
	if not notes.is_empty():
		var n := Style.label("In this version: " + " ".join(notes), 14, Style.GOLD1)
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_detail.add_child(n)
	var forms: Array = c.get("forms", [])
	if not forms.is_empty():
		_detail.add_child(Style.label("Other forms (%s to enlarge):" % ("tap" if Phone.on else "click"), 14, Style.MUTED))
		var fr := HFlowContainer.new()
		fr.add_theme_constant_override("h_separation", 8)
		for f in forms:
			var fv := CardView.new(f, sel_skin if not Cards.skin_art(f, sel_skin).is_empty() else 0)
			fv.custom_minimum_size = Vector2(96, 136)
			fv.tooltip_text = Cards.get_card(f).name
			fv.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			var fid: String = f
			fv.clicked.connect(func(): main.zoom(fid, sel_skin))
			fr.add_child(fv)
		_detail.add_child(fr)


func _confirm() -> void:
	if sel == "":
		return
	if main.mode == "online":
		_pick_btn.disabled = true
		main.online.pick_char(sel, sel_skin)
		return
	main.picks[who] = sel
	main.skins[who] = sel_skin
	if who == 0:
		main.start_select(1)
	else:
		main.start_battle()


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.keycode in [KEY_ENTER, KEY_KP_ENTER] and sel != "":
		_confirm()
