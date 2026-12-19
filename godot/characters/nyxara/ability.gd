# Ice element: her hits apply Frost (handled by the engine for every Ice card).
# Instinct: each dodge gives +5 damage (max +15) until her next hit.
# Cornered Beast: at 35 HP or less, dodge 60% and Scissors +5.
extends Ability

var instinct = 0
var cornered = false


func init() -> void:
	instinct = 0
	cornered = false


func start_turn() -> void:
	check_cornered()


func check_cornered() -> void:
	if not cornered and p.hp <= 35 and p.ab():
		cornered = true
		p.speed = ["chance", 0.6]
		p.bonus.S += 5
		g.say("%s: Cornered Beast! Dodge 60%%, Scissors +5" % p.label, "big")


func on_damaged(_amt: int, _src: String) -> void:
	check_cornered()


func temp_bonus(_m: String) -> int:
	return 5 * instinct if p.ab() else 0


func on_dodge(_attacker) -> void:
	if p.ab() and instinct < 3:
		instinct += 1
		g.say("%s: Instinct %s/3" % [p.label, instinct], "status")


func on_win(_m: String, _dealt: int, _om) -> void:
	if instinct > 0:
		instinct = 0


func bonus_value(x: String, _ox, outcome: String) -> float:
	# AI hint: a hit with an attack that hasn't applied Frost yet is worth a bit more
	if outcome != "hit" or (p.ice_used != null and p.ice_used.has(x)) or opp.frost_stacks >= 3:
		return 0.0
	return 8.0 / opp.hp_eff()


func info() -> Array:
	var o := ["Instinct: %s/3 (+%s)" % [instinct, 5 * instinct]]
	var used := []
	if p.ice_used != null:
		for k in p.ice_used:
			used.append(Rules.MOVE_NAMES.get(k, k))
	o.append("Frost applied with: %s" % (Rules.join(used, ", ") if not used.is_empty() else "nothing yet"))
	if cornered:
		o.append("Cornered Beast")
	return o
