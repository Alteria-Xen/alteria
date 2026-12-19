# Heaven's Wheel: an 11-turn cycle. Turns 6-9: +5 damage; turns 9-10: the opponent can't block;
# turn 10: every attack deals 50.
extends Ability

var t0 = 0


func init() -> void:
	t0 = g.turn


func phase() -> int:
	return 0 if Rules.timer_stopped(p) else (g.turn - t0) % 11


func temp_bonus(m: String) -> int:
	var ph := phase()
	if ph == 10:
		return 50 - p.base[m] - p.bonus[m]
	return 5 if ph > 5 else 0


func start_turn() -> void:
	sync()


func after_choices() -> void:
	sync()


func sync() -> void:
	if phase() > 8:
		opp.block_disabled_by["shagaru"] = true
	else:
		opp.block_disabled_by.erase("shagaru")


func info() -> Array:
	return ["Heaven's Wheel: turn %s/10" % phase()]
