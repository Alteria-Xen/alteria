## The rules: turn order, clashes, damage, dodges, statuses and the AI.
## Each turn both players pick an action at the same time (R, P, S, B = block, or a special).
class_name Game
extends RefCounted

signal logged(text: String, kind: String)

var turn := 0
var flags := {}
var poison_lock := {}
var logs: Array = []
var a: Fighter
var b: Fighter
var mix := {}  # Fighter -> {move: probability}
var maxturns := 50
var over = null
var rng: Mulberry32

## Something that answers questions during a turn: ask(p, q) -> answer. It may use await.
## q.kind is "dodge", "negate", "freehit" or "choose". Without one, every answer is "no".
var asker: Object = null
## Something that shows the D20 dodge roll: on_roll(info). It may use await.
var roller: Object = null


func _init(id_a: String, id_b: String, auto_a: bool, auto_b: bool, skins := [0, 0], seed := 0) -> void:
	rng = Mulberry32.new(seed)
	a = Fighter.new(id_a, self, auto_a)
	b = Fighter.new(id_b, self, auto_b)
	a.skin = int(skins[0])
	b.skin = int(skins[1])
	a.pname = "P1"
	b.pname = "P2"
	a.opp = b
	b.opp = a
	a.setup()
	b.setup()
	a.match_start()
	b.match_start()


func chaos_active() -> bool:
	return a.card.get("chaos", false) or b.card.get("chaos", false)


func clear_chaos() -> void:
	if chaos_active():
		for p in [a, b]:
			p.holy = 0
			p.blacken = 0


func say(s: String, kind := "") -> void:
	logs.append({"s": s, "kind": kind, "turn": turn})
	logged.emit(s, kind)


func rand() -> float:
	return rng.randf()


func ask(p: Fighter, q: Dictionary):
	if asker == null:
		return false
	return await asker.ask(p, q)


# ---------------------------------------------------------------- outcome (no side effects)
func clash(A: Fighter, x: String, B: Fighter, y: String) -> Array:
	var ev := []
	var r = A.special_clash(x, B, y)
	if r != null:
		return r
	r = B.special_clash(y, A, x)
	if r != null:
		return r
	var xb := x == "B"
	var yb := y == "B"
	if xb and yb:
		return [["bothblock"]]
	if xb or yb:
		var blk: Fighter = A if xb else B
		var att: Fighter = B if xb else A
		var am: String = y if xb else x
		var sp := att.special(am)
		if att.unblockable(am) or (sp and not sp.blockable):
			ev.append(["hit", att, blk, am, att.atk(am), {"unblockable": true}])
			ev.append(["blockfail", blk])
			return ev
		var vb = att.vs_block(am)
		if vb != null:
			ev.append(["hit", att, blk, am, vb, {"vsblock": true}])
			ev.append(["blockfail", blk])
			return ev
		var amt := att.atk(am)
		ev.append(["blocked", blk, att, am, amt])
		ev.append_array(blk.block_events(am, amt))
		return ev
	var sx := A.special(x)
	var sy := B.special(y)
	if sx or sy:
		r = special_result(A, x, sx, B, y, sy)
	elif x == y:
		r = "tie"
	elif Rules.BEATS[x] == y:
		r = "A"
	else:
		r = "B"
	if r == "tie":
		if A.wins_ties() and not B.wins_ties():
			r = "A"
		elif B.wins_ties() and not A.wins_ties():
			r = "B"
	if r == "tie":
		ev.append(["tie", A, x, y])
		ev.append(["tie", B, y, x])
		ev.append_array(A.tie_events(x, y))
		ev.append_array(B.tie_events(y, x))
		return ev
	var W: Fighter = A if r == "A" else B
	var wm: String = x if r == "A" else y
	var L: Fighter = B if r == "A" else A
	var lm: String = y if r == "A" else x
	var dmg := W.atk(wm)
	dmg += L.extra_on_loss(lm, dmg)
	var spw := W.special(wm)
	var fl := {}
	if spw and spw.ignore_dodge:
		fl["ignore_dodge"] = true
	ev.append(["hit", W, L, wm, dmg, fl])
	ev.append(["lose", L, lm, wm])
	return ev


func special_result(_A: Fighter, x: String, sx: Special, _B: Fighter, y: String, sy: Special) -> String:
	if sx and sy:
		if sx.beats_all and not sy.beats_all:
			return "A"
		if sy.beats_all and not sx.beats_all:
			return "B"
		return "tie"
	if sx:
		if sx.beats_all or y in sx.beats:
			return "A"
		if y in sx.loses:
			return "B"
		return "tie"
	if sy.beats_all or x in sy.beats:
		return "B"
	if x in sy.loses:
		return "A"
	return "tie"


func outcome(A: Fighter, x: String, B: Fighter, y: String) -> Array:
	var xs := A.hands(x)
	var ys := B.hands(y)
	var ev := []
	if xs.size() > 1:
		for h in xs:
			ev.append_array(clash(A, h, B, ys[0]))
	elif ys.size() > 1:
		for h in ys:
			ev.append_array(clash(A, xs[0], B, h))
	else:
		ev = clash(A, xs[0], B, ys[0])
	ev.append_array(A.extra_events(x, y))
	ev.append_array(B.extra_events(y, x))
	return ev


# ---------------------------------------------------------------- AI evaluation
func exp_hit(att: Fighter, dfd: Fighter, dmg, fl: Dictionary, src := "atk") -> float:
	if dmg <= 0:
		return 0.0
	var e := float(dmg)
	if src == "atk" and att.para > 0:
		e *= 0.5
	if dfd.immune_damage:
		return 0.0
	if src == "atk":
		var summons = dfd.ability_field("summons")
		if summons is Array and not summons.is_empty():
			return 0.0
	if src == "atk" and not fl.get("ignore_dodge", false):
		var pr = dfd.would_dodge(dmg)
		if pr != null:
			e = (1 - pr) * (e + 10 * (dfd.fails + 1))
	return maxf(0.0, e - dfd.dmg_reduction + (dfd.extra_taken if src == "atk" else 0))


func value(A: Fighter, x: String, B: Fighter, y: String) -> float:
	var ev := outcome(A, x, B, y)
	var dA := 0.0
	var dB := 0.0
	var bonus := 0.0
	for e in ev:
		var t: String = e[0]
		if t == "hit":
			var d := exp_hit(e[1], e[2], e[4], e[5])
			if e[2] == B:
				dB += d
			else:
				dA += d
			bonus += e[1].bonus_value(e[3], null, "hit") * (1 if e[1] == A else -1)
		elif t == "abil":
			if e[2] == B:
				dB += e[3]
			else:
				dA += e[3]
		elif t == "heal":
			if e[1] == A:
				dA -= e[2] * 0.8
			else:
				dB -= e[2] * 0.8
		elif t == "bonus":
			bonus += e[2] if e[1] == A else -e[2]
		elif t == "blocked":
			bonus += e[1].bonus_value("B", e[3], "blocked") * (1 if e[1] == A else -1)
	var v := minf(dB, B.hp_eff() * 1.2) / B.hp_eff() - minf(dA, A.hp_eff() * 1.2) / A.hp_eff() + bonus
	if A.is_block(x):
		v -= Rules.BLOCK_COST * (A.blk_base + A.soak)
		if A.poison > 0:
			v += 30.0 / A.hp_eff()
	if B.is_block(y):
		v += Rules.BLOCK_COST * (B.blk_base + B.soak)
		if B.poison > 0:
			v -= 30.0 / B.hp_eff()
	if A.cursed != null and x == A.cursed:
		v -= 25.0 / A.hp_eff()
	if B.cursed != null and y == B.cursed:
		v += 25.0 / B.hp_eff()
	return v


## Works out both players' best mixes of moves for this turn.
func solve() -> Dictionary:
	var ma := a.moves()
	var mb := b.moves()
	var M := []
	for x in ma:
		var row := []
		for y in mb:
			row.append(value(a, x, b, y))
		M.append(row)
	var r := Solver.solve(M)
	var mixa := {}
	for i in ma.size():
		mixa[ma[i]] = r[0][i]
	var mixb := {}
	for j in mb.size():
		mixb[mb[j]] = r[1][j]
	mix = {a: mixa, b: mixb}
	return mix


func ai_pick(p: Fighter, level := "normal") -> String:
	var mx: Dictionary = mix[p]
	var ks := mx.keys()
	if level == "easy":
		return ks[int(floor(rand() * ks.size()))]
	var r := rand()
	var acc := 0.0
	for k in ks:
		acc += mx[k]
		if r <= acc:
			return k
	return ks[ks.size() - 1]


# ---------------------------------------------------------------- applying
func deliver(att: Fighter, dfd: Fighter, m: String, dmg: int, fl: Dictionary, src := "atk") -> int:
	if dmg <= 0 or dfd.dead:
		return 0
	if src == "atk" and att.para > 0:
		if rand() < 0.5:
			say("Paralysis coin flip: tails. %s's hit does no damage" % att.label, "miss")
			att.on_para_fail()
			return 0
		say("Paralysis coin flip: heads. %s's hit goes through" % att.label, "status")
	if src == "atk" and not fl.get("ignore_dodge", false) and not fl.get("free", false):
		var pr = null
		if dfd.forced_dodge(dmg):
			pr = 1.0
		elif dfd.auto:
			pr = dfd.would_dodge(dmg)
		elif dfd.can_dodge() and dmg > 0:
			var ch := dfd.dodge_chance()
			var yes = await ask(dfd, {"kind": "dodge", "dmg": dmg, "chance": ch, "att": att, "m": m, "fails": dfd.fails})
			pr = ch if yes else null
		if pr != null:
			var kind: String = dfd.speed[0] if dfd.speed != null else "forced"
			var ok: bool
			if kind == "forced":
				ok = true
			elif kind == "count":
				dfd.dodges_left -= 1
				ok = true
			elif kind == "cd":
				dfd.dodge_cd = dfd.speed[1] + 1
				ok = true
			else:
				var roll := 1 + int(floor(rand() * 20))
				var need := int(roundf(20 * (1 - pr))) + 1
				ok = roll >= need
				say("%s tries to dodge (%s%%): rolled %s" % [dfd.label, roundi(pr * 100), roll], "roll")
				if roller != null:
					await roller.on_roll({"who": dfd, "roll": roll, "need": need, "ok": ok, "chance": pr})
			if ok:
				say("%s dodges %s damage!" % [dfd.label, dmg], "dodge")
				dfd.on_dodge(att)
				return 0
			dfd.fails += 1
			dmg += 10 * dfd.fails
			say("%s fails the dodge: +%s damage" % [dfd.label, 10 * dfd.fails], "miss")
	var neg = dfd.negate_offer(dmg)
	if neg:
		var yes = dfd.auto_negate(dmg) if dfd.auto else await ask(dfd, {"kind": "negate", "dmg": dmg, "label": neg, "att": att, "m": m})
		if yes:
			dfd.do_negate()
	return damage(dfd, dmg, src, att)


func damage(dfd: Fighter, dmg: int, src: String, att: Fighter = null) -> int:
	if dfd.dead or dmg <= 0:
		return 0
	if dfd.immune_damage:
		say("%s takes no damage" % dfd.label, "miss")
		return 0
	if src == "atk":
		dmg += dfd.extra_taken
	dmg = maxi(0, dmg - dfd.dmg_reduction)
	dmg = dfd.absorb(dmg, src)
	if dmg <= 0:
		return 0
	if dfd.armor > 0 and src != "status":
		var ar := mini(dfd.armor, dmg)
		dfd.armor -= ar
		dmg -= ar
		say("%s's armor absorbs %s" % [dfd.label, ar], "armor")
		if src == "atk":
			dfd.on_armor_hit(ar)
	if dmg <= 0:
		return 0
	var dealt: int
	if dmg >= dfd.hp and dfd.lethal_save(dmg):
		dealt = maxi(0, dfd.hp - 5)
		dfd.hp = 5
		say("%s survives a fatal blow at 5 HP!" % dfd.label, "big")
	else:
		dealt = dmg
		dfd.hp -= dmg
	dfd.taken_log[turn] = dfd.taken_log.get(turn, 0) + dealt
	if att:
		att.dealt_log[turn] = att.dealt_log.get(turn, 0) + dealt
	var src_name := "" if src == "atk" else (" (status)" if src == "status" else " (ability)")
	say("%s takes %s%s → %s HP" % [dfd.label, dealt, src_name, maxi(0, dfd.hp)], "dmg" if src == "atk" else "dmg2")
	dfd.on_damaged(dealt, src)
	if att and src == "atk":
		att.on_dealt(dealt, src)
	check_death(dfd)
	return dealt


func check_death(p: Fighter) -> void:
	if p.hp <= 0 and not p.dead:
		p.dead = true
		if p.on_death():
			p.dead = false


func apply(A: Fighter, x: String, B: Fighter, y: String, predictions: Dictionary) -> void:
	for t in [[A, B, y], [B, A, x]]:
		var P: Fighter = t[0]
		var Q: Fighter = t[1]
		var qm: String = t[2]
		if P.compass_ready():
			var guess = null
			if predictions.has(P):
				guess = predictions[P]
			else:  # AI: guess from the opponent's equilibrium mix
				var mx: Dictionary = mix.get(Q, {})
				var ks := mx.keys()
				if not ks.is_empty():
					var r := rand()
					var acc := 0.0
					guess = ks[ks.size() - 1]
					for k in ks:
						acc += mx[k]
						if r <= acc:
							guess = k
							break
			if guess:
				P.beh.set_compass_cd(P.beh.compass_cd())
				P.force = guess == qm
				say("%s uses Compass Needle, predicting %s: %s" % [P.label, Rules.move_name(Q, guess), "correct!" if P.force else "wrong"], "big" if P.force else "")
	var ev := outcome(A, x, B, y)
	for t in [[A, x], [B, y]]:
		var P: Fighter = t[0]
		var m: String = t[1]
		var hs := P.hands(m)
		var blocks := false
		for h in hs:
			if P.is_block(h):
				blocks = true
		if blocks:
			P.use_block()
		for h in hs:
			if not P.is_block(h):
				P.on_attack_used(h)
		P.prev_move = P.last_move
		P.last_move = m
	A.force = false
	B.force = false
	for e in ev:
		var t: String = e[0]
		if t == "hit":
			var W: Fighter = e[1]
			var L: Fighter = e[2]
			var m: String = e[3]
			var fl: Dictionary = e[5]
			var s := "%s's %s hits for %s" % [W.label, Rules.move_name(W, m), e[4]]
			if fl.get("unblockable", false):
				s += " (unblockable)"
			if fl.get("vsblock", false):
				s += " (breaks the block)"
			say(s, "hit")
			var dealt: int = await deliver(W, L, m, e[4], fl)
			var lm = null
			for e2 in ev:
				if e2[0] == "lose" and e2[1] == L:
					lm = e2[2]
			W.on_win(m, dealt, lm)
			ice_hit(W, L, m, dealt)
			await W.after_win_ask()
		elif t == "lose":
			e[1].on_lose(e[2], e[3])
		elif t == "tie":
			if e[1] == A:
				say("Draw: %s vs %s" % [Rules.move_name(A, x), Rules.move_name(B, y)], "tie")
			e[1].on_tie(e[2], e[3])
		elif t == "blocked":
			var blk: Fighter = e[1]
			var att: Fighter = e[2]
			say("%s blocks %s's %s (%s)" % [blk.label, att.label, Rules.move_name(att, e[3]), e[4]], "block")
			blk.on_block_success(e[3], e[4])
			att.on_blocked(e[3])
		elif t == "bothblock":
			say("Both players block", "tie")
		elif t == "abil":
			if e[3] > 0:
				damage(e[2], e[3], "ability", e[1])
		elif t == "heal":
			e[1].heal(e[2])
		elif t == "call":
			e[1].call()
	for t in [[A, x], [B, y]]:
		var P: Fighter = t[0]
		var m: String = t[1]
		if P.cursed != null and m == P.cursed and not P.dead:
			say("%s used the cursed attack!" % P.label, "big")
			damage(P, 25, "ability", P.opp)


func free_hit(att: Fighter, dfd: Fighter) -> void:
	var m: String = Rules.argmax_by(Rules.BASIC, func(k): return att.atk(k))
	if not att.auto:
		var pick = await ask(att, {"kind": "freehit", "dfd": dfd})
		if pick:
			m = pick
	say("%s is defenceless: %s gets a free %s for %s" % [dfd.label, att.label, Rules.MOVE_NAMES[m], att.atk(m)], "hit")
	var d: int = await deliver(att, dfd, m, att.atk(m), {"free": true})
	att.on_win(m, d, null)
	ice_hit(att, dfd, m, d)


## Ice element: each listed attack that hits applies 1 Frost, once per game (max 3).
## Frost stays all game. 1: block CD +1. 2: 5 damage at turn start for 3 turns. 3: attacks -5, extra -5% dodge.
func ice_hit(W: Fighter, L: Fighter, m: String, dealt: int) -> void:
	var fm = W.card.get("frost")  # which attacks apply Frost, from the card (e.g. "RPS" or "R")
	if not fm or not m in fm or dealt <= 0 or L.dead or L.status_immune():
		return
	if W.ice_used == null:
		W.ice_used = {}
	if W.ice_used.has(m) or L.frost_stacks >= 3:
		return
	W.ice_used[m] = true
	L.frost_stacks += 1
	say("%s: Frost %s/3 (from %s)" % [L.label, L.frost_stacks, Rules.move_name(W, m)], "status")
	if L.frost_stacks == 2:
		L.frostbite = 3


## Frost from an ability (not the Ice element's once-per-attack Frost): add n stacks, never above cap (max 3).
func add_frost(L: Fighter, n: int, cap := 3, why := "") -> void:
	if L.dead or L.status_immune():
		return
	var cur := L.frost_stacks
	var nxt := maxi(cur, mini(mini(cap, 3), cur + n))
	if nxt == cur:
		return
	L.frost_stacks = nxt
	say("%s: Frost %s/3%s" % [L.label, nxt, (" (%s)" % why) if why else ""], "status")
	if cur < 2 and nxt >= 2:
		L.frostbite = 3


func end_of_turn() -> void:
	for p in [a, b]:
		if p.dead:
			continue
		if p.burn > 0:
			var d := damage(p, 10, "status")
			p.burn -= 1
			if d > 0:
				p.opp.on_opp_status_damage(d)
		if p.poison > 0 and not p.dead:
			var d := damage(p, 5 * p.poison, "status")
			if d > 0:
				p.opp.on_opp_status_damage(d)
	for p in [a, b]:
		if not p.dead:
			p.end_turn()
	for p in [a, b]:
		for st in ["para", "blacken", "holy", "negated"]:
			if p.fresh.has(st):
				continue
			if p.get(st) > 0:
				p.set(st, p.get(st) - 1)
		p.fresh = {}
		if p.blk_cd > 0:
			p.blk_cd -= 1
		if p.dodge_cd > 0:
			p.dodge_cd -= 1
		if p.no_dodge > 0:
			p.no_dodge -= 1
		for m in p.disabled.keys():
			p.disabled[m] -= 1
			if p.disabled[m] <= 0:
				p.disabled.erase(m)
		p.cursed = null


## 1.0 = player 1 wins, 0.0 = player 2 wins, 0.5 = draw, null = still going.
func result() -> Variant:
	if a.won_by_ability and not b.won_by_ability:
		return 1.0
	if b.won_by_ability and not a.won_by_ability:
		return 0.0
	if a.lost_by_ability and not b.lost_by_ability:
		return 0.0
	if b.lost_by_ability and not a.lost_by_ability:
		return 1.0
	if a.dead and b.dead:
		return 0.5
	if a.dead:
		return 0.0
	if b.dead:
		return 1.0
	return null


func timeout_result() -> float:
	var fa := float(a.hp) / a.maxhp
	var fb := float(b.hp) / b.maxhp
	if absf(fa - fb) < 0.05:
		return 0.5
	return 1.0 if fa > fb else 0.0


# ---------------------------------------------------------------- turn flow used by the screens
# 1) begin_turn() -> result or null.  2) offer choices.  3) if needs_free_hit(): resolve_free_hit(), else resolve(x, y)
func begin_turn() -> Variant:
	turn += 1
	say("— Turn %s —" % turn, "turn")
	for p in [a, b]:
		p.cur_turn = turn
		if not p.dead:
			p.start_turn()
	for p in [a, b]:
		if p.frostbite > 0 and not p.dead:
			p.frostbite -= 1
			say("Frost bites %s (%s turn(s) left)" % [p.label, p.frostbite], "status")
			var d := damage(p, 5, "status")
			if d > 0:
				p.opp.on_opp_status_damage(d)
	clear_chaos()
	return result()


## Re-sync state that depends on start-of-turn choices (e.g. block disabling).
func sync_all() -> void:
	for p in [a, b]:
		p.sync()


## Called when moves are revealed: unused pending choices lapse or are auto-filled.
func after_choices() -> void:
	for p in [a, b]:
		p.after_choices()
	sync_all()


func needs_free_hit() -> bool:
	return a.vulnerable or b.vulnerable


func resolve_free_hit() -> Variant:
	var va := a.vulnerable
	var vb := b.vulnerable
	a.vulnerable = false
	b.vulnerable = false
	if va and not vb:
		await free_hit(b, a)
	elif vb and not va:
		await free_hit(a, b)
	else:
		say("Both players are defenceless; nothing happens", "")
	return finish_turn()


func resolve(x: String, y: String, predictions := {}) -> Variant:
	say("%s: %s   vs   %s: %s" % [a.label, Rules.move_name(a, x), b.label, Rules.move_name(b, y)], "rev")
	await apply(a, x, b, y, predictions)
	return finish_turn()


func finish_turn() -> Variant:
	var r = result()
	if r != null:
		return r
	end_of_turn()
	r = result()
	if r != null:
		return r
	if turn >= maxturns:
		say("Turn limit reached: higher HP % wins", "big")
		return timeout_result()
	return null
