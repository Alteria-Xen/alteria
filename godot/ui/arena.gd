## The animated arena behind every screen: the vault backdrop (background.gdshader) with
## torch embers and floating motes from the rune circle, as in the web version.
class_name Arena
extends Control

const DIM := {"menu": 0.0, "select": 0.25, "battle": 0.3}

var _bg := ColorRect.new()
var _embers: Array[CPUParticles2D] = []
var _motes := CPUParticles2D.new()
var _mode := "menu"


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.material = ShaderMaterial.new()
	_bg.material.shader = preload("res://ui/background.gdshader")
	if Phone.on:
		# draw the backdrop at layout size instead of every screen pixel: a lot less work for the phone
		var box := SubViewportContainer.new()
		box.stretch = true
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var vp := SubViewport.new()
		vp.disable_3d = true
		vp.gui_disable_input = true
		box.add_child(vp)
		vp.add_child(_bg)
		add_child(box)
	else:
		add_child(_bg)
	var dot := _dot_texture()
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for k in 2:
		var e := CPUParticles2D.new()
		e.texture = dot
		e.material = add
		e.lifetime = 2.5
		e.randomness = 0.5
		e.lifetime_randomness = 0.35
		e.preprocess = 3.0
		e.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		e.emission_rect_extents = Vector2(13, 2)
		e.direction = Vector2(0, -1)
		e.spread = 15
		e.gravity = Vector2.ZERO
		e.initial_velocity_min = 30
		e.initial_velocity_max = 80
		e.scale_amount_min = 0.25
		e.scale_amount_max = 0.75
		e.color_ramp = _fade(Color(1, 0.75, 0.3))
		e.color_initial_ramp = _range(Color(1, 0.6, 0.24), Color(1, 0.9, 0.3))
		add_child(e)
		_embers.append(e)
	_motes.texture = dot
	_motes.material = add
	_motes.lifetime = 5.0
	_motes.lifetime_randomness = 0.4
	_motes.preprocess = 5.0
	_motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_motes.direction = Vector2(0, -1)
	_motes.spread = 12
	_motes.gravity = Vector2.ZERO
	_motes.initial_velocity_min = 10
	_motes.initial_velocity_max = 40
	_motes.scale_amount_min = 0.2
	_motes.scale_amount_max = 0.55
	_motes.color_ramp = _fade(Color.WHITE)
	var g := Gradient.new()  # mostly blue, a few gold
	g.set_color(0, Color(0.45, 0.7, 1.0))
	g.set_color(1, Color(0.55, 0.8, 1.0))
	g.add_point(0.8, Color(0.55, 0.8, 1.0))
	g.add_point(0.81, Color(1.0, 0.85, 0.4))
	g.set_color(g.get_point_count() - 1, Color(1.0, 0.85, 0.4))
	_motes.color_initial_ramp = g
	add_child(_motes)
	resized.connect(_layout)
	_layout()
	set_mode("menu")


func set_mode(m: String) -> void:
	_mode = m
	_bg.material.set_shader_parameter("dim", DIM.get(m, 0.0))
	var battle := m == "battle"
	for e in _embers:
		e.amount = 10 if battle else 19
	_motes.amount = 40 if battle else 70


func _layout() -> void:
	var W := size.x
	var H := size.y
	_bg.material.set_shader_parameter("res", size)
	_embers[0].position = Vector2(W * 0.115, H * 0.36)
	_embers[1].position = Vector2(W * 0.885, H * 0.36)
	_motes.position = Vector2(W / 2, H * 0.80)
	# a flat ellipse: the sphere shape squashed by the node's scale would squash the dots too,
	# so use the points mode with a ring of points instead
	_motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_POINTS
	var pts := PackedVector2Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for k in 200:
		var a := rng.randf() * TAU
		var rr := 0.15 + rng.randf() * 0.85
		pts.append(Vector2(cos(a) * W * 0.36 * rr, sin(a) * H * 0.11 * rr))
	_motes.emission_points = pts


static var _dot: Texture2D

static func _dot_texture() -> Texture2D:
	if _dot == null:
		var g := Gradient.new()
		g.set_color(0, Color.WHITE)
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.45, Color(1, 1, 1, 0.9))
		_dot = Fx.radial_texture(g, 16)
	return _dot


## Fades in and out over a particle's life (the web version's sin(pi * life / max)).
static func _fade(c: Color) -> Gradient:
	var g := Gradient.new()
	g.set_color(0, Color(c, 0))
	g.set_color(1, Color(c, 0))
	g.add_point(0.5, Color(c, 0.8))
	g.add_point(0.2, Color(c, 0.5))
	g.add_point(0.8, Color(c, 0.5))
	return g


static func _range(a: Color, b: Color) -> Gradient:
	var g := Gradient.new()
	g.set_color(0, a)
	g.set_color(1, b)
	return g
