extends Node
## Autoload "Net": online play through the room relay: co-op for up
## to eight, versus for up to twelve players.
##
## The relay (wss://…/ws?v=2, protocol 2) keeps up to 12 clients in a room
## and forwards every JSON message to everyone else in it, with "von" (the
## sender's number) set by the server; "an": n sends to one player only.
## Server messages:
##   {t:"raum", v:2, code, spieler, max, mitspieler:[n...], host}   on connect
##   {t:"partner", spieler, da: bool, host}                        join / leave
##   {t:"pong", ts}                                                our ping
##   {t:"fehler", grund: "raum_unbekannt"|"raum_voll"|"neu_laden"}
## The HOST (the server's "host": whoever is in the room longest) runs the
## enemies, waves and bosses; the GUESTS mirror them. If the host leaves,
## the server names a new one and everyone restarts the stage under it.
## Each player simulates their own character and keeps their own progress.
##
##   Net.host()            create a room (title: friends, "Koop" or "Versus")
##   Net.join("ABCDE")     join a room ("Join", automatic from ?raum= in the URL)
##   Net.send({...})       to everyone else (dropped when alone)
##   Net.message(dict)     everything the others send

signal status_changed
signal message(msg: Dictionary)
signal partner_changed(present: bool)   # first other player came / last one left
signal peer_joined(id: int)
signal peer_left(id: int)
signal host_changed(id: int)

## The relay lets twelve in (versus mode). The co-op is made for eight: its
## host turns everyone after that away.
const MAX_PLAYERS := 12
const COOP_PLAYERS := 8

const RELAY_URL := "wss://spiel.tail2d6d06.ts.net/ws"
const GAME_URL := "https://furiokoman.github.io/side-scroller-rpg/"
## The relay only accepts this origin (browsers send it; native test
## builds have to set it themselves).
const ORIGIN := "https://furiokoman.github.io"

enum State { OFF, CONNECTING, ROOM, ERROR }

var state := State.OFF
var code := ""
var spieler := 0              # our player number (1..12)
var host_id := 0              # player number of the host
var partner := false          # anyone else in the room
var others := 0               # other players in the room (server count)
var peers := {}               # player numbers of the others -> true
var error_text := ""
var joining := false          # the last connection went to someone else's room
var rtt_ms := 0.0
## Room code from the page URL (?raum=CODE), read once at startup.
var url_room := ""
## The link leads to a versus room (&vs=1).
var url_versus := false

## The stage's co-op sync node (scripts/net/coop.gd), set while a stage runs.
var coop: Node

## Short cuts between two players of a versus room (scripts/net/direct.gd).
var direct: Node

var _ws: WebSocketPeer
var _ping_t := 0.0
var _next_id := 1
var _url := RELAY_URL


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var env := OS.get_environment("SPIRIT_RELAY")   # tests: local relay
	if env != "":
		_url = env
	direct = preload("res://scripts/net/direct.gd").new()
	add_child(direct)
	url_room = _read_url_room()
	url_versus = _read_url("vs", "SPIRIT_VS") == "1"


func _read_url_room() -> String:
	return _read_url("raum", "SPIRIT_RAUM").strip_edges().to_upper().left(8)


## A value from the page URL (test builds: from the environment).
func _read_url(key: String, env: String) -> String:
	if not OS.has_feature("web"):
		return OS.get_environment(env)
	var v = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('%s') || ''" % key, true)
	return String(v) if v != null else ""


## Sends a skill visual to the partner (no-op when alone).
func fx(d: Dictionary) -> void:
	if is_coop() and is_instance_valid(coop):
		coop.send_fx(d)


func is_coop() -> bool:
	return state == State.ROOM and partner


func is_host() -> bool:
	return is_coop() and spieler == host_id


func is_guest() -> bool:
	return is_coop() and spieler != host_id


func player_count() -> int:
	return 1 + maxi(others, peers.size())


func in_room() -> bool:
	return state == State.ROOM


func new_id() -> int:
	_next_id += 1
	return _next_id


## Room code from an invite link ("...?raum=ABCDE") or a bare code;
## "" when the text holds neither.
func room_from_text(text: String) -> String:
	var re := RegEx.new()
	re.compile("(?i)[?&]raum=([a-z0-9]{3,8})")
	var m := re.search(text)
	if m:
		return m.get_string(1).to_upper()
	var t := text.strip_edges()
	re.compile("^(?i)[a-z0-9]{3,8}$")
	return t.to_upper() if re.search(t) else ""


## Link a friend opens to join this room.
func invite_link() -> String:
	var base := GAME_URL
	if OS.has_feature("web"):
		var v = JavaScriptBridge.eval("window.location.origin + window.location.pathname", true)
		if v != null and String(v) != "":
			base = String(v)
	return "%s?raum=%s%s" % [base, code, "&vs=1" if Versus.open else ""]


func host() -> void:
	joining = false
	_connect("%s?v=2" % _url)


func join(room: String) -> void:
	joining = true
	_connect("%s?v=2&raum=%s" % [_url, room.strip_edges().to_upper()])


func leave() -> void:
	if _ws:
		_ws.close()
	_ws = null
	_set_state(State.OFF)
	code = ""
	spieler = 0
	host_id = 0
	_clear_peers()
	if OS.has_feature("web"):
		# Drop ?raum= so a reload doesn't join again.
		JavaScriptBridge.eval("history.replaceState(null, '', window.location.pathname)", true)
	url_room = ""


func _connect(url: String) -> void:
	if _ws:
		_ws.close()
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 1 << 20
	_ws.outbound_buffer_size = 1 << 20
	if not OS.has_feature("web"):
		_ws.handshake_headers = PackedStringArray(["Origin: " + ORIGIN])
	var err := _ws.connect_to_url(url)
	error_text = ""
	if err != OK:
		_fail(Lang.t("Verbindung fehlgeschlagen (%d)") % err)
		return
	_set_state(State.CONNECTING)


func send(msg: Dictionary) -> void:
	if not is_coop() or _ws == null:
		return
	msg["von"] = spieler
	if direct.links.is_empty() or not msg.t in direct.TYPES:
		_ws.send_text(JSON.stringify(msg))
		return
	# Directly to whom that works, the relay takes it to the others.
	var packet := JSON.stringify(msg).to_utf8_buffer()
	var left := [int(msg.an)] if msg.has("an") else peers.keys()
	var all := left.size()
	left = left.filter(func(id: int) -> bool: return not direct.send_to(id, msg, packet))
	if left.size() == all:
		_ws.send_text(packet.get_string_from_utf8())
		return
	for id: int in left:
		msg["an"] = id
		_ws.send_text(JSON.stringify(msg))


## A message that came past the relay.
func receive_direct(m: Dictionary) -> void:
	if state == State.ROOM and peers.has(int(m.von)) and int(m.get("an", spieler)) == spieler:
		_hand_out(m)


func _hand_out(m: Dictionary) -> void:
	match String(m.get("t", "")):
		"rtc":
			direct.on_message(m)
		"vping", "vpong":
			direct.on_ping(m)
		_:
			message.emit(m)


func _process(delta: float) -> void:
	if _ws == null:
		return
	_ws.poll()
	match _ws.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			while _ws.get_available_packet_count() > 0:
				var pkt := _ws.get_packet()
				if not _ws.was_string_packet():
					continue
				var data = JSON.parse_string(pkt.get_string_from_utf8())
				if data is Dictionary:
					_on_msg(data)
			_ping_t -= delta
			if _ping_t <= 0.0 and state == State.ROOM:
				_ping_t = 2.0
				_ws.send_text(JSON.stringify({"t": "ping", "ts": Time.get_ticks_msec()}))
		WebSocketPeer.STATE_CLOSED:
			if state == State.CONNECTING and joining and _ws.get_close_code() != -1:
				# Turned away. The server says why ("fehler") and closes at
				# once, and Godot drops what came together with the close.
				_fail("Kein offener Raum mit dieser Nummer, oder er ist voll")
			elif state != State.OFF and state != State.ERROR:
				_fail("Verbindung getrennt")
			_ws = null


func _on_msg(m: Dictionary) -> void:
	match String(m.get("t", "")):
		"raum":
			code = String(m.get("code", ""))
			spieler = int(m.get("spieler", 1))
			host_id = int(m.get("host", spieler))
			_set_state(State.ROOM)
			var mit: Array = m.get("mitspieler", [])
			others = mit.size()
			for id in mit:
				_add_peer(int(id))
			_set_partner(others > 0)
		"partner":
			var id := int(m.get("spieler", 0))
			if bool(m.get("da", false)):
				others += 1
				_add_peer(id)
			else:
				others = maxi(0, others - 1)
				_drop_peer(id)
			_set_partner(others > 0 or not peers.is_empty())
			_set_host(int(m.get("host", host_id)))
		"pong":
			rtt_ms = float(Time.get_ticks_msec() - int(m.get("ts", 0)))
		"fehler":
			var g := String(m.get("grund", ""))
			_fail({"raum_unbekannt": Lang.t("Raum nicht gefunden"), "raum_voll": Lang.t("Raum ist schon voll (max. %d)") % MAX_PLAYERS,
				"neu_laden": Lang.t("Neue Spielversion: bitte die Seite neu laden")}.get(g, Lang.t("Fehler: ") + g))
			if _ws:
				_ws.close()
			_ws = null
		"voll":   # from a co-op host, see _add_peer
			if int(m.get("von", 0)) == host_id and int(m.get("an", 0)) == spieler:
				_fail(Lang.t("Raum ist schon voll (max. %d)") % COOP_PLAYERS)
				if _ws:
					_ws.close()
				_ws = null
		_:
			if m.has("an") and int(m.an) != spieler:
				return   # addressed to another player
			var von := int(m.get("von", 0))
			if von > 0 and von != spieler:
				if not peers.has(von):
					_add_peer(von)
					_set_partner(true)
			_hand_out(m)


func _add_peer(id: int) -> void:
	if id <= 0 or id == spieler:
		return
	if not peers.has(id):
		peers[id] = true
		peer_joined.emit(id)
		if is_host() and not Versus.open and peers.size() >= COOP_PLAYERS:
			send({"t": "voll", "an": id})
		status_changed.emit()


func _set_host(id: int) -> void:
	if id <= 0 or id == host_id:
		return
	host_id = id
	host_changed.emit(id)
	status_changed.emit()


func _drop_peer(id: int) -> void:
	if peers.has(id):
		peers.erase(id)
		peer_left.emit(id)
		status_changed.emit()


func _clear_peers() -> void:
	for id in peers.keys():
		_drop_peer(id)
	others = 0
	_set_partner(false)


func _fail(text: String) -> void:
	error_text = text
	_clear_peers()
	_set_state(State.ERROR)


func _set_state(s: State) -> void:
	state = s
	status_changed.emit()


func _set_partner(p: bool) -> void:
	if p == partner:
		return
	partner = p
	partner_changed.emit(p)
	status_changed.emit()


## Short status line for menus / HUD.
func status_text() -> String:
	match state:
		State.CONNECTING:
			return "Verbinde mit dem Spielserver ..."
		State.ROOM:
			if Versus.open:
				return Lang.t("Raum %s  ·  %d Spieler") % [code, player_count()]
			if partner:
				return Lang.t("Koop: %d Spieler (Raum %s, %d ms)") % [player_count(), code, int(rtt_ms)]
			return Lang.t("Raum %s: warte auf Mitspieler ...") % code
		State.ERROR:
			return Lang.t(error_text) if Versus.open else Lang.t("Koop: ") + Lang.t(error_text)
	return ""
