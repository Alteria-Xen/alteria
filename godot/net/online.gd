## Online play with a friend, with a room code. One player creates a room and gets a short
## code; the other joins with it. The creator (host) is Player 1 and decides the order of
## actions; both games run the same actions in the same order with the same random seed, so
## they stay in step. Same rooms and messages as the web game (js/net.js): topics hello,
## welcome, req, act, sync and full over a PeerJS connection.
class_name Online
extends Node

signal status(text: String, bad: bool)
signal banner(text: String)
signal changed

const CODE_CHARS := "abcdefghjkmnpqrstuvwxyz23456789"

var main
var on := false
var code := ""
var role := ""  # "host" or "guest"
var me := 0
var seed := 0  # the current battle's shared seed
var game_no := 0
var post: Array = [null, null]  # after a match: each player's vote (rematch, repick, menu)
var banner_text := ""

var link: PeerLink
var conns: Array[PeerConn] = []
var other_peer := ""
var history: Array = []  # ordered actions; history[n] = {seq, rid, type, d}
var applied := 0
var inbox: Array = []  # host: requests waiting to be checked
var seen := {}  # host: request ids already handled
var pending := {}  # guest: my requests not yet confirmed
var welcomed := false
var leaving := false
var _pumping := false
var _kicked := false
var _nonce := ""
var _joining := false
var _tries := 0
var _t_hello := 0.0
var _t_sync := 0.0
var _t_wait := 0.0


func _init(m) -> void:
	main = m


static func new_code() -> String:
	var s := ""
	for i in 5:
		s += CODE_CHARS[randi() % CODE_CHARS.length()]
	return s


static func rid() -> String:
	return PeerLink._rand(8)


# ---------------------------------------------------------------- room
func create(tries := 0) -> void:
	_open(new_code(), true, tries)


func join(c: String) -> void:
	_open(c, false, 0)


func _open(c: String, as_host: bool, tries: int) -> void:
	leave()
	_tries = tries
	_joining = true
	code = c
	role = "host" if as_host else "guest"
	status.emit("Creating room…" if as_host else "Joining room %s…" % c.to_upper(), false)
	link = PeerLink.new()
	if PeerLink.server().param != "":
		link.ice_servers = []  # local test server: no internet
	add_child(link)
	link.failed.connect(_on_fail)
	link.peer_unavailable.connect(func(_p): _fail("no_host"))
	link.opened.connect(func(_id):
		if as_host:
			link.connection.connect(_attach)
			_joined()
		else:
			_attach(link.connect_to(PeerLink.PREFIX + "alteria-" + code)))
	link.start(PeerLink.PREFIX + ("alteria-" + code if as_host else "g-" + PeerLink._rand(12)))
	_t_wait = 15.0


func _on_fail(kind: String) -> void:
	if kind == "unavailable-id":
		_fail("taken")
	elif kind == "no-webrtc":
		_fail("no_p2p")
	else:
		_fail("network")


func _fail(kind: String) -> void:
	if not _joining:
		return
	var as_host := role == "host"
	_joining = false
	_close_link()
	role = ""
	if kind == "taken" and as_host and _tries < 3:
		return create(_tries + 1)
	match kind:
		"no_host":
			status.emit("No one is hosting room %s right now. Check the code, and that your friend still has the room open." % code.to_upper(), true)
		"no_p2p":
			status.emit("Online play needs the WebRTC add-on, which didn't load.", true)
		_:
			status.emit("Could not reach the online play server. Check your internet connection and try again.", true)


func _attach(c: PeerConn) -> void:
	c.opened.connect(func():
		conns.append(c)
		if c.peer_id == other_peer:
			_set_banner("")
		if role == "guest" and _joining:
			_joined())
	c.data.connect(func(m):
		if m is Dictionary and m.get("topic") is String:
			_on_msg(str(m.topic), m.get("data"), c.peer_id))
	c.closed.connect(func():
		conns.erase(c)
		if on and c.peer_id == other_peer:
			_set_banner("Your opponent disconnected. They can come back by joining code %s again." % code.to_upper() if role == "host" else "The host left the room. Ask them to create a new room."))


## Connected to the room: set up the shared action log.
func _joined() -> void:
	_joining = false
	on = true
	me = 0 if role == "host" else 1
	history = []
	applied = 0
	inbox = []
	seen = {}
	pending = {}
	welcomed = false
	other_peer = ""
	game_no = 0
	post = [null, null]
	main.mode = "online"
	main.picks = ["", ""]
	main.skins = [0, 0]
	if role == "host":
		status.emit("Room code: %s · waiting for your friend to join…" % code.to_upper(), false)
	else:
		_nonce = rid()
		_t_hello = 0
		_t_wait = 8.0
		status.emit("Joining room %s…" % code.to_upper(), false)
	changed.emit()


func _close_link() -> void:
	for c in conns.duplicate():
		c.close()
	conns.clear()
	if link:
		link.destroy()
		link.queue_free()
	link = null


func leave() -> void:
	leaving = false
	_joining = false
	_close_link()
	if on and main.mode == "online":
		main.mode = "pvp"
	on = false
	role = ""
	_set_banner("")
	changed.emit()


## Leave after a short delay, so the last action (e.g. "went to the main menu") reaches the other player.
func leave_soon() -> void:
	leaving = true
	pump()
	Fx.after(self, 1.5, func():
		if leaving:
			leave())


func notice(text: String) -> void:
	_set_banner(text)
	Fx.after(self, 6.0, func():
		if banner_text == text:
			_set_banner(""))


func _set_banner(t: String) -> void:
	banner_text = t
	banner.emit(t)


func send(topic: String, data) -> void:
	for c in conns:
		if c.is_open:
			c.send({"topic": topic, "data": data})


func _process(delta: float) -> void:
	if _joining:
		_t_wait -= delta
		if _t_wait <= 0:
			_fail("network" if role == "host" else "no_host")
		return
	if not on or role != "guest":
		return
	if not welcomed:
		_t_hello -= delta
		if _t_hello <= 0:
			_t_hello = 1.0
			send("hello", {"n": _nonce})
		_t_wait -= delta
		if _t_wait <= 0 and _t_wait > -delta * 1.5:
			status.emit("No one is hosting room %s right now. Check the code, and that your friend still has the room open." % code.to_upper(), true)
		return
	# keep in step: ask for anything missed, resend my unconfirmed actions
	_t_sync -= delta
	if _t_sync <= 0:
		_t_sync = 1.2
		send("sync", {"have": applied})
		pump()
		var ps := pending.values()
		for r in ps.slice(maxi(0, ps.size() - 3)):
			send("req", r)


func _on_msg(topic: String, d, peer: String) -> void:
	if not on:
		return
	if not (d is Dictionary):
		d = {}
	if role == "host":
		match topic:
			"hello":
				var present := other_peer == "" or conns.any(func(c): return c.peer_id == other_peer and c.is_open)
				if other_peer != "" and other_peer != peer and present:
					send("full", {"to": d.get("n")})
					return
				var first := other_peer == ""
				other_peer = peer
				send("welcome", {"to": d.get("n"), "code": code})
				_set_banner("")
				if first:
					status.emit("", false)
					main.start_select(0)
			"req":
				if peer == other_peer and d.get("type") is String:
					host_add(d, 1)
			"sync":
				if peer != other_peer:
					return
				var have := maxi(0, int(d.get("have", 0)))
				var acts := []
				var size := 0
				for k in range(have, history.size()):
					var s := JSON.stringify(history[k]).length()
					if size + s > 3000 and not acts.is_empty():
						break
					acts.append(history[k])
					size += s
				if not acts.is_empty():
					send("act", {"acts": acts})
	else:
		match topic:
			"welcome":
				if d.get("to") != _nonce:
					return
				if not welcomed:
					welcomed = true
					other_peer = peer
					_set_banner("")
					status.emit("", false)
					main.start_select(1)
					send("sync", {"have": applied})
			"full":
				if d.get("to") == _nonce and not welcomed:
					status.emit("That room already has two players.", true)
			"act":
				if other_peer != "" and peer != other_peer:
					return
				var acts = d.get("acts", [])
				if acts is Array:
					for a in acts:
						if a is Dictionary and (a.get("seq") is int or a.get("seq") is float):
							var sq := int(a.seq)
							if sq >= applied and (sq >= history.size() or history[sq] == null):
								if sq >= history.size():
									history.resize(sq + 1)
								a.seq = sq
								history[sq] = a
				if history.size() > applied and history[applied] == null:
					send("sync", {"have": applied})  # a gap: ask for it now
				kick()


# ---------------------------------------------------------------- the action history
func _battle() -> BattleScreen:
	return main.screen as BattleScreen


func screen_phase() -> String:
	var b := _battle()
	if b:
		return b.phase
	if main.screen is SelectScreen:
		return "select"
	return "wait"


func stamp() -> Dictionary:
	var b := _battle()
	return {"e": game_no, "t": b.g.turn if b and b.g else 0, "ph": screen_phase()}


func busy() -> bool:
	var b := _battle()
	return b != null and b.phase == "resolving"


static func _num_eq(a, b) -> bool:
	if (a is int or a is float) and (b is int or b is float):
		return int(a) == int(b)
	return a == b


## Is this request allowed right now? Run by the host against its own, up-to-date state.
func valid(r: Dictionary, from: int) -> bool:
	var st := stamp()
	var type := str(r.get("type", ""))
	if type == "start":
		return from == 0
	var d: Dictionary = r.d if r.get("d") is Dictionary else {}
	if type == "pick":
		return _num_eq(r.get("e"), st.e) and st.ph != "over" and _battle() == null and _num_eq(d.get("i"), from) \
			and str(d.get("id", "")) in SelectScreen.pickable() and main.picks[from] == ""
	if not _num_eq(r.get("e"), st.e) or r.get("ph") != st.ph:
		return false
	if st.ph != "select" and not _num_eq(r.get("t"), st.t):
		return false
	var b := _battle()
	if b == null or b.g == null:
		return false
	if d.has("i") and not _num_eq(d.i, from) and type in ["choice", "cont", "abil", "lock", "next", "post"]:
		return false
	match type:
		"choice":
			return b.phase == "choices" and b.required(from).any(func(c): return c.id == d.get("id"))
		"cont":
			return b.phase == "choices" and not b.cready[from]
		"abil":
			return b.phase == "input" and b.locked[from] == null and b.optional(from).any(func(c): return c.id == d.get("id"))
		"lock":
			if b.phase != "input" or b.locked[from] != null or not str(d.get("m")) in b.players()[from].moves():
				return false
			return d.get("pred") == null or d.get("pred") in ["R", "P", "S", "B"]
		"free":
			return b.phase == "freehit"
		"ans":
			return b.phase == "ask" and not b.asking.is_empty() and (0 if b.asking.p == b.g.a else 1) == from
		"next":
			return b.phase == "reveal" and not b.nready[from]
		"rematch", "repick":
			return b.phase == "over" and from == 0
		"post":
			return b.phase == "over" and d.get("v") in ["rematch", "repick", "menu"] and post[from] != d.get("v")
	return false


func _apply_one(a: Dictionary) -> void:
	if leaving:
		return
	var d: Dictionary = a.d if a.get("d") is Dictionary else {}
	match str(a.get("type", "")):
		"start":
			seed = int(d.get("seed", 0)) & 0xFFFFFFFF
			var pk: Array = d.get("picks", [null, null])
			var sk: Array = d.get("skins", [0, 0])
			main.picks = [str(pk[0]), str(pk[1])]
			main.skins = [_skin(pk[0], sk[0]), _skin(pk[1], sk[1])]
			post = [null, null]
			game_no += 1  # like the web game: every battle start counts
			main.start_battle()
		"pick":
			var i := int(d.get("i", 0))
			var id := str(d.get("id", ""))
			main.picks[i] = id
			main.skins[i] = _skin(id, d.get("skin", 0))
			if i == me:
				main.show_online(true)
				status.emit("Waiting for your opponent to pick…", false)
			if role == "host" and main.picks[0] != "" and main.picks[1] != "":
				_host_start()
		"rematch":
			if role == "host":
				_host_start()
		"repick":
			post = [null, null]
			game_no += 1
			main.picks = ["", ""]
			main.skins = [0, 0]
			main.start_select(me)
		"post":
			var i := int(d.get("i", 0))
			var v := str(d.get("v", ""))
			if v == "menu":
				if i != me:
					leave()
					main.show_menu()
					notice("Your opponent went back to the main menu.")
				return
			post[i] = v
			var b := _battle()
			if b:
				b.render()
			if post[0] != null and post[1] != null and role == "host":
				act("repick" if "repick" in post else "rematch", {})
		_:
			var b := _battle()
			if b:
				b.apply_net(str(a.type), d)


func _skin(id, s) -> int:
	var k := 0
	if s is bool:
		k = 1 if s else 0
	elif s is int or s is float:
		k = int(s)
	if id == null or not Cards.has(str(id)):
		return 0
	return clampi(k, 0, Cards.get_card(str(id)).get("skins", []).size())


func _host_start() -> void:
	var picks := [main.picks[0], main.picks[1]]
	host_add({"type": "start", "d": {"seed": randi() & 0xFFFFFFFF, "picks": picks, "skins": main.skins.duplicate()}}, 0)


## Applies everything that is ready, in order. Never runs while a turn is resolving.
func pump() -> void:
	_kicked = false
	if _pumping or not on:
		return
	_pumping = true
	while true:
		if busy():
			break
		if applied < history.size() and history[applied] != null:
			var a: Dictionary = history[applied]
			applied += 1
			pending.erase(a.get("rid"))
			_apply_one(a)
			if not on:
				break
			continue
		if role == "host" and applied == history.size() and not inbox.is_empty():
			var x: Dictionary = inbox.pop_front()
			if not valid(x.r, x.from):
				if OS.get_environment("ALTERIA_NET_DEBUG") != "":
					print("NET drop ", x.r, " from ", x.from, " stamp ", stamp())
				continue
			var a := {"seq": history.size(), "rid": x.r.rid, "type": x.r.type, "d": x.r.get("d", {})}
			history.append(a)
			send("act", {"acts": history.slice(maxi(0, history.size() - 3))})  # the last few again, in case one was lost
			continue
		break
	_pumping = false
	# guest: forget requests that no longer fit the game
	if role == "guest":
		var st := stamp()
		for k in pending.keys():
			var r: Dictionary = pending[k]
			if (r.type != "pick" and not _num_eq(r.e, st.e)) or r.ph != st.ph or (st.ph != "select" and not _num_eq(r.t, st.t)):
				pending.erase(k)


func kick() -> void:
	if not _kicked:
		_kicked = true
		pump.call_deferred()


func host_add(r: Dictionary, from: int) -> void:
	if r.get("rid") is String:
		if seen.has(r.rid):
			return
		seen[r.rid] = true
	else:
		r.rid = rid()
	inbox.append({"r": r, "from": from})
	kick()


## A player action: goes to the host, who puts it in order; both games then run it.
func act(type: String, d: Dictionary) -> void:
	var r := {"rid": rid(), "type": type, "d": d}
	r.merge(stamp())
	if role == "host":
		host_add(r, 0)
	else:
		pending[r.rid] = r
		send("req", r)


func pick_char(id: String, skin: int) -> void:
	act("pick", {"i": me, "id": id, "skin": skin})
