# Crystals: +1 at the end of each turn you don't block, +1 per Rock, -1 per Scissors (Scissors
# needs 1). Spend crystals at the start of a turn on upgrades from the list.
extends Ability

## [id, cost, description]
const UPGRADES := [
	["blk", 4, "Block cooldown -1 (once)"], ["heal", 5, "Heal 10"], ["guard", 5, "Take 10 less damage for 2 turns"],
	["soak", 6, "Inflict 2 Soak"], ["R", 6, "Rock +15"], ["P", 6, "Paper +15"], ["S", 6, "Scissors +15"],
	["poison", 7, "Inflict 2 Poison"], ["burn", 7, "Inflict Burn (2 turns)"], ["dR", 7, "Disable their Rock (2 turns)"],
	["dP", 7, "Disable their Paper (2 turns)"], ["dS", 7, "Disable their Scissors (2 turns)"],
	["para", 8, "Inflict Paralysis (2 turns)"], ["negate", 9, "Negate all incoming damage this turn; they can't block"],
	["blacken", 9, "Inflict Blacken (2 turns)"],
	["nuke", 2, "Deal 5 damage (2 crystals)"],
]

var cr = 0
var blocked_turn = false
var cd_bought = false
var bought_r = false
var bought = {}
var guard = 0
var shield = false


func unnegatable() -> bool:
	return true


func init() -> void:
	cr = 0; blocked_turn = false; cd_bought = false; bought_r = false; bought = {}; guard = 0; shield = false


func on_block_used() -> void:
	blocked_turn = true


func on_attack_used(m: String) -> void:
	if m == "R":
		cr += 1
	if m == "S":
		cr = maxi(0, cr - 1)


# Scissors costs 1 crystal, so it can't be played with 0 (always the case on turn 1)
func moves() -> Array:
	return super.moves().filter(func(m): return not (m == "S" and cr < 1))


func end_turn() -> void:
	if not blocked_turn:
		cr += 1
	blocked_turn = false
	if guard > 0:
		guard -= 1
		if not guard:
			p.dmg_reduction = 0
	if shield:
		shield = false
		p.immune_damage = false
		opp.block_disabled_by.erase("malygos")


func start_turn() -> void:
	if not p.auto:
		return
	var o = opp
	if floori(cr / 2.0) * 5 >= o.hp:
		var pairs := ceili(o.hp / 5.0)
		cr -= 2 * pairs
		g.damage(o, 5 * pairs, "ability", p)
		return
	if not cd_bought and cr >= 4:
		cr -= 4
		cd_bought = true
		p.blk_base -= 1
		return
	if not bought_r and cr >= 6:
		cr -= 6
		bought_r = true
		p.bonus.R += 15
		return
	if cr >= 12:
		var pairs := floori(cr / 2.0)
		g.damage(o, 5 * pairs, "ability", p)
		cr -= 2 * pairs


func choices() -> Array:
	var out := []
	for u in UPGRADES:
		var id: String = u[0]
		if cr >= u[1] and not (id == "blk" and cd_bought) and not (id in Rules.BASIC and bought.has(id)):
			out.append(Rules.choice(id, "%s — %s crystals" % [u[2], u[1]]))
	return out


func choose(id: String) -> void:
	var u: Array = UPGRADES.filter(func(x): return x[0] == id)[0]
	var o = opp
	cr -= u[1]
	g.say("%s spends %s crystals: %s" % [p.label, u[1], u[2]], "big")
	match id:
		"blk":
			cd_bought = true
			p.blk_base -= 1
		"heal":
			p.heal(10)
		"guard":
			guard = 2
			p.dmg_reduction = 10
		"soak":
			o.inflict("soak", 2)
		"R", "P", "S":
			bought[id] = true
			p.bonus[id] += 15
		"poison":
			o.inflict("poison", 2)
		"burn":
			o.inflict("burn", 2)
		"dR", "dP", "dS":
			o.disabled[id[1]] = 2
		"para":
			o.inflict("para", 2)
		"negate":
			shield = true
			p.immune_damage = true
			o.block_disabled_by["malygos"] = true
		"blacken":
			o.inflict("blacken", 2)
		"nuke":
			g.damage(o, 5, "ability", p)


func info() -> Array:
	return ["Crystals: %s" % cr]
