# Rock has a 3-turn cooldown. Scissors adds a Dark Orb (resets after 5): Paper +5 per orb,
# Scissors +5 per 2 orbs. Paper wins inflict 2 Blacken.
extends Ability

var rcd = 0
var orbs = 0


func init() -> void:
	rcd = 0
	orbs = 0


func moves() -> Array:
	return super.moves().filter(func(m): return not (m == "R" and rcd > 0))


func temp_bonus(m: String) -> int:
	if not p.ab():
		return 0
	if m == "P":
		return 5 * orbs
	if m == "S":
		return 5 * floori(orbs / 2.0)
	return 0


func on_attack_used(m: String) -> void:
	if not p.ab():
		return
	if m == "R":
		rcd = 3
	if m == "S":
		orbs = 0 if orbs >= 5 else orbs + 1
		g.say("%s: Dark Orbs %s" % [p.label, orbs], "status")


func on_win(m: String, _dealt: int, _om) -> void:
	if p.ab() and m == "P":
		opp.inflict("blacken", 2)


func end_turn() -> void:
	if rcd > 0:
		rcd -= 1


func info() -> Array:
	return ["Dark Orbs: %s/5" % orbs, "Rock cooldown: %s" % rcd if rcd else "Rock ready"]
