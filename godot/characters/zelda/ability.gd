# Phantom Slash: a special that beats Paper and Scissors for 35 and loses to Rock (taking double).
# Successful blocks deal 5.
extends Ability


func special_names() -> Dictionary:
	return {"Z": ["Phantom Slash", "🤙"]}


func specials() -> Array:
	if p.ab():
		return [Special.new("Z", {"beats": ["P", "S"], "loses": ["R"], "dmg": 35, "label": "Phantom Slash", "icon": "🤙"})]
	return []


func extra_on_loss(m: String, dmg: int) -> int:
	return dmg if m == "Z" else 0


func block_events(_om, _amt: int) -> Array:
	return [["abil", p, opp, 5]] if p.ab() else []
