# Weapon Copy System: 3 random abilities per match; toggle one at the start of a turn.
# While one is on, damage is R25 P15 S10 (R35 P20 S15 when off).
extends Ability

## Cards Megaman can't get: transforming cards, other copiers, forms and hidden cards.
const EXCLUDED := ["kirby", "megaman", "toga", "beheaded", "lucy", "erza", "frey_sword", "goku", "khion", "magala", "asta", "sung"]

var weapons = null
var mm_toggled = false


static func pool() -> Array:
	var out := []
	for id in Cards.ids():
		var c := Cards.get_card(id)
		if Cards.has_ability(id) and not c.get("form", false) and not c.get("hidden", false) and not id in EXCLUDED:
			out.append(id)
	return out


func init() -> void:
	p.host_id = "megaman"
	p.borrowed = null
	if weapons == null:
		var pl := pool()
		weapons = []
		while weapons.size() < 3:
			var i := int(floor(g.rand() * pl.size()))
			weapons.append(pl[i])
			pl.remove_at(i)


func start_turn() -> void:
	host_start_turn()
	if p.auto and p.cur_turn == 1:
		host_choose(weapons[0])


func choices() -> Array:
	return host_choices()


func choose(id: String) -> void:
	host_choose(id.trim_prefix("host:"))


func info() -> Array:
	return host_info()


func panel() -> Variant:
	return host_panel()


# ---------------------------------------------------------------- also used while an ability is on
func host_start_turn() -> void:
	mm_toggled = false


func host_end_turn() -> void:
	pass


func host_on_damaged(_amt: int, _src: String) -> void:
	pass


func host_choices() -> Array:
	if mm_toggled or not p.ab(true):
		return []
	var out := []
	for k in weapons:
		if k != p.borrowed:
			out.append(Rules.choice("host:" + k, "Weapon Copy: activate %s" % Cards.get_card(k).name, "Your damage becomes R25 P15 S10. %s" % Cards.get_card(k).text))
	if p.borrowed:
		out.append(Rules.choice("host:off", "Weapon Copy: turn off", "Back to R35 P20 S15"))
	return out


func host_choose(k: String) -> void:
	mm_toggled = true
	if p.borrowed:
		BorrowLayer.drop(p)
	if k == "off":
		p.base = {"R": 35, "P": 20, "S": 15}
		g.say("%s: Weapon Copy off" % p.label, "big")
		return
	p.base = {"R": 25, "P": 15, "S": 10}
	g.say("%s activates %s's ability" % [p.label, Cards.get_card(k).name], "big")
	BorrowLayer.borrow(p, k)
	mm_toggled = true


func host_info() -> Array:
	return ["Active: %s" % Cards.get_card(p.borrowed).name if p.borrowed else "No ability active"]


func host_panel() -> Variant:
	var items := []
	for k in weapons:
		items.append({"card_id": k, "label": Cards.get_card(k).name, "note": "active" if k == p.borrowed else ""})
	return {"title": "Weapon Copy System", "items": items}
