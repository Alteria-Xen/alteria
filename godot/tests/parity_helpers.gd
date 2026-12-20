class_name Parity

static func pick(hr: Mulberry32, arr: Array):
	return arr[int(floor(hr.randf() * arr.size()))]
