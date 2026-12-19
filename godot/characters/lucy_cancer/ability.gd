# Scissors draws deal 5 damage.
extends Ability


func tie_events(m: String, _om) -> Array:
	return [["abil", p, opp, 5]] if m == "S" and p.ab() else []
