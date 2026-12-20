# Nightmare: every 7 awake rounds, put the opponent to sleep (vulnerable 1 turn). While awake,
# Paper inflicts 1 turn Blacken. Dreameater: during Nightmare Rock deals 20 + heals 20,
# Paper deals 40, Scissors heals 40.
extends Ability

var awake_rounds = 0
var nightmare = false


func init() -> void:
	awake_rounds = 0
	nightmare = false


func is_ready() -> bool:
	return awake_rounds >= 7 and p.ab() and not Rules.timer_stopped(p)


func start_turn() -> void:
	nightmare = false
	if p.auto and is_ready():
		cast()


func cast() -> void:
	awake_rounds = 0
	nightmare = true
	opp.vulnerable = true
	g.say("%s: Nightmare! %s falls asleep" % [p.label, opp.label], "big")


func choices() -> Array:
	if is_ready() and not nightmare:
		return [Rules.choice("nightmare", "Cast Nightmare", "Opponent falls asleep: you get a free Dreameater attack (pick heal, damage, or half of both)")]
	return []


func choose(_id: String) -> void:
	cast()


func temp_bonus(m: String) -> int:
	return {"R": 15, "P": 40, "S": -10}[m] if nightmare else 0


func free_hit_label(m: String) -> Variant:
	if not nightmare:
		return null
	return {"R": "Rock: 20 damage + heal 20", "P": "Paper: 40 damage", "S": "Scissors: heal 40"}[m]


func on_win(m: String, _dealt: int, _om) -> void:
	if nightmare:
		if m == "R":
			p.heal(20)
		if m == "S":
			p.heal(40)
	elif m == "P" and p.ab():
		opp.inflict("blacken", 1)


func end_turn() -> void:
	if not nightmare:
		awake_rounds += 1


func info() -> Array:
	return ["Dreameater active" if nightmare else "Nightmare: %s/7" % mini(7, awake_rounds)]
