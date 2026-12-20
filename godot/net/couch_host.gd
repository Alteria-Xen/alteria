## "Phones as controllers": this window runs the battle and each player's phone is a
## controller. Phones scan a QR code that opens pad.html on the public site, which connects
## peer-to-peer to this window. Phones only send choices; this window runs the game and
## sends each phone what its player needs to see. Same messages as the web game (js/couch.js),
## so the existing phone page works unchanged.
class_name CouchHost
extends Node

signal changed  # seats, picks or connection status changed
signal status(text: String, bad: bool)

const PUBLIC_URL := "https://alteria-xen.github.io/alteria/"
const CODE_CHARS := "abcdefghjkmnpqrstuvwxyz23456789"

var main
var code := ""
var active := false
var online := false  # registered on the server: the QR code can be shown
var scr := "lobby"  # "lobby" or "battle"
var conns: Array = [null, null]
var tokens: Array = [null, null]
var last_seen := [0, 0]
var link: PeerLink
var _tries := 0
var _push_due := -1.0
var _tick := 0.0
var _fresh := 0.0


func _init(m) -> void:
	main = m


static func new_code() -> String:
	var s := ""
	for i in 5:
		s += CODE_CHARS[randi() % CODE_CHARS.length()]
	return s


func pad_url() -> String:
	var url := PUBLIC_URL + "pad.html?r=" + code
	var srv := PeerLink.server()
	if srv.param != "":
		url += "&peer=" + srv.param.uri_encode()
	return url


func start(tries := 0) -> void:
	stop()
	active = true
	online = false
	scr = "lobby"
	_tries = tries
	main.picks = ["", ""]
	main.skins = [0, 0]
	tokens = [null, null]
	code = new_code()
	link = PeerLink.new()
	if PeerLink.server().param != "":
		link.ice_servers = []  # local test server: no internet
	add_child(link)
	link.opened.connect(func(_id):
		online = true
		status.emit("", false)
		changed.emit())
	link.failed.connect(_on_failed)
	link.connection.connect(_attach)
	link.start(PeerLink.PREFIX + "tv-" + code)
	status.emit("Connecting…", false)
	changed.emit()


func _on_failed(kind: String) -> void:
	if kind == "unavailable-id" and _tries < 3:
		start(_tries + 1)
		return
	if kind == "no-webrtc":
		status.emit("Phone controllers need the WebRTC add-on, which didn't load.", true)
	elif not online:
		status.emit("Couldn't reach the phone connection server. Check your internet connection.", true)


func stop() -> void:
	active = false
	online = false
	for i in 2:
		if conns[i]:
			conns[i].close()
		conns[i] = null
	if link:
		link.destroy()
		link.queue_free()
	link = null
	if main.mode == "couch":
		main.mode = "pvp"


func is_open(i: int) -> bool:
	return conns[i] != null and conns[i].is_open


func alive(i: int) -> bool:
	return is_open(i) and Time.get_ticks_msec() - last_seen[i] < 7000


func free_seat(i: int) -> void:
	var c = conns[i]
	conns[i] = null
	tokens[i] = null
	main.picks[i] = ""
	if c:
		c.send({"t": "kicked"})
		Fx.after(self, 0.3, c.close)
	changed.emit()


func _attach(c: PeerConn) -> void:
	c.data.connect(func(m): _handle(c, m))
	c.closed.connect(func():
		for i in 2:
			if conns[i] == c:
				conns[i] = null
		changed.emit())


func _process(delta: float) -> void:
	if not active:
		return
	_tick += delta
	if _tick > 1.0:
		_tick = 0
		# drop phones that went silent (screen locked, left the page, lost network)
		for i in 2:
			if conns[i] and not alive(i):
				var c = conns[i]
				conns[i] = null
				c.close()
				changed.emit()
	# keep phones fresh (HP animations, statuses that change outside render())
	_fresh += delta
	if _fresh > 2.0:
		_fresh = 0
		if scr == "battle":
			push()
	if _push_due >= 0:
		_push_due -= delta
		if _push_due < 0:
			_send_all()


func _handle(c: PeerConn, m) -> void:
	if not (m is Dictionary) or not active:
		return
	if m.get("t") == "join":
		var tok := str(m.get("token", "")).left(40) if m.get("token") is String else ""
		var s := -1
		for i in 2:
			if s < 0 and tok != "" and tokens[i] == tok:
				s = i
		for i in 2:
			if s < 0 and tokens[i] == null:
				s = i
		for i in 2:
			if s < 0 and not alive(i):
				s = i  # take over a lost or silent phone's seat
		if s < 0:
			c.send({"t": "full"})
			Fx.after(self, 0.5, c.close)
			return
		if conns[s] and conns[s] != c:
			conns[s].close()
		conns[s] = c
		tokens[s] = tok if tok != "" else "t" + PeerLink._rand(10)
		c.meta.slot = s
		last_seen[s] = Time.get_ticks_msec()
		c.send({"t": "hello", "slot": s, "token": tokens[s], "code": code})
		changed.emit()
		push(true)
		return
	var slot: int = c.meta.get("slot", -1)
	if slot < 0 or conns[slot] != c:
		return
	last_seen[slot] = Time.get_ticks_msec()
	if m.get("t") == "cmd":
		_command(slot, m)


func _battle() -> BattleScreen:
	return main.screen as BattleScreen if scr == "battle" else null


func _command(i: int, c: Dictionary) -> void:
	var b := _battle()
	var in_battle := b != null and b.g != null
	match str(c.get("c", "")):
		"pick":
			var id := str(c.get("id", ""))
			if scr != "lobby" or not id in SelectScreen.pickable():
				return
			main.picks[i] = id
			var sk := int(c.get("skin", 0)) if (c.get("skin") is int or c.get("skin") is float) else (1 if c.get("skin") == true else 0)
			main.skins[i] = clampi(sk, 0, Cards.get_card(id).get("skins", []).size())
			changed.emit()
			if main.picks[0] != "" and main.picks[1] != "":
				scr = "battle"
				main.mode = "couch"
				main.start_battle()
		"unpick":
			if scr == "lobby":
				main.picks[i] = ""
				changed.emit()
		"lock":
			if in_battle and b.phase == "input" and b.locked[i] == null and not b.pred_step[i] and str(c.get("m")) in b.players()[i].moves():
				b.lock_move(i, str(c.m))
		"pred":
			var gs = c.get("g")
			if in_battle and b.phase == "input" and b.pred_step[i] and (gs == null or gs in ["R", "P", "S", "B"]):
				b.lock_prediction(i, gs)
		"abil":
			if in_battle and b.phase == "input" and b.locked[i] == null and b.optional(i).any(func(x): return x.id == c.get("id")):
				b.use_ability(i, str(c.id))
		"choice":
			if in_battle and b.phase == "choices" and b.required(i).any(func(x): return x.id == c.get("id")):
				b.pick_choice(i, str(c.id))
		"cont":
			if in_battle and b.phase == "choices" and not b.cready[i]:
				b.cont(i, false)
		"ans":
			if in_battle and b.phase == "ask" and not b.asking.is_empty():
				var A := ask_info(b)
				if A.i != i:
					return
				var v = c.get("v")
				var ok: bool = (v is bool) if A.kind == "yesno" else A.options.any(func(o): return o.v == v)
				if ok:
					b.answer(v)
		"free":
			if in_battle and b.phase == "freehit":
				b.do_free_hit()
		"next":
			if in_battle and b.phase == "reveal" and not b.nready[i]:
				b.next(i, false)
		"rematch":
			if in_battle and b.phase == "over":
				b.rematch()
		"repick":
			if in_battle and b.phase == "over":
				lobby()
	push()


## Back to the phone lobby to pick new characters (the room and phones stay).
func lobby() -> void:
	if not active:
		start()
	scr = "lobby"
	main.picks = ["", ""]
	main.skins = [0, 0]
	main.show_couch()
	changed.emit()
	push(true)


# ---------------------------------------------------------------- state sent to each phone
static func ask_info(b: BattleScreen) -> Dictionary:
	var p: Fighter = b.asking.p
	var q: Dictionary = b.asking.q
	var i := 0 if p == b.g.a else 1
	var att := "%s's %s" % [q.att.display_name(), Rules.move_name(q.att, q.m)] if q.get("att") else "An attack"
	if q.kind == "choose":
		return {"i": i, "kind": "choose", "msg": q.text, "options": q.options.map(func(o): return {"v": o.id, "label": o.label})}
	if q.kind == "freehit":
		var opts := []
		for m in Rules.BASIC:
			var lbl = p.free_hit_label(m)
			opts.append({"v": m, "label": lbl if lbl else "%s: %s damage" % [Rules.MOVE_NAMES[m], p.atk(m)]})
		return {"i": i, "kind": "freehit", "msg": "%s is defenceless. Pick your free attack:" % q.dfd.display_name(), "options": opts}
	var msg: String
	var yes: String
	var no := "Take %s damage" % q.dmg
	if q.kind == "dodge":
		if q.chance >= 1:
			var left := (" (%s left)" % p.dodges_left) if p.speed[0] == "count" else (" (then on cooldown for %s turns)" % p.speed[1])
			msg = "%s is about to hit you for %s. Spend a guaranteed dodge%s?" % [att, q.dmg, left]
			yes = "Dodge"
		else:
			var need := 20 - roundi(20 * (1 - q.chance))
			msg = "%s is about to hit you for %s. Try to dodge? %s%% (D20 roll of %s or more). If it fails you take %s." % [att, q.dmg, roundi(q.chance * 100), 21 - need, q.dmg + 10 * (q.fails + 1)]
			yes = "Roll to dodge"
	else:
		msg = "%s is about to hit you for %s. Use %s?" % [att, q.dmg, q.label]
		yes = "Use it"
	return {"i": i, "kind": "yesno", "msg": msg, "yes": yes, "no": no}


static func _esc(s: String) -> String:
	return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace("\"", "&quot;")


func _side(b: BattleScreen, p: Fighter) -> Dictionary:
	var chips := []
	for c in b.side_chips(p):
		chips.append({"cls": c[2] if c.size() > 2 else "", "html": _esc(c[0])})
	var t := b._temp_hp(p)
	if t > 0:
		chips.append({"cls": "good", "html": "Temp HP %s" % t})
	return {"name": p.display_name(), "cardId": p.card_id, "skin": 0 if p.borrowed else p.skin, "hp": maxi(0, p.hp), "maxhp": p.maxhp, "armor": p.armor, "chips": chips, "info": p.info()}


func _moves(p: Fighter) -> Array:
	var avail := p.moves()
	var out := []
	for m in BattleScreen.shown_moves(p):
		var dmg := ""
		if not (m == "B" or (m.length() == 2 and m[0] == "B") or m == "C"):
			dmg = " + ".join(PackedStringArray(p.hands(m).map(func(h): return str(p.atk(h)))))
		out.append({"m": m, "on": m in avail, "icon": Rules.move_icon(p, m), "name": Rules.move_name(p, m), "dmg": dmg})
	return out


func _chs(list: Array) -> Array:
	return list.map(func(c): return {"id": c.id, "label": c.label, "desc": c.get("desc", "")})


func state_for(i: int) -> Dictionary:
	var picks: Array = main.picks.map(func(x): return x if x != "" else null)
	var d := {"t": "state", "slot": i, "code": code, "scr": scr, "picks": picks, "skins": main.skins.duplicate()}
	var b := _battle()
	if b == null or b.g == null:
		return d
	var P := b.players()
	var me: Fighter = P[i]
	var op: Fighter = P[1 - i]
	d.merge({"phase": b.phase, "turn": b.g.turn, "me": _side(b, me), "opp": _side(b, op), "oppSlot": 1 - i})
	if b.phase == "input" or b.phase == "choices":
		d.moves = _moves(me)
		d.locked = b.locked[i] != null and not b.pred_step[i]
		d.lockedMove = [Rules.move_icon(me, b.locked[i]), Rules.move_name(me, b.locked[i])] if b.locked[i] != null and b.locked[i] != "AI" else null
		d.oppLocked = b.locked[1 - i] != null and not b.pred_step[1 - i]
		d.predStep = b.pred_step[i]
		d.abil = _chs(b.optional(i))
		d.canAbil = b.phase == "input" and b.locked[i] == null and not b.pred_step[i]
	if b.phase == "choices":
		d.required = _chs(b.required(i))
		d.cready = b.cready[i]
		d.oppChoosing = not b.required(1 - i).is_empty()
	if b.phase == "ask" and not b.asking.is_empty():
		var A := ask_info(b)
		if A.i == i:
			d.ask = A
		else:
			d.askOther = true
	if b.phase == "freehit":
		d.vuln = 0 if b.g.a.vulnerable else 1
	if b.phase in ["reveal", "over", "resolving"]:
		if b.reveal_moves:
			d.reveal = [b.reveal_moves[i], b.reveal_moves[1 - i]]
		var lines := b.g.logs.slice(b.turn_log_start).filter(func(l): return not l.kind in ["turn", "rev", "roll"])
		d.lines = lines.slice(0, 14).map(func(l): return l.s)
		d.nready = b.nready[i]
	if b.phase == "over":
		d.result = "draw" if b.result == 0.5 else ("win" if (b.result == 1.0) == (i == 0) else "lose")
	return d


func _send_all() -> void:
	_push_due = -1
	for i in 2:
		if is_open(i):
			conns[i].send(state_for(i))


## Sends every phone its state: now, or batched within 40 ms.
func push(now := false) -> void:
	if not active:
		return
	if now:
		_send_all()
	elif _push_due < 0:
		_push_due = 0.04
