# Successful blocks deal 5. Ice Ball: every 3rd Rock win freezes the opponent (free hit) and
# gives them 3 Frost.
extends Ability

var rocks = 0


func init() -> void:
	rocks = 0


func block_events(_om, _amt: int) -> Array:
	return [["abil", p, opp, 5]] if p.ab() else []


func on_win(m: String, _dealt: int, _om) -> void:
	if m == "R" and p.ab():
		rocks += 1
		if rocks >= 3:
			rocks = 0
			opp.vulnerable = true
			g.add_frost(opp, 3, 3, "Freeze")
			g.say("Ice Ball! %s is frozen" % opp.label, "big")


func bonus_value(x: String, _ox, outcome: String) -> float:
	return 0.12 if x == "R" and outcome == "hit" else 0.0


func info() -> Array:
	return ["Ice Ball: %s/3 Rock wins" % rocks]
