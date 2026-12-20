# Rock draws inflict 1 Burn.
extends Ability


func tie_events(m: String, _om) -> Array:
	if m == "R" and p.ab():
		var o = opp
		return [["call", func(): o.inflict("burn", 1)], ["bonus", p, 10.0 / opp.hp_eff()]]
	return []
