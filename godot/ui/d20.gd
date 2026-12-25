## The D20 dodge roll overlay from the web version (FX.d20): a blue and gold die tumbles while
## the numbers spin, then lands on the roll with "DODGED!" or "FAILED!". Click to skip.
class_name D20Roll
extends Control

signal finished

var _die: D20Die
var _res: Label
var _done := false


## Shows the roll and waits until it is over (or skipped).
static func play(parent: Control, info: Dictionary) -> void:
	var d := D20Roll.new()
	parent.add_child(d)
	d._run(info)
	await d.finished


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed: _finish())


func _draw() -> void:
	# web: radial-gradient(circle, rgba(10,20,60,.55), rgba(0,0,0,.75))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.75))
	var tex := Fx.glow_texture()
	var r := maxf(size.x, size.y) * 0.6
	draw_texture_rect(tex, Rect2(size / 2 - Vector2(r, r), Vector2(r, r) * 2), false, Color(0.04, 0.08, 0.25, 0.9))


func _run(info: Dictionary) -> void:
	modulate.a = 0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 10)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)
	var who := Style.title("%s tries to dodge!" % info.who.display_name(), 26, Color("e8eeff"))
	who.add_theme_color_override("font_shadow_color", Color(0.3, 0.63, 1, 0.6))
	who.add_theme_constant_override("shadow_outline_size", 10)
	who.add_theme_constant_override("shadow_offset_y", 0)
	who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	who.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(who)
	_die = D20Die.new()
	_die.custom_minimum_size = Vector2(280, 285)
	var dh := Fx.holder(_die)
	dh.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(dh)
	var need := Style.label("Needs %s or higher" % info.need, 15, Color("b9c4e8"))
	need.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(need)
	_res = Style.title(" ", 38, Style.GOLD2)
	_res.custom_minimum_size.y = 50
	_res.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_res.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_res)
	var skip := Style.label("tap to skip" if Phone.on else "click to skip", 14 if Phone.on else 12, Color("7d86a8"))
	skip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(skip)

	# rolling: the die tumbles and the face number spins
	Fx.defer(_die, Fx.center_pivot)
	var tumble := _die.create_tween().set_loops()
	tumble.tween_method(_tumble, 0.0, 1.0, 0.45)
	var spin := Timer.new()
	spin.wait_time = 0.07
	spin.timeout.connect(func(): _die.set_number(1 + randi() % 20))
	add_child(spin)
	spin.start()
	await get_tree().create_timer(1.3).timeout
	if _done or not is_inside_tree():
		return
	spin.stop()
	tumble.kill()
	var roll: int = info.roll
	_die.set_number(roll)
	_die.rotation_degrees = -14
	_die.scale = Vector2.ONE * 1.35
	var land := _die.create_tween().set_parallel()
	land.tween_property(_die, "rotation_degrees", 0.0, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	land.tween_property(_die, "scale", Vector2.ONE, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var ok: bool = info.ok
	_die.glow = Color(1, 0.78, 0.31, 0.95) if ok else Color(1, 0.24, 0.24, 0.85)
	_res.text = "NATURAL 20! DODGED!" if roll == 20 else ("DODGED!" if ok else ("CRITICAL FAIL!" if roll == 1 else "FAILED!"))
	if roll == 20:
		_res.add_theme_font_size_override("font_size", 44)
	_res.add_theme_color_override("font_color", Style.GOLD2 if ok else Color("ff5a4a"))
	_res.add_theme_color_override("font_shadow_color", Color(1, 0.6, 0.1, 0.8) if ok else Color(1, 0.16, 0.16, 0.8))
	_res.add_theme_constant_override("shadow_outline_size", 16)
	_res.add_theme_constant_override("shadow_offset_y", 0)
	if ok:
		Fx.boom(_res, 0.0, 1.4, 0.5)
	else:
		Fx.shake(_res, 1.0, 0.45)
	await get_tree().create_timer(1.5).timeout
	if is_inside_tree():
		_finish()


func _tumble(t: float) -> void:
	# web tumble keyframes: a full turn with a wobble in size and a little hop
	_die.rotation_degrees = 360.0 * t
	_die.scale = Vector2.ONE * (1.0 - 0.06 * sin(t * TAU * 2.0))
	_die.position.y = -9.0 * absf(sin(t * TAU))


func _finish() -> void:
	if _done:
		return
	_done = true
	finished.emit()
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.15)
	tw.tween_callback(queue_free)


## The die itself: a front view of an icosahedron, blue faces with gold edges.
class D20Die:
	extends Control

	var number := 20
	var glow := Color(0.31, 0.59, 1.0, 0.75):
		set(v):
			glow = v
			queue_redraw()

	func set_number(n: int) -> void:
		number = n
		queue_redraw()

	func _draw() -> void:
		var k := size.x / 220.0
		var c := Vector2(110, 112) * k
		var R := 100.0 * k
		var H6: Array[Vector2] = []
		for i in 6:
			var a := -PI / 2 + i * PI / 3
			H6.append(c + Vector2(cos(a), sin(a)) * R)
		var r2 := R * 0.58
		var tri: Array[Vector2] = []
		for i in 3:
			var a := -PI / 2 + i * TAU / 3
			tri.append(c + Vector2(cos(a), sin(a)) * r2)
		var T := H6[0]; var TR := H6[1]; var BR := H6[2]; var B := H6[3]; var BL := H6[4]; var TL := H6[5]
		var ct := tri[0]; var cr := tri[1]; var cl := tri[2]
		# glow behind the die
		var gt := Fx.glow_texture()
		draw_texture_rect(gt, Rect2(c - Vector2(R, R) * 1.6, Vector2(R, R) * 3.2), false, glow)
		var gold := Color("ffd24a")
		var shades := {"b": [Color("3f7be8"), Color("132e86")], "c": [Color("2b5fd0"), Color("0c1f63")], "d": [Color("1d43a8"), Color("0a1a52")]}
		draw_colored_polygon(PackedVector2Array(H6), Color("0a1640"))
		var faces := [[[T, TR, ct], "b"], [[TR, cr, ct], "c"], [[TR, BR, cr], "d"], [[BR, B, cr], "c"], [[B, cl, cr], "d"],
			[[B, BL, cl], "c"], [[BL, TL, cl], "b"], [[TL, ct, cl], "c"], [[TL, T, ct], "d"]]
		for f in faces:
			var pts := PackedVector2Array(f[0])
			var sh: Array = shades[f[1]]
			# a light-to-dark gradient across each face
			var cols := PackedColorArray([sh[0], sh[0].lerp(sh[1], 0.5), sh[1]])
			draw_polygon(pts, cols)
			draw_polyline(pts + PackedVector2Array([pts[0]]), gold, 2.2 * k, true)
		draw_polygon(PackedVector2Array(tri), PackedColorArray([Color("5fa8ff"), Color("3a74d8"), Color("1b3fa8")]))
		draw_polyline(PackedVector2Array(tri + [tri[0]]), gold, 3 * k, true)
		draw_polyline(PackedVector2Array(H6 + [H6[0]]), gold, 5 * k, true)
		# small numbers on the side faces
		var small := [[T, TR, ct, "8"], [TR, BR, cr, "14"], [B, cl, cr, "2"], [BL, TL, cl, "6"], [TR, cr, ct, "12"], [TL, ct, cl, "16"]]
		var f := Style.title_font
		for s in small:
			var cen: Vector2 = (s[0] + s[1] + s[2]) / 3.0
			var fs := int(13 * k)
			var w := f.get_string_size(s[3], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(f, cen + Vector2(-w / 2, fs * 0.35), s[3], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.91, 0.76, 0.35, 0.85))
		# the big number on the centre face
		var n := str(number)
		var fs2 := int(52 * k)
		var w2 := f.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x
		var p := c + Vector2(-w2 / 2, 17 * k)
		draw_string_outline(f, p, n, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, int(4 * k), Color("5a3300"))
		draw_string(f, p, n, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color("ffe27a"))
