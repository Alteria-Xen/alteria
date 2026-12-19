# Dodges inflict 3 Blacken. Quicksilver: once, +15% dodge for 3 turns but -10 damage.
extends Ability

var qs = 0
var qs_used = false


func unnegatable() -> bool:
	return true


func init() -> void:
	qs = 0
	qs_used = false


func on_dodge(_attacker) -> void:
	opp.inflict("blacken", 3)


func start_turn() -> void:
	if p.auto and not qs_used and p.hp <= 40:
		quicksilver()


func quicksilver() -> void:
	qs_used = true
	qs = 3
	p.dodge_bonus = 0.15
	for k in Rules.BASIC:
		p.bonus[k] -= 10
	g.say("%s: Quicksilver!" % p.label, "big")


func choices() -> Array:
	return [Rules.choice("qs", "Quicksilver", "+15% dodge for 3 turns, but -10 damage")] if not qs_used else []


func choose(_id: String) -> void:
	quicksilver()


func end_turn() -> void:
	if qs > 0:
		qs -= 1
		if qs == 0:
			p.dodge_bonus = 0.0
			for k in Rules.BASIC:
				p.bonus[k] += 10


func info() -> Array:
	return ["Quicksilver: %s" % qs] if qs else []
