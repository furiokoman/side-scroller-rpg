extends Node
## Direct connections between the players of a versus room (child of Net).
##
## Over the relay a message goes to its server and back out again, far too slow
## for a duel. So every two devices also try to reach each other directly
## (WebRTC); the relay only introduces them ("rtc" messages). Where that does
## not work, everything between these two keeps going over the relay: nobody
## has to notice or choose anything.
##
## Only in the browser: the other builds of Godot have no WebRTC without an
## extension and stay on the relay. Net.send() asks this node for each message.

## Public servers that tell a device its own address. They see no game data.
const ICE := {"iceServers": [{"urls": ["stun:stun.l.google.com:19302", "stun:stun.cloudflare.com:3478"]}]}
## What may take the direct way: the messages of a running match. The room
## itself stays on the relay, so its messages keep their order.
const TYPES := ["vp", "vh", "ve", "vres", "vd", "vs", "fx", "obj", "pcx", "vping", "vpong"]
## Lost ones don't matter, the next one comes at once.
const FAST := ["vp", "vping", "vpong"]
const TRIES := 3
const PATIENCE := 12.0          # seconds for one try
const PING_EVERY := 2.0

## Player number -> {pc, sure, fast, t, tries, early}
var links := {}
## Player number -> round trip in ms.
var ping := {}

var _ping_t := 0.0
## Players this device can't even try to reach (the browser refuses).
var _refused := {}


static func possible() -> bool:
	return OS.has_feature("web")


## Is there an open connection to this player right now?
func ready_to(id: int) -> bool:
	var l: Dictionary = links.get(id, {})
	return not l.is_empty() and l.pc.get_connection_state() == WebRTCPeerConnection.STATE_CONNECTED \
		and l.sure.get_ready_state() == WebRTCDataChannel.STATE_OPEN and l.fast.get_ready_state() == WebRTCDataChannel.STATE_OPEN


## Sends to this player directly. false = it has to go over the relay.
func send_to(id: int, msg: Dictionary, packet: PackedByteArray) -> bool:
	if not ready_to(id):
		return false
	var ch: WebRTCDataChannel = links[id].fast if msg.t in FAST else links[id].sure
	return ch.put_packet(packet) == OK


func _process(delta: float) -> void:
	if not Net.in_room() or not Versus.open:
		if not links.is_empty() or not ping.is_empty() or not _refused.is_empty():
			close_all()
		return
	_ping_t -= delta
	if _ping_t <= 0.0:
		_ping_t = PING_EVERY
		for id: int in Net.peers:
			Net.send({"t": "vping", "an": id, "ts": Time.get_ticks_msec()})
	if not possible():
		return
	for id: int in links.keys():
		if not Net.peers.has(id):
			drop(id)
	for id: int in Net.peers:
		# The lower number calls, the other one waits for it.
		if not links.has(id) and Net.spieler < id and not _refused.has(id):
			_open(id, 1)
	for id: int in links.keys():
		_run_link(id, delta)


func _run_link(id: int, delta: float) -> void:
	var l: Dictionary = links[id]
	l.pc.poll()
	for ch: WebRTCDataChannel in [l.sure, l.fast]:
		ch.poll()
		while ch.get_ready_state() == WebRTCDataChannel.STATE_OPEN and ch.get_available_packet_count() > 0:
			var data: Variant = JSON.parse_string(ch.get_packet().get_string_from_utf8())
			if data is Dictionary and data.get("t") in TYPES:
				data["von"] = id   # who it really comes from
				Net.receive_direct(data)
	if ready_to(id):
		l.t = 0.0
		return
	l.t += delta
	if l.t > PATIENCE and l.tries < TRIES and Net.spieler < id:
		var tries: int = l.tries + 1
		drop(id)
		_open(id, tries)


func _open(id: int, tries: int) -> void:
	var pc := WebRTCPeerConnection.new()
	if pc.initialize(ICE) != OK:
		_refused[id] = true
		return
	# Both sides make the same two channels, so none has to be announced.
	var sure := pc.create_data_channel("sure", {"negotiated": true, "id": 1})
	var fast := pc.create_data_channel("fast", {"negotiated": true, "id": 2, "maxRetransmits": 0})
	if sure == null or fast == null:
		_refused[id] = true
		return
	links[id] = {"pc": pc, "sure": sure, "fast": fast, "t": 0.0, "tries": tries, "early": [], "remote": false}
	pc.session_description_created.connect(func(type: String, sdp: String) -> void:
		pc.set_local_description(type, sdp)
		Net.send({"t": "rtc", "an": id, "k": type, "sdp": sdp}))
	pc.ice_candidate_created.connect(func(media: String, index: int, candidate: String) -> void:
		Net.send({"t": "rtc", "an": id, "k": "ice", "m": media, "i": index, "c": candidate}))
	if Net.spieler < id:
		pc.create_offer()


## "rtc" from the relay: the other side introduces itself.
func on_message(m: Dictionary) -> void:
	var id := int(m.get("von", 0))
	if not possible() or not Versus.open or not Net.peers.has(id):
		return
	match String(m.get("k", "")):
		"offer":
			if Net.spieler < id:
				return
			drop(id)   # a new try
			_open(id, 1)
			_describe(id, "offer", String(m.get("sdp", "")))
		"answer":
			_describe(id, "answer", String(m.get("sdp", "")))
		"ice":
			if links.has(id):
				var c := [String(m.get("m", "")), int(m.get("i", 0)), String(m.get("c", ""))]
				if links[id].remote:
					links[id].pc.add_ice_candidate(c[0], c[1], c[2])
				else:
					links[id].early.append(c)


func _describe(id: int, type: String, sdp: String) -> void:
	if not links.has(id) or sdp == "" or links[id].remote:
		return
	var l: Dictionary = links[id]
	l.pc.set_remote_description(type, sdp)
	l.remote = true
	for c: Array in l.early:
		l.pc.add_ice_candidate(c[0], c[1], c[2])
	l.early.clear()


func on_ping(m: Dictionary) -> void:
	var id := int(m.get("von", 0))
	if m.t == "vping":
		Net.send({"t": "vpong", "an": id, "ts": m.get("ts", 0)})
	else:
		ping[id] = clampf(float(Time.get_ticks_msec() - int(m.get("ts", 0))), 0.0, 9999.0)


func drop(id: int) -> void:
	if links.has(id):
		links[id].pc.close()
		links.erase(id)
	ping.erase(id)


func close_all() -> void:
	for id: int in links.keys():
		drop(id)
	ping.clear()
	_refused.clear()
