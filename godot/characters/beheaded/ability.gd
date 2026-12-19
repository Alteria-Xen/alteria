# Boss Stem Cells: before the match add up to 4 cells (+100 gold per turn each, +10 damage taken
# from attacks each). Gold Collect: +100 gold each turn, +100 for dealing damage or blocking.
# Weapon Shop: buy and swap to a weapon card at the start of a turn.
extends Ability

## Weapon code -> [name, cost in gold, card id]
const WEAPONS := {
	"CS": ["Cursed Sword", 0, "beheaded_cs"], "LS": ["Light Sword", 950, "beheaded_ls"], "TR": ["Abyssal Trident", 1200, "beheaded_tr"],
	"AS": ["Assault Shield", 1250, "beheaded_as"], "MM": ["Magic Missiles", 1300, "beheaded_mm"], "TS": ["Tombstone", 1300, "beheaded_ts"],
	"IS": ["Ice Shards", 1450, "beheaded_is"],
}

var weapon = null
var gold = 0
var cells = 0
var plan = "LS"
var charged = false
var after_block = false
var blocked_last = false
var wod_cd = 0
var wod_active = false
var triage_cd = 0
var triage_left = 4
var marks = 0
var ties = 0


func init() -> void:
	weapon = null; gold = 0; cells = 0; plan = "LS"
	charged = false; after_block = false; blocked_last = false
	wod_cd = 0; wod_active = false; triage_cd = 0; triage_left = 4; marks = 0; ties = 0


func set_cells(n: int) -> void:
	cells = n
	p.extra_taken = 10 * n


func equip(w: String) -> void:
	if outer is BorrowLayer:
		g.say("%s can't use that with a borrowed ability" % p.label, "miss")
		return
	var id: String = WEAPONS[w][2]
	var c := Cards.get_card(id)
	weapon = w
	p.card_id = id
	if w == "CS":
		p.hp = 5
	p.base = {"R": c.R, "P": c.P, "S": c.S}
	if c.get("block") == null:
		p.noblock = true
	else:
		p.noblock = false
		p.blk_base = c.block
	p.armor = maxi(p.armor, c.get("armor", 0))
	charged = false; marks = 0; ties = 0
	opp.block_disabled_by.erase("doom")
	g.say("%s Beheaded equips the %s!" % [p.pname, WEAPONS[w][0]], "big")


func start_turn() -> void:
	if p.auto and weapon == null and p.ab():
		var tgt: String = plan
		if tgt == "CS" and p.cur_turn == 1:
			equip("CS")
		elif tgt != "CS" and gold >= WEAPONS[tgt][1]:
			gold -= WEAPONS[tgt][1]
			equip(tgt)
	var w = weapon
	if (w == "IS" or w == "TS") and triage_left > 0 and triage_cd == 0 and p.maxhp - p.hp >= 10:
		g.say("%s: Emergency Triage" % p.label, "")
		p.heal(10)
		triage_left -= 1
		triage_cd = 4
	after_block = blocked_last
	blocked_last = false
	sync()


func sync() -> void:
	var w = weapon
	if w == "CS":
		opp.inflict("negated", 1)
	if w == "TS" and marks >= 2:
		opp.block_disabled_by["doom"] = true
	else:
		opp.block_disabled_by.erase("doom")


func weapon_desc(k: String) -> String:
	var c := Cards.get_card(WEAPONS[k][2])
	var blk: String = "no block" if c.get("block") == null else "block CD %s" % c.block
	var hp: String = "HP becomes 5!" if k == "CS" else "keeps your HP"
	var arm: String = (" · %s armor" % c.armor) if c.get("armor", 0) else ""
	return "R%s P%s S%s · %s%s · %s. %s" % [c.R, c.P, c.S, blk, arm, hp, c.text]


func choices() -> Array:
	var out := []
	if p.cur_turn == 1 and weapon == null and cells < 4:
		out.append(Rules.choice("cell", "Add a Boss Stem Cell (%s/4)" % cells, "+100 gold per turn, but +10 damage taken from attacks"))
	if p.ab():
		for k in WEAPONS:
			if k == weapon:
				continue
			if k == "CS" and p.cur_turn != 1:
				continue
			var cost: int = WEAPONS[k][1]
			if gold >= cost:
				out.append(Rules.choice("buy" + k, "Buy %s (%s gold)" % [WEAPONS[k][0], cost], weapon_desc(k)))
	return out


func choose(id: String) -> void:
	if id == "cell":
		set_cells(cells + 1)
		g.say("%s adds a stem cell (%s)" % [p.label, cells], "")
		return
	var k := id.substr(3)
	gold -= WEAPONS[k][1]
	equip(k)


func panel() -> Variant:
	var items := []
	for k in WEAPONS:
		var cost: int = WEAPONS[k][1]
		var note := "equipped" if k == weapon else ("turn 1 only" if k == "CS" and p.cur_turn > 1 else ("affordable" if gold >= cost else ""))
		items.append({"card_id": WEAPONS[k][2], "label": "%s · %s gold" % [WEAPONS[k][0], cost], "note": note})
	return {"title": "Weapon shop · %s gold" % gold, "items": items}


func temp_bonus(_m: String) -> int:
	var w = weapon
	var b := 0
	if (w == "TR" or w == "LS") and after_block:
		b += 10
	if w == "TR" and charged:
		b += 20
	if w == "LS" and marks >= 3:
		b += 10
	if w == "TS" and marks >= 6:
		b += 10
	return b


func extra_on_loss(_m: String, _dmg: int) -> int:
	return 20 if weapon == "TR" and charged else 0


func unblockable(_m: String) -> bool:
	return weapon == "MM"


# Wave of Denial: offered when a hit is about to land
func negate_offer(_dmg: int) -> Variant:
	if weapon in ["IS", "LS", "MM"] and wod_cd == 0 and not wod_active and p.ab():
		return "Wave of Denial: negate all damage this turn (cooldown 8)"
	return null


func auto_negate(dmg: int) -> bool:
	return dmg >= 25 or dmg >= p.hp


func do_negate() -> void:
	wod_active = true
	wod_cd = 9
	g.say("%s: Wave of Denial!" % p.label, "dodge")


func absorb(dmg: int, _src: String) -> int:
	if wod_active:
		g.say("Wave of Denial negates the damage", "dodge")
		return 0
	return dmg


func on_win(_m: String, dealt: int, _om) -> void:
	if dealt > 0:
		gold += 100
	var w = weapon
	if w == "TR":
		charged = dealt > 0
		if dealt > 0 and after_block:
			p.heal(15)
	if w == "AS" and dealt > 0 and after_block:
		p.heal(5)
	if w == "IS" and dealt > 0 and after_block:
		opp.vulnerable = true
		g.say("%s is frozen!" % opp.label, "big")
	if w == "TS" and dealt > 0:
		if marks >= 6:
			p.heal(10)
			marks = 0
		else:
			marks += 1


func on_lose(_m: String, _om) -> void:
	if weapon == "TR":
		charged = false


func on_tie(_m: String, _om) -> void:
	if weapon == "CS":
		ties += 1
		if ties >= 2:
			g.damage(p, 5, "ability")


func block_events(_om, _amt: int) -> Array:
	return [["abil", p, opp, 10]] if weapon == "AS" else []


func on_block_success(_om, _amt: int) -> void:
	gold += 100
	blocked_last = true
	if weapon == "LS" and marks < 3:
		marks += 1
	if weapon == "TS":
		marks += 1
		p.blk_cd = maxi(1, floori(p.blk_cd / 2.0))


func end_turn() -> void:
	gold += 100 + 100 * cells
	wod_active = false
	if wod_cd > 0:
		wod_cd -= 1
	if triage_cd > 0:
		triage_cd -= 1


func bonus_value(_x: String, _ox, outcome: String) -> float:
	return 0.08 if outcome == "blocked" else 0.0


func info() -> Array:
	var out := ["Gold: %s" % gold, "Stem cells: %s" % cells]
	if weapon == "CS":
		out.append("Ties: %s/2 (2nd tie = 5 damage)" % ties)
	if weapon == "LS" or weapon == "TS":
		out.append("Marks: %s" % marks)
	if weapon == "TR" and charged:
		out.append("Charged (+20)")
	if weapon in ["IS", "LS", "MM"]:
		out.append("Wave of Denial: %s" % wod_cd if wod_cd else "Wave of Denial ready")
	return out
