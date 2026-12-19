# Scissors draws deal 10.
extends Ability


func tie_events(m: String, _om) -> Array:
	return [["abil", p, opp, 10]] if m == "S" and p.ab() else []
