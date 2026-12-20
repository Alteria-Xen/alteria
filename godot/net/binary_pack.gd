## BinaryPack, the message format PeerJS uses for its default "binary" connections
## (peerjs-js-binarypack 2.x). Big-endian, close to MessagePack. Lets the Godot game talk
## to the web pages (the phone controller pad.html and the web game) without changes.
class_name BinaryPack
extends RefCounted

const CHUNK_MTU := 16300


static func pack(v) -> PackedByteArray:
	var out := StreamPeerBuffer.new()
	out.big_endian = true
	_pack(out, v)
	return out.data_array


static func _pack(o: StreamPeerBuffer, v) -> void:
	match typeof(v):
		TYPE_NIL:
			o.put_u8(0xc0)
		TYPE_BOOL:
			o.put_u8(0xc3 if v else 0xc2)
		TYPE_INT:
			_pack_int(o, v)
		TYPE_FLOAT:
			# JS numbers: whole values go as integers
			if is_finite(v) and floorf(v) == v and absf(v) < 9.0e15:
				_pack_int(o, int(v))
			else:
				o.put_u8(0xcb)
				o.put_double(v)
		TYPE_STRING, TYPE_STRING_NAME:
			var b := String(v).to_utf8_buffer()
			var n := b.size()
			if n <= 0x0f:
				o.put_u8(0xb0 + n)
			elif n <= 0xffff:
				o.put_u8(0xd8)
				o.put_u16(n)
			else:
				o.put_u8(0xd9)
				o.put_u32(n)
			o.put_data(b)
		TYPE_PACKED_BYTE_ARRAY:
			var n: int = v.size()
			if n <= 0x0f:
				o.put_u8(0xa0 + n)
			elif n <= 0xffff:
				o.put_u8(0xda)
				o.put_u16(n)
			else:
				o.put_u8(0xdb)
				o.put_u32(n)
			o.put_data(v)
		TYPE_DICTIONARY:
			var n: int = v.size()
			if n <= 0x0f:
				o.put_u8(0x80 + n)
			elif n <= 0xffff:
				o.put_u8(0xde)
				o.put_u16(n)
			else:
				o.put_u8(0xdf)
				o.put_u32(n)
			for k in v:
				_pack(o, k)
				_pack(o, v[k])
		_:
			if v is Array or typeof(v) >= TYPE_PACKED_INT32_ARRAY:
				var n: int = v.size()
				if n <= 0x0f:
					o.put_u8(0x90 + n)
				elif n <= 0xffff:
					o.put_u8(0xdc)
					o.put_u16(n)
				else:
					o.put_u8(0xdd)
					o.put_u32(n)
				for x in v:
					_pack(o, x)
			else:
				_pack(o, str(v))


static func _pack_int(o: StreamPeerBuffer, n: int) -> void:
	if n >= -32 and n <= 127:
		o.put_u8(n & 0xff)
	elif n >= 0 and n <= 0xff:
		o.put_u8(0xcc)
		o.put_u8(n)
	elif n >= -128 and n <= 127:
		o.put_u8(0xd0)
		o.put_8(n)
	elif n >= 0 and n <= 0xffff:
		o.put_u8(0xcd)
		o.put_u16(n)
	elif n >= -32768 and n <= 32767:
		o.put_u8(0xd1)
		o.put_16(n)
	elif n >= 0 and n <= 0xffffffff:
		o.put_u8(0xce)
		o.put_u32(n)
	elif n >= -0x80000000 and n <= 0x7fffffff:
		o.put_u8(0xd2)
		o.put_32(n)
	else:
		o.put_u8(0xd3)
		o.put_64(n)


## Returns the decoded value, or null for bad data.
static func unpack(data: PackedByteArray):
	var s := StreamPeerBuffer.new()
	s.big_endian = true
	s.data_array = data
	var r = _unpack(s)
	return r


static func _unpack(s: StreamPeerBuffer):
	if s.get_position() >= s.get_size():
		return null
	var t := s.get_u8()
	if t < 0x80:
		return t
	if (t ^ 0xe0) < 0x20:
		return (t ^ 0xe0) - 0x20
	if (t ^ 0xa0) <= 0x0f:
		return _raw(s, t ^ 0xa0)
	if (t ^ 0xb0) <= 0x0f:
		return _str(s, t ^ 0xb0)
	if (t ^ 0x90) <= 0x0f:
		return _arr(s, t ^ 0x90)
	if (t ^ 0x80) <= 0x0f:
		return _map(s, t ^ 0x80)
	match t:
		0xc0, 0xc1, 0xd4, 0xd5, 0xd6, 0xd7:
			return null
		0xc2:
			return false
		0xc3:
			return true
		0xca:
			return s.get_float()
		0xcb:
			return s.get_double()
		0xcc:
			return s.get_u8()
		0xcd:
			return s.get_u16()
		0xce:
			return s.get_u32()
		0xcf:
			return s.get_u64()
		0xd0:
			return s.get_8()
		0xd1:
			return s.get_16()
		0xd2:
			return s.get_32()
		0xd3:
			return s.get_64()
		0xd8:
			return _str(s, s.get_u16())
		0xd9:
			return _str(s, s.get_u32())
		0xda:
			return _raw(s, s.get_u16())
		0xdb:
			return _raw(s, s.get_u32())
		0xdc:
			return _arr(s, s.get_u16())
		0xdd:
			return _arr(s, s.get_u32())
		0xde:
			return _map(s, s.get_u16())
		0xdf:
			return _map(s, s.get_u32())
	return null


static func _raw(s: StreamPeerBuffer, n: int) -> PackedByteArray:
	var r := s.get_data(n)
	return r[1] if r[0] == OK else PackedByteArray()


static func _str(s: StreamPeerBuffer, n: int) -> String:
	return _raw(s, n).get_string_from_utf8()


static func _arr(s: StreamPeerBuffer, n: int) -> Array:
	var a := []
	for i in n:
		if s.get_position() >= s.get_size():
			break
		a.append(_unpack(s))
	return a


static func _map(s: StreamPeerBuffer, n: int) -> Dictionary:
	var d := {}
	for i in n:
		if s.get_position() >= s.get_size():
			break
		var k = _unpack(s)
		d[k] = _unpack(s)
	return d


## Splits a packed message bigger than PeerJS's chunk size the way PeerJS does.
static func chunks(packed: PackedByteArray, id: int) -> Array[PackedByteArray]:
	var out: Array[PackedByteArray] = []
	if packed.size() <= CHUNK_MTU:
		out.append(packed)
		return out
	var total := ceili(packed.size() / float(CHUNK_MTU))
	for n in total:
		var part := packed.slice(n * CHUNK_MTU, mini(packed.size(), (n + 1) * CHUNK_MTU))
		out.append(pack({"__peerData": id, "n": n, "data": part, "total": total}))
	return out
