## Ambient particles around a battle card, one look per element.
class_name ElementFx

const LOOKS := {
	# rise: particles drift up over the card; fall: from the top down; float: anywhere around it
	"Fire": {"mode": "rise", "colors": ["ffe08a", "ff5a1a"], "speed": [60, 130], "size": [0.5, 1.1], "amount": 70, "life": 1.8},
	"Water": {"mode": "rise", "colors": ["c8f0ff", "3fa0ff"], "speed": [25, 55], "size": [0.5, 1.0], "amount": 45, "life": 3.0},
	"Poison": {"mode": "rise", "colors": ["d8ff8a", "4fc02a"], "speed": [20, 45], "size": [0.6, 1.3], "amount": 45, "life": 3.0},
	"Lightning": {"mode": "float", "colors": ["ffffff", "ffe14d"], "speed": [120, 260], "size": [0.35, 0.8], "amount": 50, "life": 0.35},
	"Ice": {"mode": "fall", "colors": ["ffffff", "a8e8ff"], "speed": [25, 55], "size": [0.45, 1.0], "amount": 60, "life": 4.0},
	"Dark": {"mode": "rise", "colors": ["c9b0ff", "4a2a8a"], "speed": [15, 40], "size": [0.8, 1.6], "amount": 40, "life": 3.5},
	"Holy": {"mode": "float", "colors": ["fffbe0", "ffd45c"], "speed": [8, 25], "size": [0.4, 1.0], "amount": 50, "life": 2.5},
	"Multi": {"mode": "float", "colors": ["ff7aa8", "7ad8ff"], "speed": [12, 30], "size": [0.4, 1.0], "amount": 50, "life": 2.5},
	"Ice/Poison": {"mode": "fall", "colors": ["e8fff0", "9be15d"], "speed": [25, 55], "size": [0.45, 1.0], "amount": 55, "life": 4.0},
}


static func has(e) -> bool:
	return LOOKS.has(e)


## Two layers: bright specks, and a few big soft blobs of colour that give the card an aura.
static func make(e: String) -> Node2D:
	var L: Dictionary = LOOKS[e]
	var root := Node2D.new()
	root.set_meta("mode", L.mode)
	root.add_child(_layer(L, L.amount, L.size, L.speed, 1.0))
	var big: Array = [L.size[1] * 3.0, L.size[1] * 5.0]
	root.add_child(_layer(L, maxi(6, L.amount / 6), big, [L.speed[0] * 0.4, L.speed[1] * 0.4], 0.22, L.life * 1.6))
	return root


static func _layer(L: Dictionary, amount: int, sizes: Array, speed: Array, alpha: float, life := -1.0) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = Arena._dot_texture() if alpha >= 1.0 else Fx.glow_texture()
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = m
	p.amount = amount
	p.lifetime = L.life if life < 0 else life
	p.lifetime_randomness = 0.4
	p.preprocess = p.lifetime
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = speed[0]
	p.initial_velocity_max = speed[1]
	p.scale_amount_min = sizes[0]
	p.scale_amount_max = sizes[1]
	if alpha < 1.0:
		# the glow texture is 128 px against the speck's 16
		p.scale_amount_min *= 0.125
		p.scale_amount_max *= 0.125
	match L.mode:
		"rise":
			p.direction = Vector2(0, -1)
			p.spread = 18
		"fall":
			p.direction = Vector2(0, 1)
			p.spread = 25
		_:
			p.direction = Vector2(1, 0)
			p.spread = 180
	var f := Gradient.new()  # fade in and out over the particle's life
	f.offsets = PackedFloat32Array([0.0, 0.2, 0.5, 0.8, 1.0])
	f.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.6 * alpha), Color(1, 1, 1, alpha), Color(1, 1, 1, 0.6 * alpha), Color(1, 1, 1, 0)])
	p.color_ramp = f
	p.color_initial_ramp = Arena._range(Color(L.colors[0]), Color(L.colors[1]))
	return p


## Places the emitter around the card's rectangle.
static func fit(root: Node2D, r: Rect2) -> void:
	for p: CPUParticles2D in root.get_children():
		match root.get_meta("mode"):
			"rise":
				p.position = Vector2(r.get_center().x, r.end.y - r.size.y * 0.25)
				p.emission_rect_extents = Vector2(r.size.x * 0.6, r.size.y * 0.3)
			"fall":
				p.position = Vector2(r.get_center().x, r.position.y + r.size.y * 0.25)
				p.emission_rect_extents = Vector2(r.size.x * 0.6, r.size.y * 0.3)
			_:
				p.position = r.get_center()
				p.emission_rect_extents = r.size * 0.6
