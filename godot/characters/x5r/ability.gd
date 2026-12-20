# Hybrid Theory: each dodge gives +5 to every attack but costs 5 HP.
extends Ability


func on_dodge(_attacker) -> void:
	if p.ab():
		for k in Rules.BASIC:
			p.bonus[k] += 5
		g.damage(p, 5, "ability")


func info() -> Array:
	return ["Hybrid Theory: +%s" % p.bonus.R] if p.bonus.R else []
