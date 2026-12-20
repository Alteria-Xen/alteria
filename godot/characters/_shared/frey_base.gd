# Shared by Frey's three weapons. Weapon Swap: change weapon at turn start (cooldown 3).
# Fortitude (from the Shield): survive one fatal blow at 5 HP.
class_name FreyBase
extends Ability

const WEAPONS := {"frey_sword": "Sword", "frey_shield": "Shield", "frey_whip": "Whip"}

var swap_cd = null
var fort = false
var fort_used = false
var flurry = 0


func init() -> void:
	if swap_cd == null:
		swap_cd = 0
		fort = false
		fort_used = false
	flurry = 0


func choices() -> Array:
	if swap_cd > 0 or not p.ab():
		return []
	var out := []
	for id in WEAPONS:
		if id == p.card_id:
			continue
		var n: String = WEAPONS[id]
		if p.card_id == "frey_shield":
			out.append(Rules.choice(id, "Swap to %s%s" % [n, " · keep Fortitude" if fort else ""], Cards.get_card(id).text))
			if id != "frey_whip":
				out.append(Rules.choice(id + "|cd", "Swap to %s · block cooldown -1" % n, "Gives up Fortitude; %s blocks with cooldown %s" % [n, Cards.get_card(id).block - 1]))
		else:
			out.append(Rules.choice(id, "Swap to %s" % n, Cards.get_card(id).text))
	return out


func choose(choice: String) -> void:
	var parts := choice.split("|")
	var id := parts[0]
	var opt := parts[1] if parts.size() > 1 else ""
	var hp: int = p.hp
	if opt == "cd":
		fort = false
	p.become(id, hp)
	p.maxhp = 110
	p.set_field("swap_cd", 3)  # the new weapon's ability
	if opt == "cd":
		p.blk_base = maxi(0, p.blk_base - 1)
		g.say("%s: block cooldown reduced to %s" % [p.label, p.blk_base], "status")


func lethal_save(_dmg: int) -> bool:
	if fort and p.hp > 5 and p.ab():
		fort = false
		fort_used = true
		return true
	return false


func end_turn() -> void:
	if swap_cd > 0:
		swap_cd -= 1


func info() -> Array:
	var o := ["Weapon Swap: %s" % swap_cd if swap_cd else "Weapon Swap ready"]
	if fort:
		o.append("Fortitude ready")
	return o
