## A PeerJS-compatible peer: registers an id on a PeerJS signalling server (the free public
## one at 0.peerjs.com, like the web game) and makes WebRTC data connections with other
## peers, web pages included. Needs the webrtc_native extension (addons/webrtc_native).
## Same settings as js/p2pcfg.js.
class_name PeerLink
extends Node

signal opened(id: String)
signal failed(kind: String)  # "unavailable-id", "network", "peer-unavailable", "no-webrtc"
signal connection(conn: PeerConn)
signal peer_unavailable(peer_id: String)

## The Steam edition has other cards, so it gets its own rooms.
const PREFIX := "alteria-steam-" if Edition.STEAM else "alteria-game-"
const KEY := "peerjs"
const VERSION := "1.5.5"

var ice_servers := [
	{"urls": ["stun:stun.l.google.com:19302", "stun:stun1.l.google.com:19302", "stun:stun2.l.google.com:19302"]},
	{"urls": ["stun:stun.cloudflare.com:3478"]},
	{"urls": ["turn:eu-0.turn.peerjs.com:3478", "turn:us-0.turn.peerjs.com:3478"], "username": "peerjs", "credential": "peerjsp"},
]

var id := ""
var is_open := false
var conns := {}  # connection_id -> PeerConn
var _ws: WebSocketPeer
var _token := ""
var _beat := 0.0
var _was_open := false
var _retry := 0.0
var _destroyed := false


## The signalling server: the public one, or a self-hosted one given on the command line
## as --peer=host:port (used for testing, the same as ?peer= on the web pages).
static func server() -> Dictionary:
	for a in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if a.begins_with("--peer="):
			var hp := a.substr(7).split(":")
			return {"host": hp[0], "port": int(hp[1]) if hp.size() > 1 else 443, "secure": false, "param": a.substr(7)}
	return {"host": "0.peerjs.com", "port": 443, "secure": true, "param": ""}


static func available() -> bool:
	return ClassDB.can_instantiate("WebRTCPeerConnection") and WebRTCPeerConnection.new().initialize({}) == OK


func start(peer_id: String) -> void:
	id = peer_id
	_token = _rand(16)
	if not available():
		failed.emit.call_deferred("no-webrtc")
		return
	_connect_ws()


func _connect_ws() -> void:
	var s := server()
	var url := "%s://%s:%s/peerjs?key=%s&id=%s&token=%s&version=%s" % ["wss" if s.secure else "ws", s.host, s.port, KEY, id.uri_encode(), _token, VERSION]
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 1 << 20
	if _ws.connect_to_url(url) != OK:
		_ws = null
		failed.emit.call_deferred("network")


func destroy() -> void:
	_destroyed = true
	for c in conns.values():
		c.close()
	conns.clear()
	if _ws:
		_ws.close()
	_ws = null
	is_open = false


func _exit_tree() -> void:
	destroy()


## Opens a connection to another peer (we make the offer).
func connect_to(peer_id: String, serialization := "binary") -> PeerConn:
	var c := PeerConn.new(self, peer_id, "dc_" + _rand(10))
	c.serialization = serialization
	conns[c.connection_id] = c
	c.offer()
	return c


func forget(c: PeerConn) -> void:
	conns.erase(c.connection_id)


func signal_send(type: String, dst: String, payload: Dictionary) -> void:
	if _ws and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify({"type": type, "payload": payload, "dst": dst}))


func _process(delta: float) -> void:
	if _destroyed:
		return
	for c in conns.values():
		c.poll()
	if _ws == null:
		if _was_open:
			_retry -= delta
			if _retry <= 0:
				_retry = 3.0
				_connect_ws()  # lost the signalling server: reconnect, connections stay up
		return
	_ws.poll()
	match _ws.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			_beat += delta
			if _beat > 5.0:
				_beat = 0
				_ws.send_text('{"type":"HEARTBEAT"}')
			while _ws.get_available_packet_count() > 0:
				var m = JSON.parse_string(_ws.get_packet().get_string_from_utf8())
				if m is Dictionary:
					_on_server(m)
		WebSocketPeer.STATE_CLOSED:
			_ws = null
			is_open = false
			if not _was_open:
				failed.emit("network")
			else:
				_retry = 2.0


func _on_server(m: Dictionary) -> void:
	var p = m.get("payload", {})
	if not (p is Dictionary):
		p = {}
	var src := str(m.get("src", ""))
	match str(m.get("type", "")):
		"OPEN":
			is_open = true
			_was_open = true
			opened.emit(id)
		"ID-TAKEN":
			_ws.close()
			_ws = null
			_was_open = false
			failed.emit("unavailable-id")
		"INVALID-KEY", "ERROR":
			failed.emit("network")
		"OFFER":
			var cid := str(p.get("connectionId", ""))
			if p.get("type") != "data" or cid == "" or conns.has(cid):
				return
			var c := PeerConn.new(self, src, cid)
			conns[cid] = c
			connection.emit(c)
			c.answer(p)
		"ANSWER":
			var c = conns.get(str(p.get("connectionId", "")))
			if c:
				c.on_answer(p)
		"CANDIDATE":
			var c = conns.get(str(p.get("connectionId", "")))
			if c:
				c.on_candidate(p)
		"EXPIRE":
			peer_unavailable.emit(src)
			for c in conns.values():
				if c.peer_id == src and not c.is_open:
					c.close()
		"LEAVE":
			for c in conns.values():
				if c.peer_id == src:
					c.close()


static func _rand(n: int) -> String:
	const C := "abcdefghijklmnopqrstuvwxyz0123456789"
	var s := ""
	for i in n:
		s += C[randi() % C.length()]
	return s
