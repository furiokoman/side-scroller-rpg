extends RefCounted
## The chest of a cellar or a walled-up room: its picture and what is in it.
## What is worth finding once (a memory, a push for a mastery) is only in
## there the first time; life, energy and XP are there on every run.

const GOLD := Color(1.0, 0.83, 0.4)


## `id`: the map object it belongs to. `rich`: the treasure of a walled-up room.
static func give(player: Node, at: Vector2, id: int, rich: bool) -> void:
	var first := GameState.find_secret(ObjectData.secrets(MapGen.current).find(id))
	Sfx.play("levelup", 1.2)
	GameFeel.hit_spark(at + Vector2(0, -30), 0.0, GOLD, 3.0 if rich else 2.0)
	GameFeel.text_popup(at + Vector2(0, -70), "Geheimer Fund", GOLD)
	player.heal(player.stats.max_hp * (0.5 if rich else 0.3))
	player.add_energy(player.stats.max_energy)
	var main := player.get_tree().current_scene
	if main and main.has_method("_on_xp_collected"):
		main._on_xp_collected(int(round((26.0 if rich else 14.0) * GameState.enemy_mult())))
	if main and main.has_method("give_material"):
		main.give_material(EconomyData.MATS_RICH if rich else EconomyData.MATS_TREASURE, at)
	if not first or not rich:
		return
	# Every third room keeps a memory, the others help the best mastery along.
	var room := (GameState.stage + id) % 3 == 0
	if room and not StoryData.next_memory(GameState.stage, GameState.memories).is_empty() and main and main.has_method("show_memory"):
		main.show_memory()
		return
	var m := GameState.best_mastery()
	if m != "":
		GameState.add_prof(m, int(MasteryData.prof_xp_for(GameState.prof_level(m)) * 0.5))
		GameFeel.text_popup(at + Vector2(0, -100), "Meisterung wächst", Color(0.7, 1.0, 0.75))


static func paint(b: MeshBrush, c: Vector2, opened: bool, open_t: float) -> void:
	var wood := Color(0.45, 0.26, 0.15)
	b.glow(c + Vector2(0, -20), 74, 60, Color(GOLD, 0.35 + 0.25 * float(opened)))
	if FotoThings.put(b, "chestopen" if opened else "chest", c):
		if opened:
			b.glow(c + Vector2(0, -30), 60, 46, Color(1, 0.9, 0.5, 0.8 * (1.0 - minf(open_t, 0.8))))
		return
	b.grad(Rect2(c.x - 27, c.y - 27, 54, 27), wood, wood.darkened(0.35))
	var lift := minf(open_t * 5.0, 1.0) * 17.0
	if opened:
		b.draw_rect(Rect2(c.x - 24, c.y - 27 - lift, 48, lift), Color(0.12, 0.07, 0.05))
		b.glow(c + Vector2(0, -30), 60, 46, Color(1, 0.9, 0.5, 0.8 * (1.0 - minf(open_t, 0.8))))
	b.draw_colored_polygon(PackedVector2Array([Vector2(c.x - 29, c.y - 27 - lift), Vector2(c.x - 22, c.y - 40 - lift), Vector2(c.x + 22, c.y - 40 - lift), Vector2(c.x + 29, c.y - 27 - lift)]), wood.lightened(0.12))
	for s: float in [-20.0, 14.0]:
		b.draw_rect(Rect2(c.x + s, c.y - 27, 6, 27), GOLD.darkened(0.3))
	b.draw_rect(Rect2(c.x - 5, c.y - 30, 10, 12), GOLD)
