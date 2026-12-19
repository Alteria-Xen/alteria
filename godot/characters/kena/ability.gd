# Spirit World: once you've won with Rock, Paper and Scissors, enter it: Rock +20, Scissors +25,
# take 5 less damage, the opponent can't block. It breaks once they win with all three.
extends Ability

var won = {}
var sw = false
var used = false
var opp_hits = {}


func init() -> void:
	won = {}
	sw = false
	used = false
	opp_hits = {}


func on_win(m: String, _dealt: int, _om) -> void:
	if m in Rules.BASIC:
		won[m] = true
	if not used and won.size() == 3 and p.ab():
		sw = true
		used = true
		opp_hits = {}
		g.say("%s enters the Spirit World!" % p.label, "big")


func temp_bonus(m: String) -> int:
	return {"R": 20, "P": 0, "S": 25}[m] if sw and p.ab() else 0


func start_turn() -> void:
	sync()


func after_choices() -> void:
	sync()


func sync() -> void:
	if sw and p.ab():
		opp.block_disabled_by["kena"] = true
		p.dmg_reduction = 5
	else:
		opp.block_disabled_by.erase("kena")
		p.dmg_reduction = 0


func on_lose(_m: String, om) -> void:
	if sw and om in Rules.BASIC:
		opp_hits[om] = true
		if opp_hits.size() == 3:
			sw = false
			opp.inflict("soak", 2)
			opp.block_disabled_by.erase("kena")
			p.dmg_reduction = 0
			g.say("Spirit World is broken", "big")


func bonus_value(x: String, _ox, outcome: String) -> float:
	return 0.12 if outcome == "hit" and not used and x in Rules.BASIC and not won.has(x) else 0.0


func _names(s: Dictionary) -> String:
	var out := []
	for m in s:
		out.append(Rules.MOVE_NAMES[m])
	return Rules.join(out, ", ") if not out.is_empty() else "—"


func info() -> Array:
	if sw:
		return ["Spirit World active (they've won with: %s)" % _names(opp_hits)]
	return ["Spirit World used"] if used else ["Won with: %s" % _names(won)]
