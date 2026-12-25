## The big gold (or blue) menu button from the web version, drawn by gold_button.gdshader.
## Lifts and glows on hover, squashes a little when pressed.
class_name GoldButton
extends Button

const MARGIN := 20.0

var _plate := ColorRect.new()
var _hover := 0.0
var _tw: Tween
var _labels: Array[Label] = []
var _inks: Array[Color] = []


func _init(title: String, sub := "", blue := false) -> void:
	custom_minimum_size = Vector2(440, 66 if sub else 52)
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for s in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(s, StyleBoxEmpty.new())
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.material = ShaderMaterial.new()
	_plate.material.shader = preload("res://ui/gold_button.gdshader")
	_plate.material.set_shader_parameter("blue", 1.0 if blue else 0.0)
	_plate.material.set_shader_parameter("margin", MARGIN)
	_plate.show_behind_parent = false
	add_child(_plate)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(v)
	var ink := Color("3b1d04") if not blue else Color("0d1640")
	var t := Style.label(title.to_upper(), 21, ink, Style.title_font)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_color_override("font_shadow_color", Color(1, 0.94, 0.78, 0.8) if not blue else Color(1, 1, 1, 0.6))
	t.add_theme_constant_override("shadow_offset_x", 0)
	t.add_theme_constant_override("shadow_offset_y", 1)
	t.add_theme_constant_override("outline_size", 1)
	t.add_theme_color_override("font_outline_color", ink)
	v.add_child(t)
	_labels.append(t)
	_inks.append(ink)
	if sub:
		var s := Style.label(sub, 13, Color("5a3208") if not blue else Color("1c2a6b"))
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(s)
		_labels.append(s)
		_inks.append(s.get_theme_color("font_color"))
	resized.connect(_layout)
	mouse_entered.connect(func(): _to_hover(1.0))
	mouse_exited.connect(func(): _to_hover(0.0))
	button_down.connect(func(): _press(true))
	button_up.connect(func(): _press(false))


func _ready() -> void:
	_layout()
	_update_disabled()


func _layout() -> void:
	_plate.position = -Vector2.ONE * MARGIN
	_plate.size = size + Vector2.ONE * MARGIN * 2
	_plate.material.set_shader_parameter("size", _plate.size)
	_plate.material.set_shader_parameter("gems", 1.0 if size.x >= 380 else 0.0)
	pivot_offset = size / 2


func _update_disabled() -> void:
	_plate.material.set_shader_parameter("off", 1.0 if disabled else 0.0)
	mouse_default_cursor_shape = Control.CURSOR_ARROW if disabled else Control.CURSOR_POINTING_HAND
	for k in _labels.size():
		_labels[k].add_theme_color_override("font_color", Color(0.6, 0.58, 0.75, 0.6) if disabled else _inks[k])
		_labels[k].add_theme_constant_override("outline_size", 0 if disabled or k > 0 else 1)
		_labels[k].add_theme_color_override("font_shadow_color", Color.TRANSPARENT if disabled else (Color(1, 0.94, 0.78, 0.8) if k == 0 else Color.TRANSPARENT))


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAW:
		_update_disabled()


func _to_hover(h: float) -> void:
	if disabled or Phone.on:  # a finger leaves no pointer behind, so nothing is ever "hovered"
		h = 0.0
	if _tw:
		_tw.kill()
	_tw = create_tween().set_parallel()
	_tw.tween_method(_set_hover, _hover, h, 0.15)
	_tw.tween_property(self, "scale", Vector2.ONE * (1.02 if h > 0 else 1.0), 0.15)


func _set_hover(h: float) -> void:
	_hover = h
	_plate.material.set_shader_parameter("hover", h)


func _press(down: bool) -> void:
	if disabled:
		return
	create_tween().tween_property(self, "scale", Vector2.ONE * (0.99 if down else (1.02 if _hover > 0.5 else 1.0)), 0.08)
