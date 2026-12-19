## The main menu.
class_name MenuScreen
extends Control

var main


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
	col.add_child(crest)
	var logo := Style.title("ALTERIA", 96, Color("ffd45c"))
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.add_theme_color_override("font_outline_color", Color("3a1a05"))
	logo.add_theme_constant_override("outline_size", 10)
	logo.add_theme_color_override("font_shadow_color", Color(1, 0.55, 0.15, 0.55))
	logo.add_theme_constant_override("shadow_outline_size", 24)
	col.add_child(logo)
	var sub := Style.label("T H E   G A M E", 18, Color("cfd6ff"))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(sub)
	col.add_child(Control.new())

	_button(col, "Two Players", "One keyboard, hidden picks", func(): _start("pvp"))
	_button(col, "Vs AI", "Plays the simulator's best mix", func(): _start("ai"))
	_button(col, "Vs AI (Easy)", "Picks moves at random", func(): _start("aieasy"))
	var ph := _button(col, "Phone Controllers", "Coming soon to this version", func(): pass)
	ph.disabled = true
	var on := _button(col, "Online With A Friend", "Coming soon to this version", func(): pass)
	on.disabled = true
	_button(col, "Quit", "", func(): get_tree().quit(), true)

	# buttons slide in one after another
	var i := 0
	for b in col.get_children():
		if b is Button:
			b.modulate.a = 0
			var tw := create_tween()
			tw.tween_interval(0.08 * i)
			tw.tween_property(b, "modulate:a", 0.45 if b.disabled else 1.0, 0.35)
			i += 1


func _button(parent: Control, text: String, sub: String, f: Callable, alt := false) -> Button:
	var b := Style.gold_button(text, sub, alt)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(f)
	parent.add_child(b)
	return b


func _start(m: String) -> void:
	main.mode = m
	main.picks = ["", ""]
	main.start_select(0)
