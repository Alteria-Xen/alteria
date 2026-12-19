# Counter: a special that blocks the attack and hits back for its full damage (25 if they block).
# Recharges when you block.
extends Ability

var counter_ready = true


func special_names() -> Dictionary:
	return {"C": ["Counter", "🤚"]}


func init() -> void:
	counter_ready = true


func moves() -> Array:
	var ms := super.moves()
	if counter_ready and p.ab():
		ms.append("C")
	return ms


func on_block_used() -> void:
	counter_ready = true


func special_clash(x: String, b, y: String) -> Variant:
	if x != "C":
		return null
	if b.is_block(y):
		return [["abil", b, p, 25]]
	var hs: Array = b.hands(y)
	var amt: int = b.atk(hs[0]) if hs.size() > 1 else b.atk(y)
	return [["blocked", p, b, y, amt], ["abil", p, b, amt]]


func on_attack_used(m: String) -> void:
	if m == "C":
		counter_ready = false


func info() -> Array:
	return ["Counter ready" if counter_ready else "Counter recharges on block"]
