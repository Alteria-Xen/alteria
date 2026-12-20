## One peer-to-peer data connection, compatible with a PeerJS DataConnection.
## Made by PeerLink (see peer_link.gd), either for a connection another peer opened
## to us (we answer) or for one we open (we offer).
class_name PeerConn
extends RefCounted

signal opened
signal data(msg)
signal closed

var link  # PeerLink
var peer_id := ""
var connection_id := ""
var serialization := "binary"
var label := ""
var is_open := false
var meta := {}  # free for the user (e.g. a seat number)

var pc: WebRTCPeerConnection
var dc: WebRTCDataChannel
var _remote_set := false
var _pending_cands := []
var _chunks := {}  # id -> {data: [], count, total}
var _chunk_id := 1
var _dead := false
var _created_ms := 0


func _init(l, pid: String, cid: String) -> void:
	link = l
	peer_id = pid
	connection_id = cid
	_created_ms = Time.get_ticks_msec()
	pc = WebRTCPeerConnection.new()
	pc.initialize({"iceServers": link.ice_servers})
	pc.session_description_created.connect(_on_sdp)
	pc.ice_candidate_created.connect(_on_cand)
	pc.data_channel_received.connect(_on_channel)


## We are the offerer: create the channel and the offer.
func offer() -> void:
	label = connection_id
	var ch := pc.create_data_channel(label, {"ordered": true})
	_on_channel(ch)
	pc.create_offer()


## We are the answerer: the other peer sent an offer.
func answer(payload: Dictionary) -> void:
	serialization = str(payload.get("serialization", "binary"))
	label = str(payload.get("label", connection_id))
	var sdp: Dictionary = payload.get("sdp", {})
	pc.set_remote_description("offer", str(sdp.get("sdp", "")))
	_remote_set = true
	_flush_cands()


func on_answer(payload: Dictionary) -> void:
	var sdp: Dictionary = payload.get("sdp", {})
	pc.set_remote_description("answer", str(sdp.get("sdp", "")))
	_remote_set = true
	_flush_cands()


func on_candidate(payload: Dictionary) -> void:
	var c = payload.get("candidate")
	if not (c is Dictionary):
		return
	_pending_cands.append(c)
	if _remote_set:
		_flush_cands()


func _flush_cands() -> void:
	for c in _pending_cands:
		var cand := str(c.get("candidate", ""))
		if cand == "":
			continue
		var idx = c.get("sdpMLineIndex", 0)
		pc.add_ice_candidate(str(c.get("sdpMid", "0")), int(idx) if idx != null else 0, cand)
	_pending_cands.clear()


func _on_sdp(type: String, sdp: String) -> void:
	pc.set_local_description(type, sdp)
	var payload := {"sdp": {"type": type, "sdp": sdp}, "type": "data", "connectionId": connection_id, "browser": "godot"}
	if type == "offer":
		payload.merge({"label": label, "reliable": true, "serialization": serialization})
		link.signal_send("OFFER", peer_id, payload)
	else:
		link.signal_send("ANSWER", peer_id, payload)


func _on_cand(mid: String, index: int, cand: String) -> void:
	link.signal_send("CANDIDATE", peer_id, {"candidate": {"candidate": cand, "sdpMid": mid, "sdpMLineIndex": index}, "type": "data", "connectionId": connection_id})


func _on_channel(ch: WebRTCDataChannel) -> void:
	dc = ch
	dc.write_mode = WebRTCDataChannel.WRITE_MODE_BINARY


func poll() -> void:
	if _dead:
		return
	pc.poll()
	if dc == null:
		# never connected: give up after 20 s
		if Time.get_ticks_msec() - _created_ms > 20000:
			close()
		return
	dc.poll()
	var st := dc.get_ready_state()
	if st == WebRTCDataChannel.STATE_OPEN and not is_open:
		is_open = true
		opened.emit()
	while dc.get_available_packet_count() > 0:
		var pkt := dc.get_packet()
		_receive(pkt, dc.was_string_packet())
		if _dead:
			return
	if is_open and (st == WebRTCDataChannel.STATE_CLOSED or pc.get_connection_state() in [WebRTCPeerConnection.STATE_FAILED, WebRTCPeerConnection.STATE_CLOSED, WebRTCPeerConnection.STATE_DISCONNECTED]):
		close()
	elif not is_open and pc.get_connection_state() == WebRTCPeerConnection.STATE_FAILED:
		close()


func _receive(pkt: PackedByteArray, was_string: bool) -> void:
	var m
	if serialization == "binary" or serialization == "binary-utf8":
		m = BinaryPack.unpack(pkt)
		if m is Dictionary and m.has("__peerData"):
			var pd = m.__peerData
			if pd is Dictionary:
				if pd.get("type") == "close":
					close(false)
				return
			var c: Dictionary = _chunks.get(pd, {"data": [], "count": 0, "total": int(m.get("total", 1))})
			if c.data.is_empty():
				c.data.resize(c.total)
			var n := int(m.get("n", 0))
			if n >= 0 and n < c.total and c.data[n] == null:
				c.data[n] = m.get("data", PackedByteArray())
				c.count += 1
			_chunks[pd] = c
			if c.count == c.total:
				_chunks.erase(pd)
				var all := PackedByteArray()
				for part in c.data:
					all.append_array(part)
				m = BinaryPack.unpack(all)
			else:
				return
	elif serialization == "json":
		m = JSON.parse_string(pkt.get_string_from_utf8())
	else:
		m = pkt.get_string_from_utf8() if was_string else pkt
	data.emit(m)


func send(msg) -> void:
	if not is_open or dc == null or dc.get_ready_state() != WebRTCDataChannel.STATE_OPEN:
		return
	if serialization == "json":
		dc.put_packet(JSON.stringify(msg).to_utf8_buffer())
		return
	var packed := BinaryPack.pack(msg)
	for part in BinaryPack.chunks(packed, _chunk_id):
		dc.put_packet(part)
	if packed.size() > BinaryPack.CHUNK_MTU:
		_chunk_id += 1


func close(say_bye := true) -> void:
	if _dead:
		return
	if say_bye and is_open and dc and dc.get_ready_state() == WebRTCDataChannel.STATE_OPEN:
		send({"__peerData": {"type": "close"}})  # how PeerJS says goodbye
	_dead = true
	is_open = false
	if dc:
		dc.close()
	pc.close()
	if link:
		link.forget(self)
	closed.emit()
