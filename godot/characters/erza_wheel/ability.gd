# Heaven's Wheel: +10 damage (max +20) each time the opponent repeats the same attack.
extends ErzaBase

var wheel = 0


func init() -> void:
	wheel = 0


func temp_bonus(_m: String) -> int:
	return wheel if p.ab() else 0


func end_turn() -> void:
	var o = opp
	if o.last_move in Rules.BASIC and o.prev_move == o.last_move and wheel < 20:
		wheel += 10
		g.say("Heaven's Wheel: +10 (now +%s)" % wheel, "status")


func info() -> Array:
	return ["Heaven's Wheel: +%s" % wheel]
