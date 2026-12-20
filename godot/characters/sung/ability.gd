# Dodges deal 5. At 0 HP, rise as the Shadow Monarch.
extends Ability


func on_dodge(_attacker) -> void:
	if p.ab():
		g.damage(opp, 5, "ability", p)


func on_death() -> bool:
	p.become("sung_monarch", 100)
	p.maxhp = 100
	return true


func hp_eff() -> int:
	return maxi(1, p.hp + 100)


func info() -> Array:
	return ["Shadow Monarch at 0 HP"]
