# Ice: +1 per hit or dodge. At 7, become Red Khion (the opponent's Frost melts away).
extends Ability

var ice = 0


func unnegatable() -> bool:
	return true


func init() -> void:
	ice = 0


func on_win(_m: String, dealt: int, _om) -> void:
	if dealt > 0:
		ice += 1


func on_dodge(_attacker) -> void:
	ice += 1


func start_turn() -> void:
	if p.auto and ice >= 7:
		red_khion()


func choices() -> Array:
	return [Rules.choice("red", "Become Red Khion", Cards.get_card("khion_red").text)] if ice >= 7 else []


func choose(_id: String) -> void:
	red_khion()


# Switching removes all Frost from the opponent; Red Khion can apply it fresh.
func red_khion() -> void:
	var o = opp
	if o.frost_stacks:
		g.say("%s's Frost melts away" % o.label, "status")
	o.frost_stacks = 0
	o.frostbite = 0
	p.ice_used = {}
	p.become("khion_red", p.hp)


func bonus_value(_x: String, _ox, outcome: String) -> float:
	return 0.08 if outcome == "hit" else 0.0


func info() -> Array:
	return ["Ice: %s/7" % ice]
