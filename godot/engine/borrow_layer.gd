## Kirby's Copy Ability and Megaman's Weapon Copy: the host keeps its own card and stats and
## takes on another card's abilities. Transformations are blocked while borrowing.
## The host ability (Kirby or Megaman) provides host_* hooks that run alongside the borrowed ones.
class_name BorrowLayer
extends AbilityLayer

var host: Ability
var saved_blocks := {}
var saved_bonus := {}


## Give `p` the abilities of card `id` (using `script`, by default that card's own).
static func borrow(p, id: String, script: Script = null) -> void:
	var host: Ability = p.beh.core() if not p.beh is BorrowLayer else p.beh.host
	var layer := BorrowLayer.new()
	layer.p = p
	layer.host = host
	layer.saved_blocks = p.opp.block_disabled_by.duplicate()
	layer.saved_bonus = p.bonus.duplicate()
	p.borrowed = id
	p._save_carry()
	layer.inner = p._make_ability(script if script else Cards.ability_script(id))
	layer.inner.outer = layer
	p.beh = layer
	layer.inner.init()
	if p.cur_turn <= 1:
		layer.inner.match_start()


## Back to the host's own abilities.
static func drop(p) -> void:
	var layer: BorrowLayer = p.beh
	for k in p.opp.block_disabled_by.keys():
		if not layer.saved_blocks.has(k):
			p.opp.block_disabled_by.erase(k)
	p.noblock = Cards.get_card(p.host_id).get("block") == null
	p.immune_damage = false
	p.dmg_reduction = 0
	p.extra_taken = 0
	p.bonus = layer.saved_bonus
	if p.borrowed == "chronos" and p.opp.beh.core().get_script() != Cards.ability_script("chronos"):
		p.g.flags.erase(Rules.TIMER_FLAG)
	p.card_id = p.host_id
	p.borrowed = null
	p._save_carry()
	p.beh = layer.host


func become(_id: String, _hp = null) -> void:
	g.say("%s can't transform with a borrowed ability" % p.label, "miss")


func on_death() -> bool:
	return false


func start_turn() -> void:
	host.host_start_turn()
	inner.start_turn()


func end_turn() -> void:
	inner.end_turn()
	host.host_end_turn()


func on_damaged(amt: int, src: String) -> void:
	inner.on_damaged(amt, src)
	host.host_on_damaged(amt, src)


func choices() -> Array:
	return host.host_choices() + inner.choices()


func choose(id: String) -> void:
	if id.begins_with("host:"):
		host.host_choose(id.substr(5))
	else:
		inner.choose(id)


func info() -> Array:
	return host.host_info() + inner.info()


func panel() -> Variant:
	return host.host_panel()


func layers() -> Array:
	return [self] + inner.layers() + [host]
