# Summons: starts with 2 Skeletons. Paper/Scissors wins give 1 MP. Skeleton (2 MP): 5 damage per
# turn, 1 HP. Demon (5 MP): 10 damage per turn, 2 HP. Summons block all attack damage.
extends Ability

var summons = []
var mp = 0


func unnegatable() -> bool:
	return true


func init() -> void:
	summons = [["skel", 1], ["skel", 1]]
	mp = 0


func absorb(dmg: int, src: String) -> int:
	if src == "atk" and not summons.is_empty():
		g.say("A summon shields Grezhul", "dodge")
		return 0
	return dmg


func on_lose(_m: String, _om) -> void:
	if not summons.is_empty():
		var s = summons[0]
		for z in summons:
			if z[1] < s[1]:
				s = z
		s[1] -= 1
		if s[1] <= 0:
			summons.erase(s)
			g.say("A %s is destroyed" % ("Skeleton" if s[0] == "skel" else "Demon"), "status")


func on_win(m: String, _dealt: int, _om) -> void:
	if m in ["P", "S"]:
		mp += 1


func counts() -> Array:
	var nsk := 0
	for s in summons:
		if s[0] == "skel":
			nsk += 1
	return [nsk, summons.size() - nsk]


func start_turn() -> void:
	if not p.auto:
		return
	var c := counts()
	var nsk: int = c[0]
	var nde: int = c[1]
	while true:
		if mp >= 2 and nsk < 5:
			mp -= 2
			summons.append(["skel", 1])
			nsk += 1
		elif mp >= 5 and nde < 3:
			mp -= 5
			summons.append(["demon", 2])
			nde += 1
		else:
			break


func choices() -> Array:
	var c := counts()
	var out := []
	if mp >= 2 and c[0] < 5:
		out.append(Rules.choice("skel", "Summon Skeleton (2 MP)", "5 damage per turn, 1 HP"))
	if mp >= 5 and c[1] < 3:
		out.append(Rules.choice("demon", "Summon Demon (5 MP)", "10 damage per turn, 2 HP"))
	return out


func choose(id: String) -> void:
	if id == "skel":
		mp -= 2
		summons.append(["skel", 1])
	else:
		mp -= 5
		summons.append(["demon", 2])
	g.say("%s summons a %s" % [p.label, "Skeleton" if id == "skel" else "Demon"], "big")


func end_turn() -> void:
	var d := 0
	for s in summons:
		d += 5 if s[0] == "skel" else 10
	if d:
		g.damage(opp, d, "ability", p)


func bonus_value(x: String, _ox, outcome: String) -> float:
	return 6.0 / opp.hp_eff() if outcome == "hit" and x in ["P", "S"] else 0.0


func hp_eff() -> int:
	return maxi(1, p.hp + 15 * summons.size())


func info() -> Array:
	var c := counts()
	return ["MP: %s" % mp, "Skeletons: %s/5, Demons: %s/3" % [c[0], c[1]], "Summons block all attack damage"]


func panel() -> Variant:
	var items := []
	for s in summons:
		var skel: bool = s[0] == "skel"
		items.append({"card_id": "grezhul_skel" if skel else "grezhul_demon", "label": "Skeleton · 5 dmg" if skel else "Demon · 10 dmg", "note": "%s HP" % s[1]})
	return {"title": "Summons (deal damage at end of turn)", "items": items}
