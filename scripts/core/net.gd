extends Node
## Autoload "Net": online co-op for two players through the room relay.
##
## The relay (wss://…/ws) pairs two clients in a room and forwards every
## JSON message unchanged to the partner. Server messages:
##   {t:"raum", code, spieler: 1|2, partner: bool}   on connect
##   {t:"partner", da: bool}                          partner joined / left
##   {t:"pong", ts}                                   answer to our ping
##   {t:"fehler", grund: "raum_unbekannt"|"raum_voll"}
## Player 1 creates the room and is the HOST: it runs the enemies, waves and
## bosses. Player 2 (GUEST) joins with ?raum=CODE and mirrors them.
## Each player simulates their own character and keeps their own progress.
##
##   Net.host()            create a room (title menu "Koop")
##   Net.join("ABCDE")     join a room (automatic from ?raum= in the URL)
##   Net.send({...})       to the partner (dropped when alone)
##   Net.message(dict)     everything the partner sends

signal status_changed
signal message(msg: Dictionary)
signal partner_changed(present: bool)

const RELAY_URL := "wss://spiel.tail2d6d06.ts.net/ws"
const GAME_URL := "https://furiokoman.github.io/side-scroller-rpg/"
## The relay only accepts this origin (browsers send it; native test
## builds have to set it themselves).
const ORIGIN := "https://furiokoman.github.io"

enum State { OFF, CONNECTING, ROOM, ERROR }

var state := State.OFF
var code := ""
var spieler := 0              # 1 = host, 2 = guest
var partner := false
var error_text := ""
var rtt_ms := 0.0
## Room code from the page URL (?raum=CODE), read once at startup.
var url_room := ""

## The stage's co-op sync node (scripts/net/coop.gd), set while a stage runs.
var coop: Node

var _ws: WebSocketPeer
var _ping_t := 0.0
var _next_id := 1
var _url := RELAY_URL


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var env := OS.get_environment("SPIRIT_RELAY")   # tests: local relay
	if env != "":
		_url = env
	url_room = _read_url_room()


func _read_url_room() -> String:
	var raw := ""
	if OS.has_feature("web"):
		var v = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('raum') || ''", true)
		raw = String(v) if v != null else ""
	else:
		raw = OS.get_environment("SPIRIT_RAUM")
	return raw.strip_edges().to_upper().left(8)


## Sends a skill visual to the partner (no-op when alone).
func fx(d: Dictionary) -> void:
	if is_coop() and is_instance_valid(coop):
		coop.send_fx(d)


func is_coop() -> bool:
	return state == State.ROOM and partner


func is_host() -> bool:
	return is_coop() and spieler == 1


func is_guest() -> bool:
	return is_coop() and spieler == 2


func in_room() -> bool:
	return state == State.ROOM


func new_id() -> int:
	_next_id += 1
	return _next_id


## Link a friend opens to join this room.
func invite_link() -> String:
	var base := GAME_URL
	if OS.has_feature("web"):
		var v = JavaScriptBridge.eval("window.location.origin + window.location.pathname", true)
		if v != null and String(v) != "":
			base = String(v)
	return "%s?raum=%s" % [base, code]


func host() -> void:
	_connect(_url)


func join(room: String) -> void:
	_connect("%s?raum=%s" % [_url, room.strip_edges().to_upper()])


func leave() -> void:
	if _ws:
		_ws.close()
	_ws = null
	_set_state(State.OFF)
	code = ""
	spieler = 0
	_set_partner(false)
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
		_fail("Verbindung fehlgeschlagen (%d)" % err)
		return
	_set_state(State.CONNECTING)


func send(msg: Dictionary) -> void:
	if not is_coop() or _ws == null:
		return
	_ws.send_text(JSON.stringify(msg))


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
			if state != State.OFF and state != State.ERROR:
				_fail("Verbindung getrennt")
			_ws = null


func _on_msg(m: Dictionary) -> void:
	match String(m.get("t", "")):
		"raum":
			code = String(m.get("code", ""))
			spieler = int(m.get("spieler", 1))
			_set_state(State.ROOM)
			_set_partner(bool(m.get("partner", false)))
		"partner":
			_set_partner(bool(m.get("da", false)))
		"pong":
			rtt_ms = float(Time.get_ticks_msec() - int(m.get("ts", 0)))
		"fehler":
			var g := String(m.get("grund", ""))
			_fail({"raum_unbekannt": "Raum nicht gefunden", "raum_voll": "Raum ist schon voll"}.get(g, "Fehler: " + g))
			if _ws:
				_ws.close()
			_ws = null
		_:
			message.emit(m)


func _fail(text: String) -> void:
	error_text = text
	partner = false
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
			return "Verbinde mit Koop-Server ..."
		State.ROOM:
			if partner:
				return "Koop: verbunden (Raum %s, %d ms)" % [code, int(rtt_ms)]
			return "Raum %s: warte auf Mitspieler ..." % code
		State.ERROR:
			return "Koop: " + error_text
	return ""
