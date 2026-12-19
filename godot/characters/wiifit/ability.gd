# Block + a guess: block while naming the attack you expect. A right guess lets the hit through;
# otherwise the block works and Deep Breathing starts: R50 P30 S15 for 4 turns (no blocking).
extends Ability

var alt = 0


func init() -> void:
	alt = 0


func moves() -> Array:
	var ms := super.moves()
	if "B" in ms and p.ab():
		ms.erase("B")
		ms.append_array(["BR", "BP", "BS"])
	return ms


func is_block(m: String) -> bool:
	return m.begins_with("B")


func special_clash(x: String, b, y: String) -> Variant:
	if not (x.begins_with("B") and x.length() == 2):
		return null
	var h := x[1]
	if y == h:
		return [["hit", b, p, y, b.atk(y), {}], ["blockfail", p]]
	if b.is_block(y):
		return [["bothblock"], ["call", func(): go_alt()], ["bonus", p, 0.15]]
	var amt: int = b.atk(y) if y in Rules.BASIC else 0
	return [["blocked", p, b, y, amt], ["call", func(): go_alt()], ["bonus", p, 0.15]]


func go_alt() -> void:
	alt = 4
	p.base = {"R": 50, "P": 30, "S": 15}
	p.blk_cd = 99
	g.say("%s: Deep Breathing! R50 P30 S15 for 4 turns" % p.label, "big")


func end_turn() -> void:
	if alt > 0:
		alt -= 1
		if alt == 0:
			p.base = {"R": 35, "P": 20, "S": 5}
			p.blk_cd = p.blk_base + p.soak + 1


func move_label(m: String) -> Variant:
	return "Block + %s" % Rules.MOVE_NAMES[m[1]] if m.length() == 2 and m[0] == "B" else m


func move_icon(m: String) -> Variant:
	return "🛡️" + Rules.MOVE_ICONS[m[1]] if m.length() == 2 and m[0] == "B" else "❔"


func info() -> Array:
	return ["Deep Breathing: %s turn(s)" % alt] if alt else []
