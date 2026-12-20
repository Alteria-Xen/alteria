# Stamina Depletion: take 10 damage each time you attack.
extends Ability


func on_attack_used(_m: String) -> void:
	if p.ab():
		g.damage(p, 10, "ability")


func info() -> Array:
	return ["Stamina Depletion: -10 per attack"]
