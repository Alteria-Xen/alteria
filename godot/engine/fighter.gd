## One player's character in a battle: HP, armor, statuses, attack values, cooldowns.
## What the card's abilities do lives in its Ability (`beh`); every hook goes through here.
class_name Fighter
extends RefCounted

var g  # Game
var auto: bool
var card_id: String
var beh: Ability
var opp: Fighter
var pname := ""
var skin := 0

var hp := 0
var maxhp := 0
var armor := 0
var base := {"R": 0, "P": 0, "S": 0}
var bonus := {"R": 0, "P": 0, "S": 0}
var blk_base := 0
var blk_cd := 0
var block_uses = null  # int or null (unlimited)
var noblock := false
var speed = null  # null, ["chance", 0.3], ["count", 3] or ["cd", 2]
var dodges_left := 0
var dodge_cd := 0
var fails := 0
var dodge_bonus := 0.0
var no_dodge := 0

# statuses
var burn := 0
var poison := 0
var para := 0
var holy := 0
var blacken := 0
var negated := 0
var soak := 0
var fresh := {}  # statuses inflicted this turn (they don't tick down tonight)

var disabled := {}  # move -> turns
var cursed = null
var block_disabled_by := {}  # reason -> true
var vulnerable := false
var dmg_reduction := 0
var extra_taken := 0
var immune_damage := false
var dealt_log := {}  # turn -> damage dealt
var taken_log := {}  # turn -> damage taken
var dead := false
var won_by_ability := false
var lost_by_ability := false
var last_move = null
var prev_move = null
var cur_turn := 0
var force := false  # Akaza: Compass Needle guessed right this turn

# Ice element
var frost_stacks := 0
var frostbite := 0
var ice_used = null  # move -> true, once each per game

# Kirby / Megaman borrowing
var host_id = null
var borrowed = null

# Effects other characters attach (Chronos, Hunter)
var chronos_hook := false
var para_fail_hooks: Array = []
var broken_extra := {}  # move -> extra damage taken when losing with it

## Ability fields kept across transformations (as the web version keeps them on the object).
var carry := {}


func _init(id: String, game, is_auto: bool) -> void:
	g = game
	auto = is_auto
	card_id = id
	var c := card
	hp = c.hp
	maxhp = c.hp
	armor = c.get("armor", 0)
	base = {"R": c.R, "P": c.P, "S": c.S}
	bonus = {"R": 0, "P": 0, "S": 0}
	blk_base = _block_of(c)
	block_uses = c.get("block_uses")
	noblock = c.get("block") == null
	_set_speed(c)
	beh = _make_ability(Cards.ability_script(id))


var card: Dictionary:
	get: return Cards.get_card(card_id)
var label: String:
	get: return "%s %s" % [pname, display_name()]


static func _block_of(c: Dictionary) -> int:
	return c.get("block") if c.get("block") != null else 0


func _set_speed(c: Dictionary) -> void:
	speed = null
	var d = c.get("dodge")
	if d is Dictionary:
		if d.has("chance"):
			speed = ["chance", d.chance]
		elif d.has("count"):
			speed = ["count", d.count]
		else:
			speed = ["cd", d.cd]
	dodges_left = speed[1] if speed != null and speed[0] == "count" else 0


func _make_ability(script: Script) -> Ability:
	var a: Ability = script.new()
	a.p = self
	_load_carry(a)
	return a


const _NOT_CARRIED := ["p", "g", "opp", "outer", "inner", "host", "RefCounted", "script", "Script Variables", "Built-in script"]


static func _vars_of(a: Object) -> Array:
	var out := []
	for prop in a.get_property_list():
		if prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not prop.name in _NOT_CARRIED:
			out.append(prop.name)
	return out


func _save_carry() -> void:
	for a in beh.layers():
		for k in _vars_of(a):
			carry[k] = a.get(k)


func _load_carry(a: Ability) -> void:
	for k in _vars_of(a):
		if carry.has(k):
			var cur = a.get(k)
			if cur == null or typeof(cur) == typeof(carry[k]):
				a.set(k, carry[k])


## A field of the current abilities (outermost first), or of an earlier form.
func ability_field(k: String, default = null):
	for a in beh.layers():
		if k in _vars_of(a):
			return a.get(k)
	return carry.get(k, default)


## Sets a field of the current abilities (outermost layer that has it), or remembers it for later forms.
func set_field(k: String, v) -> void:
	for a in beh.layers():
		if k in _vars_of(a):
			a.set(k, v)
			return
	carry[k] = v


func setup() -> void:
	beh.init()


# ---------------------------------------------------------------- hooks (go to the ability)
func unnegatable() -> bool: return beh.unnegatable()
func status_immune() -> bool: return beh.status_immune()
func special_names() -> Dictionary: return beh.special_names()
func match_start() -> void: beh.match_start()
func start_turn() -> void: beh.start_turn()
func end_turn() -> void: beh.end_turn()
func specials() -> Array: return beh.specials()
func temp_bonus(m: String) -> int: return beh.temp_bonus(m)
func extra_on_loss(m: String, dmg: int) -> int:
	return beh.extra_on_loss(m, dmg) + broken_extra.get(m, 0)
func on_win(m: String, dealt: int, om) -> void: beh.on_win(m, dealt, om)
func on_lose(m: String, om) -> void: beh.on_lose(m, om)
func on_tie(m: String, om) -> void: beh.on_tie(m, om)
func tie_events(m: String, om) -> Array: return beh.tie_events(m, om)
func on_block_success(om, amt: int) -> void: beh.on_block_success(om, amt)
func block_events(om, amt: int) -> Array: return beh.block_events(om, amt)
func on_blocked(m: String) -> void: beh.on_blocked(m)
func on_block_used() -> void: beh.on_block_used()
func on_damaged(amt: int, src: String) -> void: beh.on_damaged(amt, src)
func on_dealt(amt: int, src: String) -> void: beh.on_dealt(amt, src)
func on_dodge(attacker) -> void: beh.on_dodge(attacker)
func on_attack_used(m: String) -> void: beh.on_attack_used(m)
func on_para_fail() -> void:
	beh.on_para_fail()
	for f in para_fail_hooks:
		f.call()
func unblockable(m: String) -> bool: return beh.unblockable(m)
func vs_block(m: String) -> Variant: return beh.vs_block(m)
func lethal_save(dmg: int) -> bool: return beh.lethal_save(dmg)
func on_death() -> bool: return beh.on_death()
func bonus_value(x: String, ox, outcome: String) -> float: return beh.bonus_value(x, ox, outcome)
func is_block(m: String) -> bool: return beh.is_block(m)
func special_clash(x: String, b, y: String) -> Variant: return beh.special_clash(x, b, y)
func wins_ties() -> bool: return beh.wins_ties()
func hands(m: String) -> Array: return beh.hands(m)
func extra_events(x: String, y: String) -> Array: return beh.extra_events(x, y)
func absorb(dmg: int, src: String) -> int: return beh.absorb(dmg, src)
func on_armor_hit(a: int) -> void: beh.on_armor_hit(a)
func immune_status(st: String) -> bool: return beh.immune_status(st)
func sync() -> void: beh.sync()
func after_choices() -> void: beh.after_choices()
func after_win_ask() -> void: await beh.after_win_ask()
func on_opp_status_damage(amt: int) -> void: beh.on_opp_status_damage(amt)
func undo_effects_on_opp(since: int) -> void: beh.undo_effects_on_opp(since)
func compass_ready() -> bool: return beh.compass_ready()
func forced_dodge(dmg: int) -> bool: return beh.forced_dodge(dmg)
func negate_offer(dmg: int) -> Variant: return beh.negate_offer(dmg)
func auto_negate(dmg: int) -> bool: return beh.auto_negate(dmg)
func do_negate() -> void: beh.do_negate()
func choices() -> Array: return beh.choices()
func choose(id: String) -> void: beh.choose(id)
func info() -> Array: return beh.info()
func panel() -> Variant: return beh.panel()
func needs_prediction() -> bool: return beh.needs_prediction()
func move_label(m: String) -> Variant: return beh.move_label(m)
func move_icon(m: String) -> Variant: return beh.move_icon(m)
func free_hit_label(m: String) -> Variant: return beh.free_hit_label(m)
func atk(m: String) -> int: return beh.atk(m)
func can_block() -> bool: return beh.can_block()
func moves() -> Array: return beh.moves()
func hp_eff() -> int: return beh.hp_eff()
func would_dodge(dmg: int) -> Variant: return beh.would_dodge(dmg)
func display_name() -> String: return beh.display_name()
func elem() -> Variant: return beh.elem()
## Transform into another card (keeps HP if hp is null, keeps status effects).
func become(id: String, hp_ = null) -> void: beh.become(id, hp_)


# ---------------------------------------------------------------- basic rules
## Are this character's abilities working? (Blacken and Negated switch them off.)
func ab(unneg := false) -> bool:
	if unneg or unnegatable():
		return true
	return blacken == 0 and negated == 0


func base_atk(m: String) -> int:
	var frost := 5 if frost_stacks >= 3 else 0  # Ice element: Frost 3 stacks
	if m in Rules.BASIC:
		return maxi(0, base[m] + bonus[m] + temp_bonus(m) - frost)
	var sp = special(m)
	return maxi(0, sp.dmg - frost) if sp else 0


func best_atk() -> int:
	return maxi(atk("R"), maxi(atk("P"), atk("S")))


func special(key: String) -> Special:
	for s in specials():
		if s.key == key:
			return s
	return null


func base_can_block() -> bool:
	if noblock or blk_cd > 0 or not block_disabled_by.is_empty():
		return false
	if block_uses != null and block_uses <= 0:
		return false
	if speed != null:
		return false
	return true


func base_moves() -> Array:
	var ms := []
	for m in Rules.BASIC:
		if disabled.get(m, 0) <= 0:
			ms.append(m)
	if ms.is_empty():
		ms = ["R"]
	for s in specials():
		ms.append(s.key)
	if can_block():
		ms.append("B")
	return ms


func use_block() -> void:
	var cd := blk_base + soak + (1 if frost_stacks >= 1 else 0)  # Ice element: Frost 1+ stacks
	blk_cd = cd + 1
	if block_uses != null:
		block_uses -= 1
	if poison > 0 and not g.poison_lock.get(self, false):
		poison -= 1
	on_block_used()


func inflict(st: String, x: int) -> void:
	if status_immune() or x <= 0:
		return
	if immune_status(st):
		return
	# Chaos: while a card with the Chaos symbol is in play, nobody can get Holy or Blacken.
	if (st == "holy" or st == "blacken") and g.chaos_active():
		g.say("Chaos blocks %s on %s" % [Rules.STATUS_NAMES[st], label], "miss")
		return
	var before: int = get(st)
	if st == "poison" or st == "soak" or st == "burn":
		set(st, before + x)
	else:
		set(st, maxi(before, x))
		if st in ["para", "blacken", "holy", "negated"]:
			fresh[st] = true
	var now: int = get(st)
	if now != before:
		var what := ("+%s (now %s)" % [x, now]) if (st == "poison" or st == "soak") else ("%s turn(s)" % now)
		g.say("%s: %s %s" % [label, Rules.STATUS_NAMES[st], what], "status")


func heal(x: int) -> void:
	if x <= 0 or dead:
		return
	var old := hp
	hp = mini(maxhp, hp + x)
	if hp > old:
		g.say("%s heals %s → %s HP" % [label, hp - old, hp], "heal")


func base_hp_eff() -> int:
	return maxi(1, hp + armor)


func base_name() -> String:
	var alt := Cards.skin_art(card_id, skin) if skin else {}
	return alt.name if not alt.is_empty() else card.name


## The real transformation: new card, new ability, same statuses.
## `script` overrides the card's own ability; `wrap` puts a layer (Toga's disguise) around it.
func do_become(id: String, hp_ = null, script: Script = null, wrap: Callable = Callable()) -> void:
	_save_carry()
	card_id = id
	var a := _make_ability(script if script else Cards.ability_script(id))
	beh = wrap.call(a) if wrap.is_valid() else a
	var c := card
	base = {"R": c.R, "P": c.P, "S": c.S}
	bonus = {"R": 0, "P": 0, "S": 0}
	blk_base = _block_of(c)  # block cooldown carries over between forms
	noblock = c.get("block") == null
	_set_speed(c)
	dodge_cd = 0
	block_uses = c.get("block_uses")
	armor = c.get("armor", 0)
	if hp_ != null:
		hp = hp_
	maxhp = maxi(hp, c.hp if c.get("hp") else hp)
	if status_immune():
		burn = 0; poison = 0; para = 0; holy = 0; blacken = 0
	dead = false
	beh.init()
	g.say("%s becomes %s!" % [pname, display_name()], "big")


## Can this character try to dodge right now? (for human prompts)
func can_dodge() -> bool:
	if speed == null or no_dodge > 0:
		return false
	if speed[0] == "count":
		return dodges_left > 0
	if speed[0] == "cd":
		return dodge_cd == 0
	return true


## Ice element: -5% dodge per Frost stack, plus an extra 5% at 3 stacks.
func frost_pen() -> float:
	var n := frost_stacks
	return 0.05 * n + (0.05 if n >= 3 else 0.0)


func dodge_chance() -> float:
	if speed[0] == "chance":
		return maxf(0.0, minf(0.95, speed[1] + dodge_bonus - frost_pen()))
	return 1.0


func base_would_dodge(dmg: int) -> Variant:
	if speed == null or no_dodge > 0 or dmg <= 0:
		return null
	var kind: String = speed[0]
	if kind == "count":
		if dodges_left > 0 and (dmg >= 20 or dmg >= hp):
			return 1.0
		return null
	if kind == "cd":
		if dodge_cd == 0 and dmg >= 10:
			return 1.0
		return null
	var pr := maxf(0.0, minf(0.95, speed[1] + dodge_bonus - frost_pen()))
	var pen := 10 * (fails + 1)
	if dmg >= hp or pr * dmg >= (1 - pr) * pen * 1.2:
		return pr
	return null
