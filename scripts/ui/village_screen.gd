extends RefCounted
## Talking to somebody in the village (VillageData.PEOPLE): what they say, a
## few questions, and below it what they sell, build or forge. Drawn on the menu's
## canvas; its buttons begin with "vi_", so menu_layer.gd hands their presses
## over to press(). Rules and prices: scripts/core/economy.gd.
##
## Everything on sale is a card: one tap does the one thing that makes sense
## for it now (make, take, refine ...).

const Villager := preload("res://scripts/world/villager.gd")
const GOLD := Color(1.0, 0.85, 0.35)
const GREEN := Color(0.4, 1.0, 0.6)
const BLUE := Color(0.6, 0.8, 1.0)
const ORANGE := Color(1.0, 0.7, 0.4)

var _menu: CanvasLayer      # menu_layer.gd: _text, _button, signals
var _who := {}
var _line := ""
var _portrait: Node2D
var _keys := false          # the keyboard moves through the cards
var _tight := false


func _init(menu: CanvasLayer) -> void:
	_menu = menu


func talk_to(who: Dictionary) -> void:
	_who = who
	_keys = not GameInput.touch_ui()
	var talks: Dictionary = Economy.state().talks
	var n: int = talks.get(who.id, 0)
	talks[who.id] = n + 1
	_line = who.hello[n % who.hello.size()]
	closed()
	_portrait = Villager.new()
	_portrait.def = who
	_portrait.portrait = true
	_menu.add_child(_portrait)


func closed() -> void:
	if is_instance_valid(_portrait):
		_portrait.queue_free()
	_portrait = null


func shop() -> String:
	return _who.get("shop", "")


## Keyboard: moves like the controller, J / Enter presses, Esc goes.
func key_choice(event: InputEvent) -> String:
	if event.is_action_pressed("pause"):
		return "vi_back"
	for step: Array in [["move_left", "left"], ["move_right", "right"], ["fly_up", "up"], ["fly_down", "down"]]:
		if event.is_action_pressed(step[0]):
			_keys = true
			_menu.pad_command(step[1])
			return ""
	if event.is_action_pressed("attack") or (event is InputEventKey and event.pressed and event.physical_keycode == KEY_ENTER):
		_keys = true
		return _menu._pad_focus()
	return ""


func press(id: String) -> void:
	id = id.trim_prefix("vi_")
	if id == "back":
		_menu.resume_pressed.emit()
		return
	if id.begins_with("ask_"):
		_line = VillageData.answer(_who.ask[int(id.trim_prefix("ask_"))])
		return
	var what := id.get_slice(":", 0)
	var arg := id.get_slice(":", 1) if ":" in id else ""
	var done := false
	match what:
		"potion":
			done = Economy.buy_potion()
		"belt":
			done = Economy.buy_belt()
		"build":
			done = Economy.build(arg)
		"collect":
			done = Economy.collect_mill() > 0
		"take":
			done = Economy.collect_forge() != ""
		"craft":
			done = Economy.craft(arg)
		"refine":
			done = Economy.refine(arg)
		"equip":
			Economy.equip(arg)
			done = true
		"pour":
			done = Economy.pour_echo(arg) > 0
	if done:
		Sfx.play("levelup" if what in ["build", "craft", "refine", "belt", "pour"] else "orb", 1.2)
		GameState.save_progress()
		_menu.village_changed.emit()


# ---------------------------------------------------------------------------
# What is on offer
# ---------------------------------------------------------------------------

## One card: id "" = only information. name, color, text (translated), action
## (translated), cost [Glutsplitter, material, region], ok = can be pressed,
## bar 0..1.
func _card(id: String, name: String, color: Color, text: String, action := "", cost := [], ok := true, bar := -1.0) -> Dictionary:
	return {"id": id, "name": Lang.t(name), "color": color, "text": text, "action": Lang.t(action), "cost": cost, "ok": ok, "bar": bar}


## Wide cards on top, then a grid of columns.
func wares() -> Dictionary:
	match shop():
		"healer":
			return {"top": [_potion_card(), _belt_card()], "grid": [], "columns": 1}
		"mill":
			return {"top": _mill_cards(), "grid": [], "columns": 1}
		"forge":
			var grid := []
			for id: String in EconomyData.WEAPONS:
				if Economy.simple(id) and EconomyData.WEAPONS[id].simple <= maxi(1, Economy.state().forge):
					grid.append(_weapon_card(id, false))
			return {"top": [_machine_card("forge")] + _job_card(), "grid": grid if Economy.state().forge > 0 else [], "columns": 2}
		"smith":
			return {"top": [], "grid": _smith_cards(), "columns": 2}
		"echo":
			return {"top": [_echo_card(), _machine_card("echo")] if Economy.state().echo > 0 else [_machine_card("echo")], "grid": _pour_cards(), "columns": 3}
	return {"top": [], "grid": [], "columns": 1}


func _potion_card() -> Dictionary:
	var block := Economy.potion_block()
	var price := Economy.potion_price()
	return _card("potion" if block == "" else "", "Heiltrank", GREEN,
		Lang.t("Am Gürtel: %d von %d  ·  heilt die Hälfte des Lebens") % [Economy.state().potions, Economy.belt()],
		"Kaufen" if block == "" else block, [price] if block == "" else [], Economy.can_pay([price]))


func _belt_card() -> Dictionary:
	var next := Economy.next_belt()
	var now := Lang.t("Platz für %d Tränke") % Economy.state().belt
	if DifficultyData.current() == "merciless":
		now = Lang.t("Gnadenlos: nur ein Trank pro Run")
	if next.is_empty():
		return _card("", "Trankgürtel", GOLD, now, "Größer geht es nicht")
	if GameState.best_stage < next[0]:
		return _card("", "Trankgürtel", GOLD, now, Lang.t("Mehr Platz ab Stage %d") % next[0])
	return _card("belt", "Trankgürtel", GOLD, now, "Erweitern", [next[1]], Economy.can_pay([next[1]]))


func _mill_cards() -> Array:
	var v := Economy.state()
	var out := []
	if v.mill > 0:
		out.append(_card("collect" if v.mill_store > 0 else "", "Glutsplitter", EconomyData.EMBER,
			Lang.t("Gemahlen: %d von %d") % [v.mill_store, Economy.room("mill")], "Abholen" if v.mill_store > 0 else "Noch leer", [], true, float(v.mill_store) / Economy.room("mill")))
	return out + [_machine_card("mill")]


func _machine_card(id: String) -> Dictionary:
	var lvl: int = Economy.state()[id]
	var m: Dictionary = EconomyData.MACHINES[id]
	var at := maxi(lvl, 1) - 1
	var text := ""
	match id:
		"mill":
			text = Lang.t("%d Glutsplitter pro besiegter Gruppe, später mehr") % m.make[at]
		"forge":
			text = Lang.t("Schmiedet einfache Waffen in %d besiegten Gruppen") % m.steps[at]
		"echo":
			text = Lang.t("Merkt sich %d %% der verdienten Meisterungs-EP") % roundi(m.make[at] * 100.0)
	var name := Lang.t(m.name) + (Lang.t("  ·  Stufe %d von %d") % [lvl, m.price.size()] if lvl > 0 else "")
	var price := Economy.machine_price(id)
	if price < 0:
		return _card("", name, BLUE, text, "Fertig ausgebaut")
	return _card("build:" + id, name, BLUE, text, "Verbessern" if lvl > 0 else "Bauen", [price], Economy.can_pay([price]))


func _job_card() -> Array:
	var v := Economy.state()
	if v.job == "":
		return []
	var w: Dictionary = EconomyData.WEAPONS[v.job]
	if v.job_left > 0:
		return [_card("", w.name, w.color, Lang.t("Im Ofen, noch %d besiegte Gruppen") % v.job_left, "Glüht noch")]
	return [_card("take", w.name, w.color, Lang.t("Fertig!"), "Abholen")]


## State of one weapon: make it, take it, refine it. The Schmelzofen only
## makes them, refining is the smith's work.
func _weapon_card(id: String, refines: bool) -> Dictionary:
	var w: Dictionary = EconomyData.WEAPONS[id]
	var v := Economy.state()
	var step: int = v.weapons.get(id, 0)
	var text: String = Lang.t("+%d %% Schaden") % roundi(Economy.bonus_at(id, step) * 100.0)
	if w.has("trait"):
		text += "  ·  " + Lang.t(EconomyData.TRAITS[w.trait])
	if not Economy.owned(id):
		var cost := Economy.craft_cost(id) + [w.mat]
		if refines or v.job == "":
			return _card("craft:" + id, w.name, w.color, text, "Schmieden", cost, Economy.can_pay(cost, id))
		return _card("", w.name, w.color, text, "Im Ofen" if v.job == id else "Ofen ist belegt")
	var name := Lang.t(w.name) + ("  %d/%d" % [step, Economy.steps(id)] if step > 0 else "")
	if v[w.slot] != id:
		return _card("equip:" + id, name, w.color, text, "Benutzen")
	var next := Economy.refine_cost(id)
	if not refines or next.is_empty():
		return _card("", name, w.color, text, "In Benutzung")
	return _card("refine:" + id, name, w.color, text, "Verfeinern", next + [w.mat], Economy.can_pay(next, id))


## Left swords, right fists. A simple weapon that is in use comes first.
func _smith_cards() -> Array:
	var out := []
	var now := EconomyData.SLOTS.map(func(slot: String) -> String:
		var id: String = Economy.state()[slot]
		return id if id != "" and Economy.simple(id) else "")
	if now[0] != "" or now[1] != "":
		for id: String in now:
			out.append(_weapon_card(id, true) if id != "" else {})
	for id: String in EconomyData.WEAPONS:
		if not Economy.simple(id) and known(EconomyData.WEAPONS[id].mat):
			out.append(_weapon_card(id, true))
	return out


## Nothing about regions one has not reached yet.
static func known(region: int) -> bool:
	return GameState.best_stage > region


func _echo_card() -> Dictionary:
	var v := Economy.state()
	var room := Economy.room("echo")
	return _card("", Lang.t("Gespeichert: %d von %d EP") % [v.echo_store, room], Color(0.75, 0.65, 1.0),
		Lang.t("Fließt ganz in eine Meisterung. Üben bringt immer mehr."), "Unten wählen" if v.echo_store > 0 else "Noch leer", [], true, float(v.echo_store) / room)


func _pour_cards() -> Array:
	var v := Economy.state()
	if v.echo <= 0:
		return []
	var out := []
	for id: String in GameState.disciplines():
		var lvl := GameState.prof_level(id)
		var after := MasteryData.prof_level_at(int(GameState.prof.get(id, 0)) + int(v.echo_store))
		var text := Lang.t("Stufe %d") % lvl + (" → %d" % after if after > lvl else "")
		var ok: bool = v.echo_store > 0 and not GameState.prof_capped(id)
		out.append(_card("pour:" + id if ok else "", MasteryData.discipline_name(id, lvl), Color(0.75, 0.65, 1.0), text, "", [], true, GameState.prof_progress(id)))
	return out


# ---------------------------------------------------------------------------
# Drawing
# ---------------------------------------------------------------------------

func draw(canvas: Control, vp: Vector2) -> void:
	# Only talking: one still sees the village.
	canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.05, 0.03, 0.05, 0.9 if shop() != "" else 0.3))
	if _who.is_empty():
		return
	_tight = vp.y < 620.0
	var w := minf(vp.x - 28.0, 1120.0)
	var x := (vp.x - w) * 0.5
	var head := 122.0 if _tight else 168.0
	if shop() == "":
		canvas.draw_rect(Rect2(0, 0, vp.x, head + 6.0), Color(0.05, 0.03, 0.05, 0.85))
	# Who talks, in the light of the fire
	var face := 96.0 if _tight else 130.0
	canvas.draw_rect(Rect2(x, 10, face, head - 14.0), Color(1.0, 0.6, 0.3, 0.12))
	canvas.draw_rect(Rect2(x, 10, face, head - 14.0), Color(1.0, 0.7, 0.4, 0.5), false, 2.0)
	if is_instance_valid(_portrait):
		var k := (0.95 if _tight else 1.3) / maxf(1.0, _portrait.height() / 98.0)
		_portrait.scale = Vector2(k, k)
		_portrait.position = Vector2(x + face * 0.46, head - 16.0)
	var tx := x + face + 16.0
	var tw := x + w - tx
	var name_y := 34.0 if _tight else 44.0
	var name_size := 24 if _tight else 30
	_menu._fit_text(Vector2(tx, name_y), _who.name, name_size, tw * 0.45, GOLD)
	var nw := ThemeDB.fallback_font.get_string_size(Lang.t(_who.name), HORIZONTAL_ALIGNMENT_LEFT, -1, name_size).x
	_menu._fit_text(Vector2(tx + nw + 16.0, name_y), _who.role, 16 if _tight else 19, tw - nw - 20.0, Color(0.85, 0.85, 0.95, 0.85))
	_menu._fit_text(Vector2(tx, name_y + (28 if _tight else 40)), _line, 18 if _tight else 22, tw, Color(1.0, 0.96, 0.88))
	var by := 76.0 if _tight else 106.0
	var bh := 40.0 if _tight else 50.0
	var back := 130.0 if _tight else 170.0
	var n: int = _who.ask.size()
	var qw := (tw - back - 10.0 * n) / n
	for i in n:
		_menu._button("vi_ask_%d" % i, Rect2(tx + (qw + 10.0) * i, by, qw, bh), _who.ask[i][0], BLUE)
	_menu._button("vi_back", Rect2(x + w - back, by, back, bh), "Bis bald", GREEN)
	if shop() != "":
		_draw_purse(canvas, Rect2(x, head + 6.0, w, 26.0))
		_draw_wares(canvas, Rect2(x, head + 40.0, w, vp.y - head - 50.0))
	if _keys and not Gamepad.active and _menu._buttons.has(_menu._pad_focus()):
		Gamepad.draw_focus(canvas, _menu._buttons[_menu._pad_focus()])


static func gem(canvas: Control, c: Vector2, color: Color, r := 7.0) -> void:
	canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 1.3), c + Vector2(r, 0), c + Vector2(0, r * 1.3), c + Vector2(-r, 0)]), color)
	canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 1.3), c + Vector2(0, r * 1.3), c + Vector2(-r, 0)]), color.lightened(0.35))


func _draw_purse(canvas: Control, r: Rect2) -> void:
	canvas.draw_rect(r, Color(1, 1, 1, 0.05))
	var items := [["Glutsplitter", EconomyData.EMBER, Economy.embers()]]
	if shop() in ["forge", "smith"]:
		for i in EconomyData.MATERIALS.size():
			if known(i):
				items.append([EconomyData.MATERIALS[i].name, EconomyData.MATERIALS[i].color, Economy.state().mats[i]])
	var step := minf(r.size.x / items.size(), 220.0)
	for i in items.size():
		var x := r.position.x + 14.0 + step * i
		gem(canvas, Vector2(x, r.get_center().y), items[i][1])
		_menu._fit_text(Vector2(x + 14.0, r.get_center().y + 6.0), "%d  %s" % [items[i][2], Lang.t(items[i][0])], 16, step - 30.0, Color.WHITE)


func _draw_wares(canvas: Control, r: Rect2) -> void:
	var list := wares()
	var rows: int = list.top.size() + ceili(float(list.grid.size()) / list.columns)
	if rows == 0:
		return
	var gap := 6.0 if _tight else 9.0
	var h := minf((r.size.y - gap * (rows - 1)) / rows, 58.0 if _tight else 74.0)
	var y := r.position.y
	for c: Dictionary in list.top:
		_draw_card(canvas, Rect2(r.position.x, y, r.size.x, h), c)
		y += h + gap
	var w: float = (r.size.x - gap * (list.columns - 1)) / list.columns
	for i in list.grid.size():
		if not list.grid[i].is_empty():
			_draw_card(canvas, Rect2(r.position.x + (w + gap) * (i % int(list.columns)), y + (h + gap) * (i / int(list.columns)), w, h), list.grid[i])


func _draw_card(canvas: Control, r: Rect2, c: Dictionary) -> void:
	var live: bool = c.id != "" and c.ok
	if c.id != "":
		_menu._buttons["vi_" + c.id] = r   # too dear ones too: one can look at them
	var col: Color = c.color
	canvas.draw_rect(r, Color(col, 0.16 if live else 0.06))
	canvas.draw_rect(Rect2(r.position, Vector2(5, r.size.y)), Color(col, 0.95 if live else 0.45))
	if live:
		canvas.draw_rect(r, Color(col, 0.6), false, 2.0)
	if c.bar >= 0.0:
		canvas.draw_rect(Rect2(r.position.x + 5, r.end.y - 4, (r.size.x - 5.0) * clampf(c.bar, 0.0, 1.0), 4), Color(col, 0.8))
	var right := r.end.x - 14.0
	var font := ThemeDB.fallback_font
	var small := 14 if _tight else 16
	var big := 17 if _tight else 20
	var mid := r.get_center().y
	var aside := 0.0
	if c.action != "":
		var size := small + 1
		while size > 10 and font.get_string_size(c.action, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > r.size.x * 0.34:
			size -= 1
		var aw := font.get_string_size(c.action, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		_menu._fit_text(Vector2(right - aw, mid - 4.0 if not c.cost.is_empty() else mid + 5.0), c.action, size, aw + 2.0, Color.WHITE if live else Color(1, 1, 1, 0.55))
		aside = aw
	if not c.cost.is_empty():
		aside = maxf(aside, _draw_cost(canvas, Vector2(right, mid + 17.0), c.cost, small))
	var tw := r.size.x - aside - 46.0
	_menu._fit_text(Vector2(r.position.x + 18.0, mid - 4.0), c.name, big, tw, col.lightened(0.35))
	_menu._fit_text(Vector2(r.position.x + 18.0, mid + 16.0), c.text, small, tw, Color(0.88, 0.88, 0.97, 0.95 if live or c.id == "" else 0.7))


## Prices, written from the right. What is missing is red. Returns the width.
func _draw_cost(canvas: Control, at: Vector2, cost: Array, size: int) -> float:
	var parts := [[cost[0], EconomyData.EMBER, Economy.embers()]]
	if cost.size() > 2:
		parts.push_front([cost[1], EconomyData.MATERIALS[cost[2]].color, Economy.state().mats[cost[2]]])
	var x := at.x
	for p: Array in parts:
		var text := str(p[0])
		x -= ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		_menu._fit_text(Vector2(x, at.y), text, size, 90.0, Color.WHITE if p[2] >= p[0] else Color(1.0, 0.45, 0.4))
		x -= 11.0
		gem(canvas, Vector2(x, at.y - 5.0), p[1], 5.5)
		x -= 18.0
	return at.x - x
