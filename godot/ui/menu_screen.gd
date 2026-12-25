## The main menu.
class_name MenuScreen
extends Control

var main
var _buttons: Array[Button] = []


func _init(m) -> void:
	main = m


func _ready() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(col)

	var crest := Style.label("⚔", 46, Style.GOLD2)
	crest.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crest.add_theme_color_override("font_shadow_color", Color(1, 0.42, 0, 0.8))
	crest.add_theme_constant_override("shadow_outline_size", 5)
	crest.add_theme_constant_override("shadow_offset_y", 0)
	col.add_child(Fx.holder(crest))
	# the crest bobs and its glow breathes (web: crest 3s)
	var bob := crest.create_tween().set_loops()
	bob.tween_property(crest, "position:y", -4.0, 1.5).set_trans(Tween.TRANS_SINE)
	bob.parallel().tween_property(crest, "theme_override_colors/font_shadow_color", Color(1, 0.7, 0.28, 0.95), 1.5).set_trans(Tween.TRANS_SINE)
	bob.tween_property(crest, "position:y", 0.0, 1.5).set_trans(Tween.TRANS_SINE)
	bob.parallel().tween_property(crest, "theme_override_colors/font_shadow_color", Color(1, 0.42, 0, 0.8), 1.5).set_trans(Tween.TRANS_SINE)
	var fs := 76 if Phone.on else 96
	var logo := Style.title("ALTERIA", fs, Color.WHITE)
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.add_theme_color_override("font_outline_color", Color("3a1a05"))
	logo.add_theme_constant_override("outline_size", 10)
	logo.add_theme_color_override("font_shadow_color", Color(1, 0.55, 0.15, 0.55))
	logo.add_theme_constant_override("shadow_outline_size", 24)
	logo.material = ShaderMaterial.new()
	logo.material.shader = preload("res://ui/gold_text.gdshader")
	logo.material.set_shader_parameter("shine", -1.0)
	# the gradient runs from the top of the capitals to the baseline
	var asc := Style.title_font.get_ascent(fs)
	logo.material.set_shader_parameter("y0", asc - fs * 0.72)
	logo.material.set_shader_parameter("y1", asc)
	col.add_child(logo)
	var sub := Style.label("T H E   G A M E", 18, Color("cfd6ff"))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_shadow_color", Color(0.3, 0.63, 1, 0.45))
	sub.add_theme_constant_override("shadow_outline_size", 5)
	sub.add_theme_constant_override("shadow_offset_y", 0)
	col.add_child(sub)
	# the logo drops in (web: logoIn 1s), then a sweep of light crosses it every few seconds
	logo.modulate.a = 0
	Fx.defer(logo, Fx.pop.bind(0.96, 1.0, true))
	var sweep := logo.create_tween().set_loops()
	sweep.tween_interval(2.5)
	sweep.tween_method(func(v): logo.material.set_shader_parameter("shine", v), -200.0, 700.0, 1.2)
	sweep.tween_callback(func(): logo.material.set_shader_parameter("shine", -1.0))
	col.add_child(Control.new())

	_button(col, "Two Players", "Pass the phone, hidden picks" if Phone.on else "One keyboard, hidden picks", func(): _start("pvp"))
	_button(col, "Vs AI", "Plays the simulator's best mix", func(): _start("ai"))
	_button(col, "Vs AI (Easy)", "Picks moves at random", func(): _start("aieasy"))
	if not Phone.on:  # that mode needs a big shared screen
		_button(col, "Phone Controllers", "Each player uses their phone", main.show_couch.bind(true))
	_button(col, "Online With A Friend", "Private room with a code", main.show_online)
	_button(col, "Quit", "", func(): get_tree().quit(), true)

	# buttons rise in one after another (web: btnIn .6s, .07s apart)
	var i := 0
	for b in _buttons:
		b.modulate.a = 0
		Fx.defer(b, Fx.enter.bind(Vector2(0, 14), 0.0, 1.0, 0.6, 0.1 + 0.07 * i, Tween.TRANS_CUBIC))
		i += 1


func _button(parent: Control, text: String, sub: String, f: Callable, alt := false) -> Button:
	var b := Style.gold_button(text, sub, alt)
	b.pressed.connect(f)
	var h := Fx.holder(b)
	h.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	parent.add_child(h)
	_buttons.append(b)
	return b


func _start(m: String) -> void:
	main.mode = m
	main.picks = ["", ""]
	main.start_select(0)
