# Spike Ball: a special that loses to Rock and Paper, ties Scissors, deals 50 into a block, and
# inflicts 1 Poison when it loses.
extends Ability


func special_names() -> Dictionary:
	return {"K": ["Spike Ball", "🦀"]}


func specials() -> Array:
	if p.ab():
		return [Special.new("K", {"loses": ["R", "P"], "ties": ["S"], "dmg": 0, "label": "Spike Ball", "icon": "🦀"})]
	return []


func vs_block(m: String) -> Variant:
	return 50 if m == "K" else null


func on_lose(m: String, _om) -> void:
	if m == "K":
		opp.inflict("poison", 1)
