# Thunderclap: stores 10 damage per turn. Fall asleep (the opponent gets a free hit); next turn
# a win deals the stored damage + 2 Paralysis, unblockable; a draw deals half + 1 Paralysis.
extends Ability

var stored = 0
var release = false
var slept = false


func init() -> void:
	stored = 0
	release = false
	slept = false


func start_turn() -> void:
	release = false
	if slept:
		slept = false
		release = true
		g.say("%s wakes: Thunderclap ready (%s)" % [p.label, stored], "big")
		return
	var o = opp
	if p.auto and p.ab() and stored >= 50 and o.best_atk() <= 30 and p.hp > o.best_atk() + 10:
		sleep()


func sleep() -> void:
	slept = true
	p.vulnerable = true
	g.say("%s falls asleep…" % p.label, "big")


func choices() -> Array:
	if not release and not slept and p.ab() and stored > 0:
		return [Rules.choice("sleep", "Fall asleep (stored %s)" % stored, "Opponent gets a free hit; next turn a win deals the stored damage + 2 Paralysis, unblockable")]
	return []


func choose(_id: String) -> void:
	sleep()


func temp_bonus(m: String) -> int:
	return stored - p.base[m] - p.bonus[m] if release else 0


func unblockable(_m: String) -> bool:
	return release


func tie_events(_m: String, _om) -> Array:
	if release:
		var o = opp
		return [["abil", p, opp, floori(stored / 2.0)], ["call", func(): o.inflict("para", 1)]]
	return []


func on_win(_m: String, _dealt: int, _om) -> void:
	if release:
		opp.inflict("para", 2)


func end_turn() -> void:
	if release:
		stored = 0
		release = false
	elif not slept:
		stored += 10


func info() -> Array:
	var o := ["Thunderclap: %s" % stored]
	if release:
		o.append("Releasing!")
	return o
