# Separated Body: after the first 5 turns, take 5 damage at the end of every turn.
# Time Manipulation: a successful block undoes all damage from the previous turn (both sides),
# then you take 5; the block also inflicts 2 turns Blacken.
extends Ability


func end_turn() -> void:
	if p.cur_turn > 5 and p.ab() and not Rules.timer_stopped(p):
		g.damage(p, 5, "ability")


func block_events(_om, _amt: int) -> Array:
	if not p.ab():
		return []
	var t: int = g.turn - 1
	var mine: int = p.taken_log.get(t, 0)
	var theirs: int = p.dealt_log.get(t, 0)
	return [["bonus", p, float(mine - theirs) / opp.hp_eff() * 0.8 + 0.05]]


func on_block_success(_om, _amt: int) -> void:
	if not p.ab():
		return
	var t: int = g.turn - 1
	g.say("%s: Time Manipulation undoes last turn's damage" % p.label, "big")
	p.heal(p.taken_log.get(t, 0))
	opp.heal(p.dealt_log.get(t, 0))
	g.damage(p, 5, "ability")
	opp.inflict("blacken", 2)


func info() -> Array:
	return ["Separated Body: -5/turn" if p.cur_turn >= 5 else "Separated Body after turn 5"]
