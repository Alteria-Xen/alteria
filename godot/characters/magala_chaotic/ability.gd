# Chaotic Laserbeam: a special that beats everything for 40 damage (cooldown 7).
# Rage: each hit gives +5 damage and inflicts 1 Blacken.
extends Ability

var rage = 0
var lcd = 0


func special_names() -> Dictionary:
	return {"L": ["Chaotic Laserbeam", "🤘"]}


func init() -> void:
	rage = 0
	lcd = 0


func specials() -> Array:
	if lcd == 0 and p.ab():
		return [Special.new("L", {"beats_all": true, "dmg": 40, "label": "Chaotic Laserbeam", "icon": "🤘"})]
	return []


func temp_bonus(_m: String) -> int:
	return 5 * rage if p.ab() else 0


func on_attack_used(m: String) -> void:
	if m == "L":
		lcd = 7


func on_win(_m: String, dealt: int, _om) -> void:
	if dealt > 0 and p.ab():
		rage += 1
		opp.inflict("blacken", 1)


func end_turn() -> void:
	if lcd > 0:
		lcd -= 1


func info() -> Array:
	return ["Rage: +%s" % (5 * rage), "Laserbeam: %s" % lcd if lcd else "Laserbeam ready"]
