# Toga's disguise: she fights as the copied card, behind 20 temporary HP. When those are gone,
# she turns back into Toga at the end of the turn.
class_name TogaLayer
extends AbilityLayer

var temp = 0
var toga_broken = false
var toga_blocks := {}
var toga_maxhp := 0


static func wrap(a: Ability, blocks: Dictionary, maxhp: int) -> TogaLayer:
	var t := TogaLayer.new()
	t.p = a.p
	t.inner = a
	t.toga_blocks = blocks
	t.toga_maxhp = maxhp
	a.outer = t
	return t


func display_name() -> String:
	return "Toga as %s" % Cards.get_card(p.card_id).name


func absorb(dmg: int, src: String) -> int:
	if temp > 0 and dmg > 0:
		var a := mini(temp, dmg)
		temp -= a
		dmg -= a
		g.say("%s Toga's disguise absorbs %s (temporary HP %s)" % [p.pname, a, temp], "armor")
		if temp <= 0:
			toga_broken = true
			g.say("The disguise breaks!", "big")
	if dmg > 0:
		dmg = inner.absorb(dmg, src)
	return dmg


func end_turn() -> void:
	inner.end_turn()
	if toga_broken:
		revert()


# The copied card transforms (e.g. Asta's Demon Form): stay disguised as the new form.
func become(id: String, hp = null) -> void:
	var t = temp
	var b = toga_broken
	var mh: int = p.maxhp
	var blocks := toga_blocks
	var tmh := toga_maxhp
	p.do_become(id, hp, null, func(a): return TogaLayer.wrap(a, blocks, tmh))
	p.beh.temp = t
	p.beh.toga_broken = b
	p.maxhp = mh


func hp_eff() -> int:
	return inner.hp_eff() + temp


func info() -> Array:
	return ["Disguise: %s temporary HP" % temp] + inner.info()


func revert() -> void:
	var o = p.opp
	for k in o.block_disabled_by.keys():
		if not toga_blocks.has(k):
			o.block_disabled_by.erase(k)
	if g.flags.has(Rules.TIMER_FLAG) and o.beh.core().get_script() != Cards.ability_script("chronos"):
		g.flags.erase(Rules.TIMER_FLAG)
	p.immune_damage = false
	p.dmg_reduction = 0
	p.extra_taken = 0
	temp = 0
	toga_broken = false
	var mh := toga_maxhp
	p.do_become("toga", p.hp)
	p.maxhp = mh
