# Starshower: once, at 50 HP or less, Rock +15, Paper +20, Scissors +5 and a guaranteed dodge
# (the bonus ends with the dodge). Each dodge gives Rock +10.
extends Ability

var star = false
var star_used = false


func init() -> void:
	star = false
	star_used = false


func start_turn() -> void:
	if not star_used and p.hp <= 50 and p.ab():
		star_used = true
		star = true
		p.bonus.R += 15
		p.bonus.P += 20
		p.bonus.S += 5
		g.say("%s: Starshower!" % p.label, "big")


func forced_dodge(dmg: int) -> bool:
	return star and dmg > 0


func would_dodge(dmg: int) -> Variant:
	if star and dmg > 0:
		return 1.0
	return super.would_dodge(dmg)


func on_dodge(_attacker) -> void:
	if star:
		star = false
		p.bonus.R -= 15
		p.bonus.P -= 20
		p.bonus.S -= 5
	if p.ab():
		p.bonus.R += 10


func info() -> Array:
	return ["Starshower active"] if star else []
