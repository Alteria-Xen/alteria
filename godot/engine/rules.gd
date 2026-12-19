## Shared constants and small helpers used by the engine and the abilities.
class_name Rules

const BEATS := {"R": "S", "P": "R", "S": "P"}
const BASIC := ["R", "P", "S"]
const BLOCK_COST := 0.035
const TIMER_FLAG := "timer_stopped"
const STATUSES := ["burn", "poison", "para", "holy", "blacken", "negated", "soak"]
const STATUS_NAMES := {"burn": "Burn", "poison": "Poison", "para": "Paralysis", "holy": "Holy", "blacken": "Blacken", "negated": "Negated", "soak": "Soak"}
const MOVE_NAMES := {"R": "Rock", "P": "Paper", "S": "Scissors", "B": "Block"}
const MOVE_ICONS := {"R": "✊", "P": "✋", "S": "✌️", "B": "🛡️"}

## The AI solver's iteration count. Tests lower it to run faster.
static var solver_iters := 3000


## A decision offered to a human player: {id, label, desc}.
static func choice(id: String, label: String, desc: String = "") -> Dictionary:
	return {"id": id, "label": label, "desc": desc}


## The first item of `arr` with the highest f(item) (ties go to the earliest).
static func argmax_by(arr: Array, f: Callable) -> Variant:
	var best = arr[0]
	var bv := -INF
	for x in arr:
		var v = f.call(x)
		if v > bv:
			bv = v
			best = x
	return best


static func timer_stopped(p) -> bool:
	return p.g.flags.has(TIMER_FLAG)


static func move_name(p, m: String) -> String:
	if MOVE_NAMES.has(m):
		return MOVE_NAMES[m]
	var sn: Dictionary = p.special_names()
	if sn.has(m):
		return sn[m][0]
	var sp = p.special(m)
	if sp:
		return sp.label
	var ml = p.move_label(m)
	if ml != null:
		return ml
	return m


static func move_icon(p, m: String) -> String:
	if MOVE_ICONS.has(m):
		return MOVE_ICONS[m]
	var sn: Dictionary = p.special_names()
	if sn.has(m):
		return sn[m][1]
	var sp = p.special(m)
	if sp:
		return sp.icon
	var mi = p.move_icon(m)
	if mi != null:
		return mi
	return "❔"


## Joins strings like JS Array.join.
static func join(arr: Array, sep: String) -> String:
	var parts := PackedStringArray()
	for x in arr:
		parts.append(str(x))
	return sep.join(parts)
