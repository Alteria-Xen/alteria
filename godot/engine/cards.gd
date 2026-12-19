## Loads every character from res://characters/<id>/card.json.
## The order of the select screen is in res://characters/order.json.
class_name Cards

const DIR := "res://characters/"
const BASE_ABILITY := preload("res://engine/ability.gd")

static var _cards := {}
static var _order: Array = []
static var _scripts := {}


static func load_all() -> void:
	if not _order.is_empty():
		return
	_order = JSON.parse_string(FileAccess.get_file_as_string(DIR + "order.json"))
	for id in _order:
		var c = JSON.parse_string(FileAccess.get_file_as_string(DIR + id + "/card.json"))
		assert(c is Dictionary, "Bad card file for " + id)
		c["id"] = id
		# JSON numbers come back as floats; whole numbers become ints so logs print "15", not "15.0".
		_cards[id] = _ints(c)


static func _ints(v):
	if v is float and v == floorf(v) and absf(v) < 1e15:
		return int(v)
	if v is Dictionary:
		for k in v:
			v[k] = _ints(v[k])
	elif v is Array:
		for i in v.size():
			v[i] = _ints(v[i])
	return v


## The card's data: name, class, element, hp, block, R, P, S, text, art, skins...
static func get_card(id: String) -> Dictionary:
	load_all()
	return _cards[id]


static func has(id: String) -> bool:
	load_all()
	return _cards.has(id)


## Every card id, in select-screen order (forms and hidden cards included).
static func ids() -> Array:
	load_all()
	return _order


## The ability script of a card, or the plain base ability for cards with only stats.
static func ability_script(id: String) -> Script:
	if _scripts.has(id):
		return _scripts[id]
	var path := DIR + id + "/ability.gd"
	var s: Script = load(path) if ResourceLoader.exists(path) else BASE_ABILITY
	_scripts[id] = s
	return s


static func has_ability(id: String) -> bool:
	return ability_script(id) != BASE_ABILITY


## The alt art of a card: skin 0 = standard (returns {}), 1 = first alt, 2+ = extra alts.
static func skin_art(id: String, skin: int) -> Dictionary:
	if skin <= 0:
		return {}
	var skins: Array = get_card(id).get("skins", [])
	if skins.is_empty():
		return {}
	if skin - 1 < skins.size():
		return skins[skin - 1]
	return skins[0]
