# Phials: +1 per win or block (max 6). At 5, SAED: a special that beats Paper and Scissors for 45.
# At 6, -15 damage. Partbreaker: beat the same enemy attack 3 times to Break it (-5 damage, and
# it takes 5 more when it loses).
extends Ability

var beat = {"R": 0, "P": 0, "S": 0}
var broken = {}
var phials = 0


func special_names() -> Dictionary:
	return {"X": ["SAED", "🔥"]}


func init() -> void:
	beat = {"R": 0, "P": 0, "S": 0}
	broken = {}
	phials = 0


func specials() -> Array:
	if phials >= 5 and p.ab():
		return [Special.new("X", {"beats": ["P", "S"], "ties": ["R"], "dmg": 45, "label": "SAED", "icon": "🔥"})]
	return []


func temp_bonus(_m: String) -> int:
	return -15 if phials >= 6 else 0


func on_win(m: String, _dealt: int, om) -> void:
	if m != "X":
		phials = mini(6, phials + 1)
	if om in Rules.BASIC and p.ab():
		beat[om] += 1
		if beat[om] >= 3 and not broken.has(om):
			broken[om] = true
			var o = opp
			o.bonus[om] -= 5
			o.broken_extra[om] = o.broken_extra.get(om, 0) + 5
			g.say("Partbreaker: %s's %s is Broken" % [o.label, Rules.MOVE_NAMES[om]], "big")


func on_block_success(_om, _amt: int) -> void:
	phials = mini(6, phials + 1)


func on_attack_used(m: String) -> void:
	if m == "X":
		phials = 0


func bonus_value(_x: String, _ox, outcome: String) -> float:
	return 0.04 if outcome == "hit" or outcome == "blocked" else 0.0


func info() -> Array:
	var o := ["Phials: %s/6" % phials]
	if not broken.is_empty():
		var names := []
		for m in broken:
			names.append(Rules.MOVE_NAMES[m])
		o.append("Broken: %s" % Rules.join(names, ", "))
	return o
