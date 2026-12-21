# Blood vials: +1 per hit or block (Scissors hits also heal 5). At 3, next turn she transforms
# into a copy of the opponent with 20 temporary HP, until those are gone.
extends Ability

const TOGA_TEMP := 20

var vials = 0
var pending = false
var temp = 0
var toga_broken = false


func init() -> void:
	vials = 0
	pending = false
	temp = 0
	toga_broken = false


func on_win(m: String, dealt: int, _om) -> void:
	if dealt > 0 and p.ab():
		if m == "S":
			p.heal(5)
		add_vial()


func on_block_success(_om, _amt: int) -> void:
	if p.ab():
		add_vial()


func add_vial() -> void:
	vials = mini(3, vials + 1)
	if vials >= 3 and not pending:
		pending = true
		g.say("%s: 3 blood vials. Transforms next turn" % p.label, "big")


func start_turn() -> void:
	if pending and p.ab():
		transform()


func transform() -> void:
	var o = opp
	var core: Ability = o.beh.core()
	var script: Script = core.get_script()
	if script == get_script():
		g.say("Toga copies Toga… nothing changes", "miss")
		pending = false
		vials = 0
		return
	var blocks: Dictionary = o.block_disabled_by.duplicate()
	var maxhp: int = p.maxhp
	var hp: int = p.hp
	var old_id: String = o.card_id
	pending = false
	vials = 0
	p.do_become(old_id, hp, script, func(a): return TogaLayer.wrap(a, blocks, maxhp))
	p.maxhp = maxhp
	var layer: TogaLayer = p.beh
	layer.temp = TOGA_TEMP
	layer.toga_broken = false
	if "weapon" in core:  # Beheaded: the copy holds the same weapon
		layer.inner.weapon = core.weapon
	g.say("%s Toga transforms into %s with %s temporary HP!" % [p.pname, Cards.get_card(old_id).name, TOGA_TEMP], "big")


func bonus_value(_x: String, _ox, outcome: String) -> float:
	return 8.0 / opp.hp_eff() if outcome == "hit" else 0.0


func info() -> Array:
	var o := ["Blood vials: %s/3" % vials]
	if pending:
		o.append("Transforms this turn")
	return o
