# Berserk: toggle at the start of any round. +10 Rock, +15 Paper, +15 Scissors,
# but take 5 damage at the end of each round. A fatal blow while active leaves you at 5 HP.
extends Ability

const ADD := {"R": 10, "P": 15, "S": 15}
var berserk = false


func init() -> void:
	berserk = false


func start_turn() -> void:
	if not p.ab() or not p.auto:
		return
	var o = opp
	var kill_range: bool = o.hp + o.armor <= maxi(maxi(p.base.R + ADD.R, p.base.P + ADD.P), p.base.S + ADD.S)
	var danger: bool = p.hp <= o.best_atk() + 5
	berserk = (kill_range or danger) and p.hp > 5


func choices() -> Array:
	if not p.ab():
		return []
	if berserk:
		return [Rules.choice("off", "Turn Berserk OFF")]
	if p.hp > 5:
		return [Rules.choice("on", "Turn Berserk ON", "+10 Rock, +15 Paper, +15 Scissors; take 5 at the end of each turn")]
	return []


func choose(id: String) -> void:
	berserk = id == "on"
	g.say("%s: Berserk %s" % [p.label, "ON" if berserk else "OFF"], "big")


func temp_bonus(m: String) -> int:
	return ADD[m] if berserk and p.ab() else 0


func end_turn() -> void:
	if berserk and p.ab():
		g.damage(p, 5, "ability")


func lethal_save(_dmg: int) -> bool:
	if berserk and p.hp > 5:
		berserk = false
		return true
	return false


func info() -> Array:
	return ["Berserk ON" if berserk else "Berserk off"]
