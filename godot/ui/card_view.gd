## Shows a card: its art, or a generated text card for cards without art.
## Keeps the card's shape (63 x 88) inside whatever space it gets.
class_name CardView
extends Control

const ASPECT := 636.0 / 901.0

signal clicked

var card_id := ""
var skin := 0
var _tex: TextureRect
var _gen: PanelContainer
static var _cache := {}

## Foil sheen and mouse tilt on the art (big cards). Strength 0 turns it off.
var foil := 0.0:
	set(v):
		foil = v
		_apply_foil()
## Sways gently when the mouse isn't on it.
var idle_sway := false
var _tilt := Vector2.ZERO
var _hover := 0.0
var _seed := randf() * 10.0
## A soft glow behind the card (player colour in battle). Transparent for none.
var aura := Color.TRANSPARENT:
	set(v):
		aura = v
		_ensure_aura()
var _aura_rect: TextureRect
static var _aura_tex: Texture2D
var aura_pulse := 1.0  # pulses per second
var _status := Color(0, 0, 0, 0)
var _fx: Node
var _element = null
var _press_at := Vector2.INF


static func art_texture(id: String, skin_no := 0) -> Texture2D:
	var file = null
	var alt := Cards.skin_art(id, skin_no)
	if not alt.is_empty():
		file = alt.get("art")
	if file == null:
		file = Cards.get_card(id).get("art")
	if file == null:
		return null
	var path := "res://characters/%s/%s" % [id, file]
	if not _cache.has(path):
		_cache[path] = load(path)
	return _cache[path]


func _init(id := "", skin_no := 0) -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS if Phone.on else Control.MOUSE_FILTER_STOP
	clip_contents = false
	if id != "":
		show_card(id, skin_no)


func show_card(id: String, skin_no := 0) -> void:
	card_id = id
	skin = skin_no
	for c in get_children():
		if c != _fx and c != _aura_rect:
			c.queue_free()
	_tex = null
	_gen = null
	var tex := art_texture(id, skin_no)
	if tex:
		_tex = TextureRect.new()
		_tex.texture = tex
		_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_tex)
		_apply_foil()
	else:
		_gen = _generated(Cards.get_card(id))
		add_child(_gen)
		_apply_foil()
	_fit()


## Tints the card's edges with a status colour (alpha = strength); transparent clears it.
func set_status(c: Color) -> void:
	_status = c
	if _tex and _tex.material:
		_tex.material.set_shader_parameter("status_col", c)


## The card maker's element aura for this card's element (flames, frost, lightning...).
func set_element(e) -> void:
	_element = e
	if _fx:
		_fx.queue_free()
		_fx = null
	var looks := ElementAura.looks_for(e)
	if looks.is_empty():
		_apply_element()
		return
	var vp := SubViewport.new()
	vp.transparent_bg = true
	vp.size = Vector2i(362, 512)  # half the card maker's 724 x 1024
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.disable_3d = true
	var aura_fx := ElementAura.new(e)
	aura_fx.size = Vector2(vp.size)
	vp.add_child(aura_fx)
	_fx = vp
	add_child(vp)
	_apply_element()


func _apply_element() -> void:
	if _tex == null or _tex.material == null:
		return
	var m: ShaderMaterial = _tex.material
	var looks := ElementAura.looks_for(_element)
	m.set_shader_parameter("overlay_on", 1.0 if _fx else 0.0)
	if _fx:
		m.set_shader_parameter("overlay", (_fx as SubViewport).get_texture())
		m.set_shader_parameter("overlay_add", 0.0 if looks == ["dark"] else 1.0)
	var g = ElementAura.GLOW.get(looks[0]) if not looks.is_empty() else null
	if g == null:
		m.set_shader_parameter("g1_col", Color(0, 0, 0, 0))
		return
	m.set_shader_parameter("g1_col", g.g1[0])
	m.set_shader_parameter("g1", Vector2(g.g1[1], g.g1[2]))
	var second = g.get("g2")
	if looks.size() > 1:
		second = ElementAura.GLOW[looks[1]].g1
	m.set_shader_parameter("g2_col", second[0] if second else Color(0, 0, 0, 0))
	if second:
		m.set_shader_parameter("g2", Vector2(second[1], second[2]))
	var b = g.get("bottom")
	if b == null and looks.size() > 1:
		b = ElementAura.GLOW[looks[1]].get("bottom")
	m.set_shader_parameter("bot_col", b[0] if b else Color(0, 0, 0, 0))
	if b:
		m.set_shader_parameter("bot_h", b[1])
	m.set_shader_parameter("glow_anim", g.anim)
	m.set_shader_parameter("glow_period", g.period)


func _ensure_aura() -> void:
	if _aura_rect == null:
		_aura_rect = TextureRect.new()
		var g := Gradient.new()  # stays bright close to the card, then fades
		g.offsets = PackedFloat32Array([0.0, 0.55, 0.75, 1.0])
		g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.85), Color(1, 1, 1, 0.3), Color(1, 1, 1, 0)])
		if _aura_tex == null:
			_aura_tex = Fx.radial_texture(g, 128)
		_aura_rect.texture = _aura_tex
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_aura_rect.material = m
		_aura_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_aura_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_aura_rect)
	move_child(_aura_rect, 0)
	_aura_rect.visible = aura.a > 0
	_fit()


func _apply_foil() -> void:
	set_process(foil > 0 and _tex != null)
	if _tex == null:
		return
	if foil <= 0:
		_tex.material = null
		return
	if _tex.material == null:
		_tex.material = ShaderMaterial.new()
		_tex.material.shader = preload("res://ui/card_foil.gdshader")
	var t := _tex.texture
	_tex.material.set_shader_parameter("aspect", float(t.get_width()) / t.get_height())
	_tex.material.set_shader_parameter("foil", foil)
	_tex.material.set_shader_parameter("status_col", _status)
	_apply_element()


## Carries the tilt over from the card this one replaces, so a re-render doesn't jolt it.
func take_motion(from: CardView) -> void:
	if from and is_instance_valid(from):
		_tilt = from._tilt
		_hover = from._hover


func _process(delta: float) -> void:
	if not is_visible_in_tree() or _tex == null or _tex.material == null:
		return
	var r := get_global_rect()
	var m := get_global_mouse_position()
	var target := Vector2.ZERO
	var over := r.has_point(m) and (not Phone.on or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
	if over:
		target = ((m - r.position) / r.size * 2.0 - Vector2.ONE).clamp(-Vector2.ONE, Vector2.ONE)
	elif idle_sway:
		var t := Time.get_ticks_msec() / 1000.0 + _seed
		target = Vector2(sin(t * 0.7) * 0.35, sin(t * 0.53) * 0.2)
	var k := clampf(delta * 8.0, 0.0, 1.0)
	_tilt = _tilt.lerp(target, k)
	_hover = lerpf(_hover, 1.0 if over else 0.0, k)
	_tex.material.set_shader_parameter("tilt", _tilt)
	_tex.material.set_shader_parameter("hover", _hover)
	if _aura_rect and aura.a > 0:
		var t := Time.get_ticks_msec() / 1000.0
		_aura_rect.modulate = Color(aura, aura.a * (0.7 + 0.3 * sin(t * TAU * aura_pulse * 0.5)))


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_fit()


func _fit() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if _tex:
		_tex.position = Vector2.ZERO
		_tex.size = size
	if _aura_rect:
		var aw := minf(size.x, size.y * ASPECT)
		var ah := aw / ASPECT
		var ar := Rect2((size - Vector2(aw, ah)) / 2, Vector2(aw, ah)).grow_individual(aw * 0.22, ah * 0.12, aw * 0.22, ah * 0.12)
		_aura_rect.position = ar.position
		_aura_rect.size = ar.size
	if _gen:
		var w := minf(size.x, size.y * ASPECT)
		var h := w / ASPECT
		_gen.position = r.get_center() - Vector2(w, h) / 2
		_gen.size = Vector2(w, h)


func _gui_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton) or e.button_index != MOUSE_BUTTON_LEFT:
		return
	if e.pressed:
		_press_at = e.global_position
	# on a phone a press may be the start of a scroll, so wait for the finger to lift in place
	if e.pressed if not Phone.on else (not e.pressed and e.global_position.distance_to(_press_at) < 12):
		clicked.emit()


static func dodge_text(d: Dictionary) -> String:
	if d.has("chance"):
		return "Dodge %s%%" % roundi(d.chance * 100)
	if d.has("count"):
		return "%s guaranteed dodges" % d.count
	return "Guaranteed dodge, CD %s" % d.cd


static func block_text(c: Dictionary) -> String:
	if c.get("block") == null:
		return dodge_text(c.dodge) if c.get("dodge") else "No block"
	if c.get("block_uses"):
		return "%s block" % c.block_uses
	return "Block CD %s" % c.block


func _generated(c: Dictionary) -> PanelContainer:
	var p := PanelContainer.new()
	var col: Color = Style.CLASS_COLORS.get(c["class"], Color("8a74c9"))
	p.add_theme_stylebox_override("panel", Style.box(Color(0.08, 0.07, 0.16), col, 14, 3, 10))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.clip_contents = true
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	var nm := Style.title(c.name, 18, Style.GOLD1)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(nm)
	v.add_child(Style.label("%s%s" % [c["class"], (" · " + c.element) if c.get("element") else ""], 13, col.lightened(0.3)))
	var hp = c.get("hp")
	v.add_child(Style.label("❤ %s%s" % [hp if hp != null else "—", ("   🛡 %s" % c.armor) if c.get("armor") else ""], 15))
	v.add_child(Style.label("✊%s  ✋%s  ✌️%s" % [c.get("R", "—"), c.get("P", "—"), c.get("S", "—")], 15))
	v.add_child(Style.label(block_text(c), 13, Style.MUTED))
	var t := Style.label(c.text, 12, Style.INK)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(t)
	return p
