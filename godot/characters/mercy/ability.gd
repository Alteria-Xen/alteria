# Hits heal 10 (20 with Holy). Valkyrie: after turn 7, Rock and Paper +15 for the rest of the
# game; blocking then gives you Holy.
extends Ability

var valk = false


func init() -> void:
	valk = false


func can_valk() -> bool:
	return not valk and p.cur_turn > 7 and not Rules.timer_stopped(p) and p.ab()


func start_turn() -> void:
	if p.auto and can_valk():
		valk = true


func choices() -> Array:
	return [Rules.choice("valk", "Activate Valkyrie", "Rock and Paper +15")] if can_valk() else []


func choose(_id: String) -> void:
	valk = true
	g.say("%s activates Valkyrie!" % p.label, "big")


func temp_bonus(m: String) -> int:
	return 15 if valk and m in ["R", "P"] and p.ab() else 0


func on_win(_m: String, dealt: int, _om) -> void:
	if dealt > 0 and p.ab():
		p.heal(10 * (2 if p.holy > 0 else 1))


func on_block_used() -> void:
	if valk:
		p.inflict("holy", 2)


func bonus_value(_x: String, _ox, outcome: String) -> float:
	return 10.0 / p.hp_eff() if outcome == "hit" else 0.0


func info() -> Array:
	return ["Valkyrie active" if valk else ("Valkyrie available" if p.cur_turn > 7 else "Valkyrie after turn 7")]
