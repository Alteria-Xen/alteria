# Copy Ability: a special move that beats Paper and Scissors and loses to Rock. If it wins,
# Kirby copies the opponent's abilities until it takes damage. 3-turn cooldown.
extends Ability

var ccd = null


func special_names() -> Dictionary:
	return {"K": ["Copy Ability", "🐾"]}


func init() -> void:
	p.host_id = "kirby"
	if ccd == null:
		ccd = 0
	p.borrowed = null


func specials() -> Array:
	if ccd == 0 and p.ab():
		return [Special.new("K", {"beats": ["P", "S"], "loses": ["R"], "dmg": 0, "label": "Copy Ability", "icon": "🐾"})]
	return []


func on_attack_used(m: String) -> void:
	if m == "K":
		ccd = 3


func on_win(m: String, _dealt: int, _om) -> void:
	if m != "K":
		return
	var o = opp
	var script: Script = o.beh.core().get_script()
	if script in [Cards.BASE_ABILITY, Cards.ability_script("kirby"), Cards.ability_script("megaman")]:
		g.say("%s copies… nothing to copy" % p.label, "miss")
		return
	g.say("%s copies %s's abilities until it takes damage!" % [p.label, o.display_name()], "big")
	BorrowLayer.borrow(p, o.card_id, script)


func end_turn() -> void:
	if ccd > 0:
		ccd -= 1


func bonus_value(x: String, _ox, outcome: String) -> float:
	return 0.12 if x == "K" and outcome == "hit" else 0.0


func info() -> Array:
	return ["Copy: %s turn(s)" % ccd if ccd else "Copy Ability ready"]


# ---------------------------------------------------------------- while a copied ability is active
func host_start_turn() -> void:
	pass


func host_end_turn() -> void:
	if ccd > 0:
		ccd -= 1


func host_on_damaged(amt: int, _src: String) -> void:
	if amt > 0 and p.borrowed:
		g.say("%s loses the copied ability" % p.label, "status")
		BorrowLayer.drop(p)


func host_choices() -> Array:
	return []


func host_choose(_id: String) -> void:
	pass


func host_info() -> Array:
	return ["Copied: %s" % Cards.get_card(p.borrowed).name]


func host_panel() -> Variant:
	return {"title": "Copied ability", "items": [{"card_id": p.borrowed, "label": Cards.get_card(p.borrowed).name, "note": "until Kirby takes damage"}]}
