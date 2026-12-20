# Takes no damage. Limiter: loses after 10 turns. Each loss lowers the opponent's block cooldown by 1.
extends Ability

var t0 = 0


func unnegatable() -> bool:
	return true


func init() -> void:
	t0 = g.turn
	p.immune_damage = true


func end_turn() -> void:
	if g.turn - t0 >= 10 and not Rules.timer_stopped(p):
		p.lost_by_ability = true
		g.say("Limiter reached!", "big")


func on_lose(_m: String, _om) -> void:
	var o = opp
	if o.blk_cd > 0:
		o.blk_cd -= 1
		g.say("Limiter: %s's block cooldown -1" % o.label, "status")


func hp_eff() -> int:
	return 400


func info() -> Array:
	return ["Limiter: %s/10 turns" % (g.turn - t0), "Takes no damage"]
