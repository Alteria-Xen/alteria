# Blink: a guaranteed dodge on a cooldown. Recall (cooldown 8): heal the damage of the last
# 3 turns, clear bad statuses and roll back the opponent's effects from those turns.
extends Ability

const RECALL_CD := 8

var rcd = 0
var snaps = []


func init() -> void:
	rcd = 0
	snaps = []


func recent() -> int:
	var t: int = g.turn
	var total := 0
	for k in [t - 1, t - 2, t - 3]:
		total += p.taken_log.get(k, 0)
	return total


# What the opponent's effects on Tracer looked like at the start of each turn
func snap() -> void:
	var s := {"turn": g.turn, "base": p.base.duplicate(), "disabled": p.disabled.duplicate(), "cursed": p.cursed,
		"frost": p.frost_stacks, "frostbite": p.frostbite, "extra": p.extra_taken}
	for st in Rules.STATUSES:
		s[st] = p.get(st)
	snaps.append(s)
	if snaps.size() > 4:
		snaps.pop_front()


func recall() -> void:
	var t: int = g.turn
	var r := recent()
	g.say("%s: Recall!" % p.label, "big")
	p.heal(r)
	for k in [t - 1, t - 2, t - 3]:
		p.taken_log[k] = 0
	# statuses: all bad ones cleared; other effects rolled back to 3 turns ago
	p.burn = 0; p.para = 0; p.blacken = 0; p.poison = 0; p.soak = 0; p.negated = 0
	var s = null
	for x in snaps:
		if x.turn >= t - 3:
			s = x
			break
	if s == null and not snaps.is_empty():
		s = snaps[0]
	if s != null:
		for k in Rules.BASIC:
			if s.base[k] > p.base[k]:
				p.base[k] = s.base[k]
		for k in p.disabled.keys():
			if not s.disabled.has(k):
				p.disabled.erase(k)
		if not s.cursed:
			p.cursed = null
		p.frost_stacks = mini(p.frost_stacks, s.frost)
		if not s.frostbite:
			p.frostbite = 0
		p.extra_taken = mini(p.extra_taken, s.extra)
	opp.undo_effects_on_opp(t - 3)
	rcd = RECALL_CD


func start_turn() -> void:
	snap()
	if p.auto:
		var r := recent()
		if rcd == 0 and p.ab() and (r >= 30 or (r >= 15 and p.hp <= 20)):
			recall()
	if rcd > 0:
		rcd -= 1


func choices() -> Array:
	if rcd == 0 and p.ab() and recent() > 0:
		return [Rules.choice("recall", "Recall (heal %s, undo effects of the last 3 turns)" % recent())]
	return []


func choose(_id: String) -> void:
	recall()
	rcd = RECALL_CD - 1


func info() -> Array:
	return ["Blink: %s" % p.dodge_cd if p.dodge_cd else "Blink ready", "Recall: %s" % rcd if rcd else "Recall ready"]
