# Sunrise: 3 guaranteed dodges instead of chances. After a dodge, both players swap basic
# attack damage for 3 turns and nobody can block or dodge.
extends Ability

var swap_turns = 0


func init() -> void:
	swap_turns = 0


func would_dodge(dmg: int) -> Variant:
	if p.no_dodge > 0 or p.dodges_left <= 0 or dmg <= 0:
		return null
	var o = opp
	var mine: int = p.base.R + p.base.P + p.base.S
	var theirs: int = o.base.R + o.base.P + o.base.S
	if theirs > mine or dmg >= 25 or dmg >= p.hp:
		return 1.0
	return null


func _swap() -> void:
	var o = opp
	var t = p.base
	p.base = o.base
	o.base = t


func on_dodge(_attacker) -> void:
	if not p.ab() or swap_turns > 0:
		return
	_swap()
	swap_turns = 3
	p.no_dodge = 3
	opp.no_dodge = 3
	opp.block_disabled_by["sunrise"] = true
	g.say("Sunrise: attack stats swapped for 3 turns, no block or dodge", "big")


func end_turn() -> void:
	if swap_turns > 0:
		swap_turns -= 1
		if swap_turns == 0:
			_swap()
			opp.block_disabled_by.erase("sunrise")
			g.say("Sunrise ends: stats swap back", "big")


func info() -> Array:
	return ["Sunrise: %s turn(s)" % swap_turns] if swap_turns else []
