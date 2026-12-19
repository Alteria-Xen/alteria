# Shared by Erza and her armors. Requip: after turn 2, a block lets you change armor.
class_name ErzaBase
extends Ability

const ARMORS := {"erza_wheel": "Heaven's Wheel", "erza_ataraxia": "Ataraxia", "erza_clearheart": "Clear Heart"}

var requip_pending = false


func can_requip() -> bool:
	return p.cur_turn > 2 and p.ab()


func on_block_used() -> void:
	if not can_requip():
		return
	if p.auto:
		if p.card_id != "erza_wheel":
			requip("erza_wheel")
			p.blk_cd = 2
	else:
		requip_pending = true


func choices() -> Array:
	if not requip_pending:
		return []
	var out := []
	for id in ARMORS:
		if id != p.card_id:
			out.append(Rules.choice(id, "Requip: %s" % ARMORS[id], Cards.get_card(id).text))
	return out


func choose(id: String) -> void:
	var cd: int = p.blk_cd
	requip(id)
	p.blk_cd = cd
	p.set_field("requip_pending", false)  # the new armor's ability


func after_choices() -> void:
	requip_pending = false


func requip(id: String) -> void:
	p.become(id, p.hp)
	p.maxhp = 100
