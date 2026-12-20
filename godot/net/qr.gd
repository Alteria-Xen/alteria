## A small QR code maker (byte mode, error correction level M, versions 1 to 40),
## after Project Nayuki's QR Code generator (MIT). Used for the phone-controller link.
class_name QR
extends RefCounted

const ECC_M := [-1, 10, 16, 26, 18, 24, 16, 18, 22, 22, 26, 30, 22, 22, 24, 24, 28, 28, 26, 26, 26, 26, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28]
const BLOCKS_M := [-1, 1, 1, 1, 2, 2, 4, 4, 4, 5, 5, 5, 8, 9, 9, 10, 10, 11, 13, 14, 16, 17, 17, 18, 20, 21, 23, 25, 26, 28, 29, 31, 33, 35, 37, 38, 40, 43, 45, 47, 49]

var version := 1
var size := 21
var modules := []  # [y][x] bool
var _func := []


## Makes the QR code for a text. Returns null if the text is too long.
static func make(text: String) -> QR:
	var data := text.to_utf8_buffer()
	for v in range(1, 41):
		var cap := _data_codewords(v) * 8
		var need := 4 + (8 if v < 10 else 16) + data.size() * 8
		if need <= cap:
			var q := QR.new()
			q._build(v, data)
			return q
	return null


static func _raw_modules(v: int) -> int:
	var r := (16 * v + 128) * v + 64
	if v >= 2:
		var na := v / 7 + 2
		r -= (25 * na - 10) * na - 55
		if v >= 7:
			r -= 36
	return r


static func _data_codewords(v: int) -> int:
	return _raw_modules(v) / 8 - ECC_M[v] * BLOCKS_M[v]


func _build(v: int, data: PackedByteArray) -> void:
	version = v
	size = v * 4 + 17
	# bit stream
	var bits: Array[int] = []
	_append(bits, 4, 4)
	_append(bits, data.size(), 8 if v < 10 else 16)
	for b in data:
		_append(bits, b, 8)
	var cap := _data_codewords(v) * 8
	_append(bits, 0, mini(4, cap - bits.size()))
	_append(bits, 0, (8 - bits.size() % 8) % 8)
	var pad := 0xEC
	while bits.size() < cap:
		_append(bits, pad, 8)
		pad ^= 0xEC ^ 0x11
	var words := PackedByteArray()
	words.resize(bits.size() / 8)
	for i in bits.size():
		words[i >> 3] |= bits[i] << (7 - (i & 7))
	# modules
	modules = []
	_func = []
	for y in size:
		var a := []
		a.resize(size)
		a.fill(false)
		modules.append(a)
		_func.append(a.duplicate())
	_draw_function_patterns()
	_draw_codewords(_add_ecc(words))
	var best := 0
	var best_pen := 1 << 60
	for m in 8:
		_apply_mask(m)
		_draw_format(m)
		var p := _penalty()
		if p < best_pen:
			best = m
			best_pen = p
		_apply_mask(m)
	_apply_mask(best)
	_draw_format(best)


static func _append(bits: Array[int], val: int, n: int) -> void:
	for i in range(n - 1, -1, -1):
		bits.append((val >> i) & 1)


func _set_func(x: int, y: int, dark: bool) -> void:
	modules[y][x] = dark
	_func[y][x] = true


func _draw_function_patterns() -> void:
	for i in size:
		_set_func(6, i, i % 2 == 0)
		_set_func(i, 6, i % 2 == 0)
	for c in [[3, 3], [size - 4, 3], [3, size - 4]]:
		for dy in range(-4, 5):
			for dx in range(-4, 5):
				var xx: int = c[0] + dx
				var yy: int = c[1] + dy
				if xx >= 0 and xx < size and yy >= 0 and yy < size:
					var d := maxi(absi(dx), absi(dy))
					_set_func(xx, yy, d != 2 and d != 4)
	var al := _align_positions()
	var n := al.size()
	for i in n:
		for j in n:
			if (i == 0 and j == 0) or (i == 0 and j == n - 1) or (i == n - 1 and j == 0):
				continue
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					_set_func(al[i] + dx, al[j] + dy, maxi(absi(dx), absi(dy)) != 1)
	_draw_format(0)
	if version >= 7:
		var rem := version
		for i in 12:
			rem = (rem << 1) ^ ((rem >> 11) * 0x1F25)
		var b := (version << 12) | rem
		for i in 18:
			var bit := ((b >> i) & 1) == 1
			var a := size - 11 + i % 3
			var c := i / 3
			_set_func(a, c, bit)
			_set_func(c, a, bit)


func _align_positions() -> Array:
	if version == 1:
		return []
	var na := version / 7 + 2
	var step := 26 if version == 32 else ceili((version * 4 + 4) / float(na * 2 - 2)) * 2
	var r := [6]
	var pos := size - 7
	while r.size() < na:
		r.insert(1, pos)
		pos -= step
	return r


func _draw_format(mask: int) -> void:
	var data := (0 << 3) | mask  # level M = 0
	var rem := data
	for i in 10:
		rem = (rem << 1) ^ ((rem >> 9) * 0x537)
	var b := ((data << 10) | rem) ^ 0x5412
	var bit := func(i): return ((b >> i) & 1) == 1
	for i in 6:
		_set_func(8, i, bit.call(i))
	_set_func(8, 7, bit.call(6))
	_set_func(8, 8, bit.call(7))
	_set_func(7, 8, bit.call(8))
	for i in range(9, 15):
		_set_func(14 - i, 8, bit.call(i))
	for i in 8:
		_set_func(size - 1 - i, 8, bit.call(i))
	for i in range(8, 15):
		_set_func(8, size - 15 + i, bit.call(i))
	_set_func(8, size - 8, true)


static func _gf_mul(x: int, y: int) -> int:
	var z := 0
	for i in range(7, -1, -1):
		z = ((z << 1) ^ ((z >> 7) * 0x11D)) & 0xff
		z ^= ((y >> i) & 1) * x
	return z


static func _rs_divisor(d: int) -> Array:
	var r := []
	r.resize(d)
	r.fill(0)
	r[d - 1] = 1
	var root := 1
	for i in d:
		for j in d:
			r[j] = _gf_mul(r[j], root)
			if j + 1 < d:
				r[j] ^= r[j + 1]
		root = _gf_mul(root, 0x02)
	return r


static func _rs_rem(data: Array, div: Array) -> Array:
	var r := []
	r.resize(div.size())
	r.fill(0)
	for b in data:
		var f: int = b ^ r.pop_front()
		r.append(0)
		for i in div.size():
			r[i] ^= _gf_mul(div[i], f)
	return r


func _add_ecc(words: PackedByteArray) -> Array:
	var nb: int = BLOCKS_M[version]
	var ecl: int = ECC_M[version]
	var raw := _raw_modules(version) / 8
	var n_short := nb - raw % nb
	var short_len := raw / nb
	var div := _rs_divisor(ecl)
	var blocks := []
	var k := 0
	for i in nb:
		var len := short_len - ecl + (0 if i < n_short else 1)
		var dat := Array(words.slice(k, k + len))
		k += len
		var ecc := _rs_rem(dat, div)
		if i < n_short:
			dat.append(0)
		blocks.append(dat + ecc)
	var out := []
	for i in blocks[0].size():
		for j in blocks.size():
			if i != short_len - ecl or j >= n_short:
				out.append(blocks[j][i])
	return out


func _draw_codewords(data: Array) -> void:
	var i := 0
	var right := size - 1
	while right >= 1:
		if right == 6:
			right = 5
		for vert in size:
			for j in 2:
				var x := right - j
				var up := ((right + 1) & 2) == 0
				var y := size - 1 - vert if up else vert
				if not _func[y][x] and i < data.size() * 8:
					modules[y][x] = ((data[i >> 3] >> (7 - (i & 7))) & 1) == 1
					i += 1
		right -= 2


func _apply_mask(m: int) -> void:
	for y in size:
		for x in size:
			if _func[y][x]:
				continue
			var inv: bool
			match m:
				0: inv = (x + y) % 2 == 0
				1: inv = y % 2 == 0
				2: inv = x % 3 == 0
				3: inv = (x + y) % 3 == 0
				4: inv = (x / 3 + y / 2) % 2 == 0
				5: inv = x * y % 2 + x * y % 3 == 0
				6: inv = (x * y % 2 + x * y % 3) % 2 == 0
				_: inv = ((x + y) % 2 + x * y % 3) % 2 == 0
			if inv:
				modules[y][x] = not modules[y][x]


## A simplified penalty score (runs, 2x2 blocks, dark balance) to pick a readable mask.
func _penalty() -> int:
	var p := 0
	var dark := 0
	for y in size:
		var run := 1
		var run2 := 1
		for x in size:
			if modules[y][x]:
				dark += 1
			if x > 0:
				if modules[y][x] == modules[y][x - 1]:
					run += 1
					if run == 5:
						p += 3
					elif run > 5:
						p += 1
				else:
					run = 1
				if modules[x][y] == modules[x - 1][y]:
					run2 += 1
					if run2 == 5:
						p += 3
					elif run2 > 5:
						p += 1
				else:
					run2 = 1
			if x > 0 and y > 0:
				var c: bool = modules[y][x]
				if c == modules[y][x - 1] and c == modules[y - 1][x] and c == modules[y - 1][x - 1]:
					p += 3
	var total := size * size
	var k := ceili(absf(dark * 20 - total * 10) / total) - 1
	p += maxi(0, k) * 10
	return p


## The code as a black-on-white image with a quiet zone, one pixel per module.
func image(border := 2) -> Image:
	var n := size + border * 2
	var img := Image.create(n, n, false, Image.FORMAT_L8)
	img.fill(Color.WHITE)
	for y in size:
		for x in size:
			if modules[y][x]:
				img.set_pixel(x + border, y + border, Color.BLACK)
	return img


static func texture(text: String) -> Texture2D:
	var q := make(text)
	return ImageTexture.create_from_image(q.image()) if q else null
