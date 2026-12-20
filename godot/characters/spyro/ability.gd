# Charge Attack: a special that beats Rock, loses to Paper and Scissors, deals 20 (30 boosted)
# even into a block, and can't be dodged. Super Charge: after a dodge, +10 for 3 turns.
extends Ability

var boost = 0


func special_names() -> Dictionary:
	return {"C": ["Charge Attack", "🤘"]}


func init() -> void:
	boost = 0


func specials() -> Array:
	if p.ab():
		return [Special.new("C", {"beats": ["R"], "loses": ["P", "S"], "dmg": 20 + (10 if boost else 0), "ignore_dodge": true, "label": "Charge Attack", "icon": "🤘"})]
	return []


func vs_block(m: String) -> Variant:
	return 20 + (10 if boost else 0) if m == "C" else null


func temp_bonus(m: String) -> int:
	return 10 if m == "S" and boost else 0


func on_dodge(_attacker) -> void:
	if p.ab():
		boost = 3


func end_turn() -> void:
	if boost > 0:
		boost -= 1


func info() -> Array:
	var o := ["Dodges left: %s" % p.dodges_left]
	if boost:
		o.append("Super Charge +10")
	return o
