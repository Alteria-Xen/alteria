## Online with a friend: create a room (and share its code) or join one with a code.
## Also the "waiting for your opponent" screen after you pick your character.
class_name OnlineScreen
extends Control

var main
var online: Online
var waiting := false
var _status: Label
var _code_box: VBoxContainer
var _code: Label
var _form: VBoxContainer
var _join_code: LineEdit


func _init(m, w := false) -> void:
	main = m
	online = m.online
	waiting = w


func _ready() -> void:
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	add_child(root)

	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", Style.box(Style.GLASS, Color.TRANSPARENT, 0, 0, 10))
	root.add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	bar.add_child(row)
	var back := Button.new()
	back.text = "← Leave game" if waiting else "← Menu"
	back.pressed.connect(main.go_back if Phone.on else main.show_menu)
	row.add_child(back)
	var t := Style.title("Online with a friend", 21 if Phone.on else 26)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(t)

	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if Phone.on:
		center.size_flags_vertical = Control.SIZE_FILL  # at the top, so the phone's keyboard doesn't cover the code field
	root.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(448 if Phone.on else 620, 0)
	panel.add_theme_stylebox_override("panel", Style.box(Color(0.07, 0.063, 0.15, 0.92), Style.EDGE, 16, 1, 18 if Phone.on else 28))
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	panel.add_child(v)

	if waiting:
		var picked: String = main.picks[online.me]
		if picked != "":
			var cv := CardView.new(picked, main.skins[online.me])
			cv.custom_minimum_size = Vector2(0, 340)
			cv.foil = 1.0
			cv.idle_sway = true
			cv.set_element(Cards.get_card(picked).get("element"))
			v.add_child(cv)
		_status = _center_label("Waiting for your opponent to pick…", 20, Style.INK)
		v.add_child(_status)
		online.status.connect(_on_status)
		return

	var help := Style.label("Each of you plays on your own %s, no account needed. One of you creates a room and sends the code; the other types it in. Each of you picks your own character, and moves stay hidden until both are locked in." % ("device (another phone, or the game on a computer)" if Phone.on else "computer"), 17, Style.INK)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(help)

	_form = VBoxContainer.new()
	_form.add_theme_constant_override("separation", 16)
	v.add_child(_form)
	var create := Style.gold_button("Create a room", "You get a code to send your friend")
	create.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	create.pressed.connect(func(): online.create())
	_form.add_child(create)
	_form.add_child(_center_label("or join your friend's room", 16, Style.MUTED))
	var jr := HBoxContainer.new()
	jr.alignment = BoxContainer.ALIGNMENT_CENTER
	jr.add_theme_constant_override("separation", 10)
	_join_code = LineEdit.new()
	_join_code.placeholder_text = "Room code"
	_join_code.custom_minimum_size = Vector2(170 if Phone.on else 220, 48)
	_join_code.max_length = 12
	_join_code.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_join_code.add_theme_font_size_override("font_size", 24)
	_join_code.text_submitted.connect(func(_t): _join())
	jr.add_child(_join_code)
	var paste := Button.new()
	paste.text = "Paste"
	paste.tooltip_text = "Paste the code (or the whole message) your friend sent"
	paste.custom_minimum_size = Vector2(0, 48)
	paste.pressed.connect(func():
		var c := _find_code(DisplayServer.clipboard_get())
		if c != "":
			_join_code.text = c.to_upper())
	jr.add_child(paste)
	var jb := Button.new()
	jb.text = "Join"
	jb.custom_minimum_size = Vector2(84 if Phone.on else 110, 48)
	jb.pressed.connect(_join)
	jr.add_child(jb)
	_form.add_child(jr)

	# shown once a room is created
	_code_box = VBoxContainer.new()
	_code_box.add_theme_constant_override("separation", 10)
	_code_box.visible = false
	v.add_child(_code_box)
	_code_box.add_child(_center_label("Send this code to your friend:", 17, Style.MUTED))
	_code = Style.title("", 64, Style.GOLD1)
	_code.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_code_box.add_child(_code)
	var copy := Button.new()
	copy.text = "Copy an invite message"
	copy.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	copy.pressed.connect(func():
		DisplayServer.clipboard_set("Join my Alteria game! Room code: %s (Menu → Online With A Friend → paste)" % online.code.to_upper())
		copy.text = "Copied ✓")
	_code_box.add_child(copy)
	if Phone.on:
		_code_box.add_child(_center_label("After sending it, come back here and keep this screen open. Your friend can only join while it is showing.", 16, Style.INK))

	_status = _center_label("", 16, Style.MUTED)
	v.add_child(_status)
	online.status.connect(_on_status)
	online.changed.connect(_refresh)
	# a code already on the clipboard (e.g. from an invite message) fills itself in
	var c0 := _find_code(DisplayServer.clipboard_get())
	if c0 != "":
		_join_code.text = c0.to_upper()
	_refresh()


func _center_label(text: String, sz: int, col: Color) -> Label:
	var l := Style.label(text, sz, col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## Finds a room code in pasted text: "ABCDE", or an invite message with "code: ABCDE".
static func _find_code(text: String) -> String:
	var re := RegEx.new()
	re.compile("(?i)code:?\\s*([a-z0-9]{4,8})\\b")
	var m := re.search(text)
	if m:
		return m.get_string(1)
	var t := text.strip_edges()
	re.compile("^[A-Za-z0-9]{4,8}$")
	return t if re.search(t) else ""


func _join() -> void:
	var c := _join_code.text.strip_edges().to_lower()
	var re := RegEx.new()
	re.compile("[^a-z0-9]")
	c = re.sub(c, "", true)
	if c.length() < 4:
		_on_status("Type the code your friend gave you.", true)
		return
	online.join(c)


func _on_status(text: String, bad: bool) -> void:
	if not is_inside_tree() or _status == null:
		return
	_status.text = text
	_status.add_theme_color_override("font_color", Style.BAD if bad else (Style.INK if waiting else Style.MUTED))


func _refresh() -> void:
	if not is_inside_tree() or waiting:
		return
	var hosting := online.on and online.role == "host"
	_code_box.visible = hosting
	_form.visible = not online.on
	if hosting:
		_code.text = online.code.to_upper()
