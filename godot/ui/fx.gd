## Small animation helpers shared by the screens (the web version's CSS keyframes).
class_name Fx

## Wraps `c` in a plain Control so it can be moved, scaled and rotated freely even when the
## wrapper sits in a container. The wrapper takes the child's minimum size.
static func holder(c: Control) -> Control:
	var h := Control.new()
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	h.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fit := func(): h.custom_minimum_size = c.get_combined_minimum_size()
	c.minimum_size_changed.connect(fit)
	fit.call()
	return h


## Calls f(c, ...) at the end of the frame, after layout, unless c is gone by then.
static func defer(c: Object, f: Callable) -> void:
	var id := c.get_instance_id()
	(func():
		var o = instance_from_id(id)
		if o != null:
			f.call(o)).call_deferred()


## Calls f() after `delay` seconds, unless the node is freed first.
static func after(n: Node, delay: float, f: Callable) -> void:
	var tw := n.create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(f)


## Centres the pivot now and whenever the control is resized.
static func center_pivot(c: Control) -> void:
	c.pivot_offset = c.size / 2
	if not c.resized.is_connected(_recenter.bind(c)):
		c.resized.connect(_recenter.bind(c))


static func _recenter(c: Control) -> void:
	c.pivot_offset = c.size / 2


## Animates from an offset, rotation (degrees), scale and transparency to rest.
## Use on a control that a container does not position (e.g. the child of holder()).
static func enter(c: Control, from_pos := Vector2.ZERO, from_rot := 0.0, from_scale := 1.0, dur := 0.5, delay := 0.0,
		trans := Tween.TRANS_BACK, from_alpha := 0.0) -> Tween:
	center_pivot(c)
	var rest_pos := c.position
	c.position = rest_pos + from_pos
	c.rotation_degrees = from_rot
	c.scale = Vector2.ONE * from_scale
	c.modulate.a = from_alpha
	var tw := c.create_tween().set_parallel()
	tw.tween_property(c, "position", rest_pos, dur).set_delay(delay).set_trans(trans).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "rotation_degrees", 0.0, dur).set_delay(delay).set_trans(trans).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "scale", Vector2.ONE, dur).set_delay(delay).set_trans(trans).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "modulate:a", 1.0, dur * 0.6).set_delay(delay)
	return tw


## The web version's vsBoom: tiny, overshoots to `peak`, settles at 1.
static func boom(c: Control, delay := 0.0, peak := 1.6, dur := 0.6) -> Tween:
	center_pivot(c)
	c.scale = Vector2.ONE * 0.2
	c.modulate.a = 0
	var tw := c.create_tween()
	tw.tween_interval(delay)
	tw.tween_property(c, "modulate:a", 1.0, dur * 0.3)
	tw.parallel().tween_property(c, "scale", Vector2.ONE * peak, dur * 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "scale", Vector2.ONE, dur * 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	return tw


## A small scale-up pop (chips, ready boxes).
static func pop(c: Control, from := 0.6, dur := 0.25, fade := true) -> Tween:
	center_pivot(c)
	c.scale = Vector2.ONE * from
	if fade:
		c.modulate.a = 0
	var tw := c.create_tween().set_parallel()
	tw.tween_property(c, "scale", Vector2.ONE, dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if fade:
		tw.tween_property(c, "modulate:a", 1.0, dur)
	return tw


## The web version's shake: quick side-to-side with a slight tilt. Works on any control; the
## position is restored at the end.
static func shake(c: Control, strength := 1.0, dur := 0.42) -> void:
	if c.has_meta("shaking"):
		return
	c.set_meta("shaking", true)
	center_pivot(c)
	var base := c.position
	var steps := [[-9, -0.6], [8, 0.5], [-6, 0.0], [5, 0.0], [-2, 0.0], [0, 0.0]]
	var tw := c.create_tween()
	for s in steps:
		tw.tween_property(c, "position", base + Vector2(s[0] * strength, 0), dur / steps.size())
		tw.parallel().tween_property(c, "rotation_degrees", s[1] * strength, dur / steps.size())
	tw.tween_callback(func():
		c.position = base
		c.rotation_degrees = 0
		c.remove_meta("shaking"))


## A soft radial glow texture (white centre to transparent edge), cached.
static var _glow: Texture2D
static var _burst: Texture2D

static func glow_texture() -> Texture2D:
	if _glow == null:
		var g := Gradient.new()
		g.set_color(0, Color.WHITE)
		g.set_color(1, Color(1, 1, 1, 0))
		_glow = radial_texture(g, 128)
	return _glow


## A radial gradient baked into an ImageTexture right away. (GradientTexture2D fills itself in
## later, and a texture drawn before that shows nothing.)
static func radial_texture(g: Gradient, n: int) -> Texture2D:
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := (n - 1) / 2.0
	for y in n:
		for x in n:
			var d := Vector2(x - c, y - c).length() / (n / 2.0)
			img.set_pixel(x, y, g.sample(minf(d, 1.0)))
	return ImageTexture.create_from_image(img)


## A coloured radial flash over `rect` (in `layer` coordinates) that fades out.
static func flash(layer: Control, rect: Rect2, color: Color, dur := 0.5) -> void:
	var t := TextureRect.new()
	t.texture = glow_texture()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.position = rect.position - rect.size * 0.2
	t.size = rect.size * 1.4
	t.modulate = color
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	t.material = m
	layer.add_child(t)
	var tw := t.create_tween()
	tw.tween_property(t, "modulate:a", 0.0, dur).set_ease(Tween.EASE_OUT)
	tw.tween_callback(t.queue_free)


## The web version's hitBurst: a hot white-orange burst that grows and fades.
static func burst(layer: Control, center: Vector2, radius := 110.0) -> void:
	var t := TextureRect.new()
	if _burst == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.22, 0.45, 0.7, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 0.9, 0.95), Color(1, 0.67, 0.24, 0.7), Color(1, 0.24, 0.08, 0.25), Color(1, 0.2, 0.1, 0), Color(1, 0.2, 0.1, 0)])
		_burst = radial_texture(g, 128)
	t.texture = _burst
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.size = Vector2.ONE * radius * 2
	t.position = center - t.size / 2
	t.pivot_offset = t.size / 2
	t.scale = Vector2.ONE * 0.2
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	t.material = m
	layer.add_child(t)
	var tw := t.create_tween().set_parallel()
	tw.tween_property(t, "scale", Vector2.ONE * 1.3, 0.55).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(t, "modulate:a", 0.0, 0.55).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(t.queue_free)
