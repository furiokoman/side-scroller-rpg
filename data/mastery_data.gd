class_name MasteryData
## The masteries (Meisterung): they grow by USING things and are never
## capped. First what every mastery unlocks on its way to level 100 (PERKS),
## then the curve (XP per level) and, mastery by mastery, what a level does:
## Wille der Wacht, Sprung & Flug, sword and fist, Sonnenlanze, Leerenschnitt, the
## Sonnenform, clones, Mahlstrom, Energieniveau.
## By level 100 everything is unlocked; the levels go on forever after that
## and keep raising the numbers (damage, range, ...).
##
## One entry = {lvl, key, name, desc}:
##   key  : checked in code with GameState.has_perk(discipline, key).
##          "" = the unlock lives elsewhere (tier levels in SkillData).
##   name / desc : banner on level up and the list in the Meisterung tab.
## Tree nodes (`prof` in SkillData.UPGRADES), skills (`unlock` in
## SkillData.SKILLS) and clone abilities are added by unlocks().
const PERKS := {
	"sword": [
		{"lvl": 10, "key": "deep_cut", "name": "Tiefe Schnitte", "desc": "Schnitte bluten doppelt so stark"},
		{"lvl": 30, "key": "wave", "name": "Klingenwelle", "desc": "Der letzte Hieb der Kombo schießt eine Welle"},
		{"lvl": 40, "key": "spin", "name": "Rundumschlag", "desc": "Der letzte Hieb trifft auch hinter dir"},
		{"lvl": 60, "key": "execute", "name": "Gnadenstoß", "desc": "Hiebe besiegen Gegner unter 15 % HP sofort (keine Bosse)"},
		{"lvl": 75, "key": "double", "name": "Doppelschnitt", "desc": "Jeder Hieb schneidet ein zweites Mal (35 % Schaden)"},
		{"lvl": 90, "key": "wave_all", "name": "Klingensturm", "desc": "Jeder Hieb schießt eine Welle"},
		{"lvl": 100, "key": "master", "name": "Schwertheiliger", "desc": "+50 % Schwertschaden, Wellen fliegen doppelt so weit"},
	],
	"fist": [
		{"lvl": 25, "key": "shock", "name": "Schockfaust", "desc": "Der Aufwärtshaken löst eine Schockwelle aus"},
		{"lvl": 35, "key": "stun", "name": "Betäubungsfaust", "desc": "Der Aufwärtshaken betäubt"},
		{"lvl": 60, "key": "gatling", "name": "Faust-Gatling", "desc": "Fäuste schlagen 30 % schneller"},
		{"lvl": 70, "key": "breaker", "name": "Blockbrecher", "desc": "Jeder Schlag bricht Blocks"},
		{"lvl": 85, "key": "cannon", "name": "Luftkanone", "desc": "Der Aufwärtshaken schießt eine Druckluftkugel nach vorn"},
		{"lvl": 100, "key": "master", "name": "Faustgott", "desc": "Jeder Schlag löst eine Schockwelle aus"},
	],
	"flight": [
		{"lvl": 10, "key": "", "name": "Luftsprung", "desc": "+1 Sprung in der Luft"},
		{"lvl": 18, "key": "speed", "name": "Leichtfuß", "desc": "+15 % Lauftempo"},
		{"lvl": 25, "key": "", "name": "Zweiter Luftsprung", "desc": "+1 Sprung in der Luft"},
		{"lvl": 32, "key": "air_dash", "name": "Doppel-Dash", "desc": "Zwei Dashes in der Luft"},
		{"lvl": 40, "key": "", "name": "Fliegen", "desc": "Hoch und runter fliegen"},
		{"lvl": 55, "key": "impact", "name": "Meteorlandung", "desc": "Landen aus großer Höhe löst eine Schockwelle aus"},
		{"lvl": 70, "key": "", "name": "Dritter Luftsprung", "desc": "+1 Sprung in der Luft"},
		{"lvl": 85, "key": "air_cut", "name": "Überschall", "desc": "Dashes in der Luft verletzen alle Gegner im Weg"},
		{"lvl": 100, "key": "master", "name": "Herr der Lüfte", "desc": "Unbegrenzt Dashes in der Luft, Flugtempo x1,5"},
	],
	"energy_mastery": [
		{"lvl": 8, "key": "kill_energy", "name": "Energieernte", "desc": "Jeder besiegte Gegner gibt 5 Energie"},
		{"lvl": 22, "key": "second_wind", "name": "Zweiter Atem", "desc": "Unter 25 % Energie doppelte Regeneration"},
		{"lvl": 55, "key": "armor", "name": "Energierüstung", "desc": "Über 50 % Energie: 10 % weniger Schaden"},
		{"lvl": 65, "key": "overdrive", "name": "Innere Kraft", "desc": "Der Overdrive füllt sich 30 % schneller"},
		{"lvl": 75, "key": "surplus", "name": "Überschuss", "desc": "Über 80 % Energie: Skills +20 % Schaden"},
		{"lvl": 88, "key": "free_cast", "name": "Reine Energie", "desc": "20 % Chance, dass ein Skill nichts kostet"},
		{"lvl": 100, "key": "master", "name": "Grenzenlos", "desc": "Alle Evolutionen halten gut 40 % länger"},
	],
	"kamehameha": [
		{"lvl": 8, "key": "salvo", "name": "Pfeilsalve", "desc": "Antippen schießt drei Lichtpfeile"},
		{"lvl": 20, "key": "", "name": "Gleißende Lanze", "desc": "x1,5 Schaden, heller und größer"},
		{"lvl": 32, "key": "burn", "name": "Nachglühen", "desc": "Der Strahl setzt Gegner in Brand"},
		{"lvl": 45, "key": "blast", "name": "Druckwelle", "desc": "Beim Abfeuern fliegen nahe Gegner weg"},
		{"lvl": 60, "key": "", "name": "Zenitlanze", "desc": "10-facher Schaden"},
		{"lvl": 75, "key": "homing", "name": "Suchende Pfeile", "desc": "Lichtpfeile verfolgen Gegner"},
		{"lvl": 88, "key": "twin", "name": "Doppelstrahl", "desc": "Ein zweiter Strahl nach hinten (50 % Schaden)"},
		{"lvl": 100, "key": "", "name": "Urlicht", "desc": "20-facher Schaden"},
	],
	"getsuga": [
		{"lvl": 10, "key": "deflect", "name": "Klingenwind", "desc": "Der Schnitt wirft Geschosse zurück"},
		{"lvl": 20, "key": "", "name": "Kreuzschnitt", "desc": "Zwei gekreuzte Schnitte, x1,5 Schaden"},
		{"lvl": 32, "key": "twin", "name": "Doppelschnitt", "desc": "Ein zweiter Schnitt folgt (40 % Schaden)"},
		{"lvl": 45, "key": "quick", "name": "Schnellziehen", "desc": "30 % kürzerer Cooldown"},
		{"lvl": 60, "key": "", "name": "Himmelsschnitt", "desc": "Riesiger Riss, x3 Schaden"},
		{"lvl": 75, "key": "return", "name": "Rückkehr", "desc": "Der Schnitt fliegt zurück und trifft noch einmal"},
		{"lvl": 88, "key": "breaker", "name": "Panzerschnitt", "desc": "Der Schnitt bricht Blocks"},
		{"lvl": 100, "key": "", "name": "Stille Klinge", "desc": "Lautloser weißer Riss, x5 Schaden"},
	],
	"rasengan": [
		{"lvl": 30, "key": "", "name": "Berstender Strom", "desc": "Die Kugel explodiert am Ende"},
		{"lvl": 55, "key": "", "name": "Großer Mahlstrom", "desc": "x1,5 größer und stärker"},
		{"lvl": 68, "key": "pull", "name": "Sog", "desc": "Zieht Gegner vor der Kugel an"},
		{"lvl": 78, "key": "chain", "name": "Kettenexplosion", "desc": "Explodiert zweimal, das zweite Mal größer"},
		{"lvl": 90, "key": "twin", "name": "Zwillingsstrom", "desc": "Zwei Kugeln auf einmal (die zweite 60 % Schaden)"},
		{"lvl": 100, "key": "", "name": "Auge des Sturms", "desc": "Doppelt so groß, x3 Schaden"},
	],
	"haoshoku": [
		{"lvl": 10, "key": "fear", "name": "Einschüchtern", "desc": "Getroffene werden 3 Sekunden langsam"},
		{"lvl": 25, "key": "ward", "name": "Unantastbar", "desc": "Danach 1 Sekunde unverwundbar"},
		{"lvl": 40, "key": "breaker", "name": "Willensbrecher", "desc": "Blocks sind 3 Sekunden gebrochen"},
		{"lvl": 55, "key": "echo", "name": "Nachbeben", "desc": "Eine zweite Welle folgt (halb so stark)"},
		{"lvl": 70, "key": "drain", "name": "Kampfgeist", "desc": "Jeder Getroffene gibt Energie und Overdrive"},
		{"lvl": 85, "key": "heal", "name": "Zuversicht", "desc": "Jeder Getroffene heilt 1 % HP (bis 10 %)"},
		{"lvl": 100, "key": "", "name": "Lihins Wille", "desc": "Schaltet auch Gegner auf deinem Level sofort aus, außer Bossen"},
	],
	"clones": [
		{"lvl": 90, "key": "burst", "name": "Explosive Klone", "desc": "Besiegte Klone explodieren"},
	],
	"super_saiyan": [
		{"lvl": 10, "key": "armor", "name": "Goldene Haut", "desc": "Verwandelt 15 % weniger Schaden"},
		{"lvl": 25, "key": "", "name": "Zenit", "desc": "+100 % Schaden, schneller"},
		{"lvl": 35, "key": "aura", "name": "Brennende Aura", "desc": "Die Aura verletzt nahe Gegner"},
		{"lvl": 48, "key": "frenzy", "name": "Kampfrausch", "desc": "Jeder besiegte Gegner verlängert die Verwandlung"},
		{"lvl": 60, "key": "", "name": "Korona", "desc": "+180 % Schaden, läuft schneller ab"},
		{"lvl": 75, "key": "calm", "name": "Ruhige Kraft", "desc": "Morgenrot und Zenit halten gut 40 % länger"},
		{"lvl": 88, "key": "rage", "name": "Zorn", "desc": "Verwandelt unter 30 % HP: +50 % Schaden"},
		{"lvl": 100, "key": "", "name": "Finsternis", "desc": "+260 % Schaden"},
	],
}


## Level at which perk `key` of a discipline unlocks (-1 = no such perk).
static func perk_level(id: String, key: String) -> int:
	for p: Dictionary in PERKS.get(id, []):
		if p.key == key:
			return p.lvl
	return -1


## Everything discipline `id` unlocks, sorted by level: [{lvl, name, desc}].
## `can_fly`: false keeps flying out of the texts of other masteries.
static func unlocks(id: String, can_fly := false) -> Array:
	var out: Array = PERKS.get(id, []).duplicate()
	for u: Dictionary in SkillData.UPGRADES:
		if u.get("prof", {}).has(id):
			out.append({"lvl": int(u.prof[id]), "name": u.name, "desc": "Im Skillbaum lernbar"})
	for skill: String in SkillData.SKILLS:
		var s: Dictionary = SkillData.SKILLS[skill]
		if s.get("unlock", {}).has(id):
			out.append({"lvl": int(s.unlock[id]), "name": s.name, "desc": "Neuer Skill, sofort einsetzbar"})
	if id == "clones":
		for a: Array in CLONE_ABILITIES:
			if int(a[0]) > 0:
				out.append({"lvl": int(a[0]), "name": "Klone können", "desc": clone_ability_text(a, can_fly)})
	out.sort_custom(func(a, b) -> bool: return a.lvl < b.lvl)
	return out


# ---------------------------------------------------------------------------
# Proficiency (Meisterung): grows by USING things, never capped.
# ---------------------------------------------------------------------------

## Damage bonus per proficiency level (unbounded).
const PROF_DAMAGE_PER_LEVEL := 0.01
## All masteries are stretched to level 100 (PERKS above lists what they
## unlock on the way; after that they go on forever). The growth formulas
## below count in STEPS of 5 levels: "+4 % per step" = +0.8 % per level.
const LEVELS_PER_STEP := 5.0
## Proficiency XP per action, before PROF_XP_GAIN (applies to every mastery,
## see GameState.add_prof).
const PROF_XP_GAIN := 1.3
const PROF_XP_HIT := 1        # every melee hit that lands
const PROF_XP_SKILL := 3      # every skill use


## Proficiency XP needed to go from level L to L+1.
## Level 100 takes 11100 XP in total.
static func prof_xp_for(level: int) -> int:
	return 12 + 2 * level


## Total proficiency XP needed to reach level L from zero.
static func prof_xp_total(level: int) -> int:
	return level * (level + 11)


## Level reached with `xp` total proficiency XP (inverse of prof_xp_total).
static func prof_level_at(xp: int) -> int:
	var lvl := maxi(0, int((sqrt(121.0 + 4.0 * maxi(xp, 0)) - 11.0) * 0.5))
	while prof_xp_total(lvl + 1) <= xp:
		lvl += 1
	while lvl > 0 and prof_xp_total(lvl) > xp:
		lvl -= 1
	return lvl


## Saves from before the stretch (version 1: 12 + 6L XP per level). An old
## level becomes five new ones, so all numbers stay the same and everything
## unlocked stays unlocked (no unlock moved up by more than x5).
static func prof_xp_from_v1(xp: int) -> int:
	var old := 0
	while xp >= 12 + 6 * old:
		xp -= 12 + 6 * old
		old += 1
	var exact := LEVELS_PER_STEP * (old + float(xp) / (12 + 6 * old))
	var lvl := int(exact)
	return prof_xp_total(lvl) + int((exact - lvl) * prof_xp_for(lvl))


## Mastery level in growth steps (see LEVELS_PER_STEP).
static func steps(lvl: int) -> float:
	return lvl / LEVELS_PER_STEP


# --- Wille der Wacht: everything grows with its mastery level L (never capped) ---
static func haki_radius(lvl: int) -> float:
	return 150.0 + 28.0 * steps(lvl)


static func haki_stun(lvl: int, boss: bool) -> float:
	return minf(0.3 + 0.03 * steps(lvl), 2.0) if boss else 0.6 + 0.1 * steps(lvl)


## Wille decides by level: edge = (player level + haki bonus) - enemy level
## (EnemyData.enemy_level).
##   edge >= HAKI_FAR          knocked out at once
##   HAKI_NEAR .. HAKI_FAR     stunned, knock-out chance rises linearly 0..100 %
##   -HAKI_NEAR .. HAKI_NEAR   "my range": fully stunned
##   -HAKI_FAR .. -HAKI_NEAR   stun and push fade linearly to nothing
##   edge <= -HAKI_FAR         no effect
const HAKI_NEAR := 5.0
const HAKI_FAR := 30.0
## Player levels that one mastery level is worth. At mastery 100 this equals
## HAKI_FAR: enemies of the player's own level are knocked out at once.
const HAKI_LEVEL_WORTH := 0.3


static func haki_bonus(lvl: int) -> float:
	return HAKI_LEVEL_WORTH * lvl


static func haki_edge(player_level: int, lvl: int, enemy_level: int) -> float:
	return player_level + haki_bonus(lvl) - enemy_level


## Chance to knock the enemy out at once.
static func haki_ko_chance(edge: float) -> float:
	return clampf((edge - HAKI_NEAR) / (HAKI_FAR - HAKI_NEAR), 0.0, 1.0)


## Strength of stun and push (1 = full, 0 = the enemy doesn't care).
static func haki_grip(edge: float) -> float:
	return clampf((edge + HAKI_FAR) / (HAKI_FAR - HAKI_NEAR), 0.0, 1.0)


# --- Sprung & Flug: mastered by jumping ---
## Discipline that is not a style or a skill. Flying stays a secret until it
## is unlocked: `secret_name` is shown until then (Marcel: no spoilers).
const EXTRA_DISCIPLINES := {
	"flight": {"name": "Sprung & Flug", "secret_name": "Sprung", "color": Color(0.6, 0.9, 1.0)},
	"energy_mastery": {"name": "Energieniveau", "color": Color(1.0, 0.85, 0.3)},
	"super_saiyan": {"name": "Sonnenform", "color": Color(1.0, 0.9, 0.35)},
}
const FLIGHT_XP_JUMP := 1
const FLIGHT_XP_AIR_JUMP := 2
## Extra air jumps from mastery, and the level that unlocks flying.
const FLIGHT_AIR_JUMP_LEVELS := [10, 25, 70]
const FLIGHT_LEVEL := 40


## Jump strength multiplier: +4 % per step, capped at x2 (the camera
## must still keep up; past the cap flying takes over).
static func flight_jump_mult(lvl: int) -> float:
	return minf(1.0 + 0.04 * steps(lvl), 2.0)


static func flight_air_jumps(lvl: int) -> int:
	var n := 0
	for l: int in FLIGHT_AIR_JUMP_LEVELS:
		if lvl >= l:
			n += 1
	return n


## Climb speed while flying (px/s); grows forever with mastery.
static func flight_speed(lvl: int) -> float:
	return 220.0 + 12.0 * steps(maxi(0, lvl - FLIGHT_LEVEL))


## Schwertkampf: swings get faster with mastery, +5 % per step up to x2
## (replaces the old tree node "Flinke Klinge", which gave up to +75 %).
static func sword_speed_bonus(lvl: int) -> float:
	return minf(0.05 * steps(lvl), 1.0)


## Faustkampf: reach of punches grows with mastery (the fist flies on a chain).
static func fist_reach(lvl: int) -> float:
	return minf(1.0 + 0.035 * steps(lvl), 2.5)


# --- Sonnenlanze: mastery level L (never capped) ---
## Gleißende Lanze (x1.5 damage), Zenitlanze (x10) and Urlicht
## (x20) unlock by mastery.
const KAME_SUPER_LEVEL := 20
const KAME_10X_LEVEL := 60
const KAME_GOD_LEVEL := 100
const KAME_TIER_NAMES := ["Sonnenlanze", "Gleißende Lanze", "Zenitlanze", "Urlicht"]
const KAME_TIER_DAMAGE := [1.0, 1.5, 10.0, 20.0]
## Shortest beam per tier (px); it grows with the charge from there, no cap.
const KAME_MIN_LENGTH := [900.0, 1000.0, 1200.0, 1400.0]
## Beam length gained per point of charge power above 1.
const KAME_LENGTH_PER_POWER := 300.0


static func kame_tier(lvl: int) -> int:
	if lvl >= KAME_GOD_LEVEL:
		return 3
	if lvl >= KAME_10X_LEVEL:
		return 2
	if lvl >= KAME_SUPER_LEVEL:
		return 1
	return 0


## Charge speed multiplier: +4 % per step, no limit.
static func kame_charge_rate(lvl: int) -> float:
	return 1.0 + 0.04 * steps(lvl)


## Energy cost multiplier: -3 % of the current cost per step (never 0).
static func kame_cost_mult(lvl: int) -> float:
	return pow(0.97, steps(lvl))


## Beam (color, core) per tier: gold, brighter gold, white-hot, first light.
static func kame_colors(tier: int) -> Array:
	match tier:
		1:
			return [Color(1.0, 0.68, 0.2), Color(1.0, 1.0, 0.88)]
		2:
			return [Color(1.0, 0.86, 0.5), Color(1.0, 1.0, 1.0)]
		3:
			return [Color(1.0, 0.7, 0.78), Color(1.0, 1.0, 1.0)]
	return [Color(1.0, 0.78, 0.28), Color(1.0, 0.98, 0.85)]


static func kame_length(tier: int, power: float) -> float:
	return KAME_MIN_LENGTH[tier] + KAME_LENGTH_PER_POWER * maxf(power - 1.0, 0.0)


## Beam thickness (hitbox): grows with the charge, no limit.
static func kame_thickness(power: float) -> float:
	return 30.0 + 45.0 * sqrt(power)


## Radius of the charge ball: no limit either, always a bit slimmer than the
## beam it turns into.
static func kame_ball_radius(power: float) -> float:
	return 4.0 + 22.0 * sqrt(power)


# --- Leerenschnitt: mastery level L (never capped) ---
## The crescent grows with mastery (size up to GETSUGA_MAX_SIZE, range
## without limit). Stronger forms unlock like the Sonnenlanze's.
const GETSUGA_CROSS_LEVEL := 20
const GETSUGA_FINAL_LEVEL := 60
const GETSUGA_MUGETSU_LEVEL := 100
const GETSUGA_TIER_NAMES := ["Leerenschnitt", "Kreuzschnitt", "Himmelsschnitt", "Stille Klinge"]
const GETSUGA_TIER_DAMAGE := [1.0, 1.5, 3.0, 5.0]
const GETSUGA_TIER_SIZE := [1.0, 1.15, 1.35, 1.6]
## Crescent height (px, half) and flight time at mastery 0.
const GETSUGA_BASE_HALF_HEIGHT := 60.0
const GETSUGA_BASE_LIFE := 1.1
const GETSUGA_SPEED := 820.0
const GETSUGA_MAX_SIZE := 3.0
## Schwarzglut: the crescent turns ember orange and is stronger, bigger, longer.
const GETSUGA_BANKAI := {"damage": 1.6, "size": 1.4, "range": 1.5}


static func getsuga_tier(lvl: int) -> int:
	if lvl >= GETSUGA_MUGETSU_LEVEL:
		return 3
	if lvl >= GETSUGA_FINAL_LEVEL:
		return 2
	if lvl >= GETSUGA_CROSS_LEVEL:
		return 1
	return 0


## Size multiplier from mastery: +4 % per step (capped so it stays readable).
static func getsuga_size(lvl: int) -> float:
	return minf(1.0 + 0.04 * steps(lvl), GETSUGA_MAX_SIZE)


## Range multiplier from mastery: +5 % per step, no limit.
static func getsuga_range(lvl: int) -> float:
	return 1.0 + 0.05 * steps(lvl)


## Rift (rim, inside) colors per tier, and the Schwarzglut embers.
static func getsuga_colors(tier: int, bankai: bool) -> Array:
	if bankai:
		return [Color(1.0, 0.45, 0.12), Color(0.16, 0.1, 0.1)]
	match tier:
		1:
			return [Color(0.72, 0.45, 1.0), Color(0.1, 0.03, 0.2)]
		2:
			return [Color(0.85, 0.55, 1.0), Color(0.08, 0.02, 0.18)]
		3:
			return [Color(0.55, 0.55, 0.7), Color(1.0, 1.0, 1.0)]
	return [Color(0.62, 0.42, 1.0), Color(0.12, 0.05, 0.25)]


# --- Sonnenform: own mastery level L (never capped), trained in the mode ---
## Energieniveau needed to learn the evolution.
const SSJ_UNLOCK_LEVEL := 45
## Mastery levels that unlock Zenit, Korona and Finsternis.
const SSJ_STAGE_LEVELS := [0, 25, 60, 100]
## Per stage: name, stat bonus while active, how fast the timer runs down
## (Korona burns out fast), number of light rings and aura size.
const SSJ_STAGES := [
	{"name": "SONNENFORM: MORGENROT", "short": "Morgenrot", "stats": {"damage_mult": 0.5}, "drain": 1.0, "rings": 1, "aura": 1.0},
	{"name": "SONNENFORM: ZENIT", "short": "Zenit", "stats": {"damage_mult": 1.0, "move_speed_mult": 0.1, "attack_speed": 0.15},
	 "drain": 1.5, "rings": 2, "aura": 1.15},
	{"name": "SONNENFORM: KORONA", "short": "Korona", "stats": {"damage_mult": 1.8, "move_speed_mult": 0.2, "attack_speed": 0.3},
	 "drain": 2.5, "rings": 3, "aura": 1.3},
	{"name": "SONNENFORM: FINSTERNIS", "short": "Finsternis", "stats": {"damage_mult": 2.6, "move_speed_mult": 0.3, "attack_speed": 0.4},
	 "drain": 3.0, "rings": 4, "aura": 1.45},
]
## Base time in the mode (s) and seconds added per mastery step (no cap).
const SSJ_BASE_DURATION := 12.0
const SSJ_DURATION_PER_STEP := 1.0
## Mastery XP: per transformation, and per second in the mode x stage.
const SSJ_XP_TRANSFORM := 2
const SSJ_XP_PER_SEC := 1.0
## Holding U while untransformed charges up: one stage per this many seconds.
const SSJ_CHARGE_PER_STAGE := 0.8
## Transformation (scream) time: from normal and per stage step.
const SSJ_POWERUP_TIME := 0.9
const SSJ_STEP_TIME := 0.55


## Highest stage (1-4) unlocked at mastery `lvl`.
static func ssj_max_stage(lvl: int) -> int:
	var n := 0
	for l: int in SSJ_STAGE_LEVELS:
		if lvl >= l:
			n += 1
	return n


static func ssj_duration(lvl: int) -> float:
	return SSJ_BASE_DURATION + SSJ_DURATION_PER_STEP * steps(lvl)


## Aura size from mastery: +4 % per step, capped so it stays readable.
static func ssj_aura_scale(lvl: int) -> float:
	return minf(1.0 + 0.04 * steps(lvl), 1.6)


## Lightning sparks: how many per second-ish and how big, from mastery.
static func ssj_spark_rate(lvl: int) -> float:
	return minf(3.0 + 0.5 * steps(lvl), 14.0)


static func ssj_spark_size(lvl: int) -> float:
	return minf(1.0 + 0.05 * steps(lvl), 2.2)


## One-line summary of what a discipline's mastery does at level `lvl`.
# --- Schattenwacht: everything grows with the clone mastery L ---
## Clones are real copies of the player (player.tscn driven by clone_brain.gd)
## with the player's build and masteries. Mastery decides how many come, how
## strong they are, what they can do and how clever they fight. At
## CLONE_COPY_LEVEL they are exact copies (100 % HP and damage, everything).
const CLONE_COPY_LEVEL := 100
## Hard cap on clones at once (each one is a full fighter; phones).
const CLONE_MAX := 8
## Clone mastery XP per clone hit, shared by the squad (plus PROF_XP_SKILL
## per summon), given on this share of the hits. Their beams and balls hit
## many times per second: with XP on every hit the clone mastery outran all
## others and eight full copies were there by stage 15.
const CLONE_XP_HIT := 1
const CLONE_XP_SHARE := 0.35
## What clones can do, by mastery level (level, key, text for the menu).
const CLONE_ABILITIES := [
	[0, "basic", "laufen, einzelne Hiebe"],
	[10, "jump", "springen, Doppelsprung"],
	[20, "combo", "volle Kombo"],
	[30, "dash", "ausweichen (Dash)"],
	[40, "skill1", "1 Skill"],
	[50, "skill2", "2 Skills"],
	[60, "skill3", "3 Skills"],
	[70, "skills", "alle Skills"],
	[80, "fusion", "Fusionskerne"],   # and flying, see clone_ability_text
	[100, "evolution", "Evolution (U): exakte Kopie"],
]


## One clone at level 0, one more every ten levels.
static func clone_count(lvl: int) -> int:
	return mini(1 + lvl / 10, CLONE_MAX)


## Share of the player's max HP and damage: 25 % -> 100 % at CLONE_COPY_LEVEL.
static func clone_power(lvl: int) -> float:
	return clampf(0.25 + 0.75 * float(lvl) / CLONE_COPY_LEVEL, 0.25, 1.0)


## 0 = dumb, 1 = as smart as they get (reaction, dodging, target choice).
static func clone_smarts(lvl: int) -> float:
	return clampf(float(lvl) / CLONE_COPY_LEVEL, 0.0, 1.0)


static func clone_can(lvl: int, ability: String) -> bool:
	for a: Array in CLONE_ABILITIES:
		if a[1] == ability:
			return lvl >= int(a[0])
	return false


## How many of the player's skills a clone may use (in key order).
static func clone_skill_slots(lvl: int) -> int:
	if lvl >= 70:
		return 99
	if lvl >= 40:
		return 1 + (lvl - 40) / 10
	return 0


## Menu text of a clone ability. Clones also learn to fly with the fusion
## cores, but that is only mentioned once the player can fly.
static func clone_ability_text(a: Array, can_fly: bool) -> String:
	return Lang.t(a[2]) + (Lang.t(", Fliegen") if can_fly and a[1] == "fusion" else "")


static func _clone_ability_now(lvl: int, can_fly: bool) -> String:
	var txt := ""
	for a: Array in CLONE_ABILITIES:
		if lvl >= int(a[0]):
			txt = clone_ability_text(a, can_fly)
	return txt


## `can_fly`: the player has unlocked flying (else the text keeps it secret).
static func prof_effect(id: String, lvl: int, can_fly := false) -> String:
	match id:
		"fist":
			return Lang.t("Schlagschaden · Reichweite +%d %%") % int(round((fist_reach(lvl) - 1.0) * 100.0))
		"sword":
			return Lang.t("Schnittschaden (Blutung) · Angriffstempo +%d %%") % int(round(sword_speed_bonus(lvl) * 100.0))
		"clones":
			return (Lang.t("%d Klon · %d %% Leben/Schaden · %s") if clone_count(lvl) == 1 else Lang.t("%d Klone · %d %% Leben/Schaden · %s")) % [clone_count(lvl), int(round(clone_power(lvl) * 100.0)), _clone_ability_now(lvl, can_fly)]
		"haoshoku":
			return Lang.t("Radius %d · Betäubung %.1f s · Willensstärke: dein Level +%d") % [int(haki_radius(lvl)), haki_stun(lvl, false), int(haki_bonus(lvl))]
		"flight":
			var t := Lang.t("Sprung +%d %% · %d Extra-Sprünge") % [int(round((flight_jump_mult(lvl) - 1.0) * 100.0)), flight_air_jumps(lvl)]
			if lvl >= FLIGHT_LEVEL:
				t += Lang.t(" · FLIEGEN, %d px/s") % int(flight_speed(lvl))
			return t
		"getsuga":
			var t := Lang.t("Schnittschaden · Größe +%d %% · Reichweite +%d %%") % [int(round((getsuga_size(lvl) - 1.0) * 100.0)), int(round((getsuga_range(lvl) - 1.0) * 100.0))]
			var gt := getsuga_tier(lvl)
			t += " · " + Lang.t(GETSUGA_TIER_NAMES[gt])
			return t
		"rasengan":
			var t := Lang.t("Tempo +%d %% · Reichweite +%d %% · Größe +%d %%") % [int(round((ras_speed(lvl) - 1.0) * 100.0)), int(round((ras_range(lvl) - 1.0) * 100.0)), int(round((ras_size(lvl) - 1.0) * 100.0))]
			if lvl >= RAS_EXPLODE_LEVEL:
				t += Lang.t(" · Explosion am Ende")
			if ras_tier(lvl) > 0:
				t += " · " + Lang.t(RAS_TIER_NAMES[ras_tier(lvl)])
			return t
		"super_saiyan":
			var t := Lang.t("Dauer %d s · Aura +%d %%") % [int(ssj_duration(lvl)), int(round((ssj_aura_scale(lvl) - 1.0) * 100.0))]
			var st := ssj_max_stage(lvl)
			t += Lang.t(" · bis ") + Lang.t(SSJ_STAGES[st - 1].short)
			return t
		"energy_mastery":
			return Lang.t("Max. Energie +%d · Regeneration +%d %% · Verbrauch -%d %%") % [int(energy_max_bonus(lvl)), int(round(energy_regen_bonus(lvl) * 100.0)), int(round((1.0 - energy_cost_mult(lvl)) * 100.0))]
		"kamehameha":
			var t := Lang.t("Energieschaden · Laden +%d %% schneller · Verbrauch -%d %%") % [int(round((kame_charge_rate(lvl) - 1.0) * 100.0)), int(round((1.0 - kame_cost_mult(lvl)) * 100.0))]
			var tier := kame_tier(lvl)
			t += " · " + Lang.t(KAME_TIER_NAMES[tier])
			return t
	return ""


## `lvl`: current mastery level, for names that would spoil a later unlock.
static func discipline_name(id: String, lvl := 0) -> String:
	if SkillData.STYLES.has(id):
		return Lang.t(SkillData.STYLES[id].name)
	if EXTRA_DISCIPLINES.has(id):
		var d: Dictionary = EXTRA_DISCIPLINES[id]
		if id == "flight" and lvl < FLIGHT_LEVEL:
			return Lang.t(d.secret_name)
		return Lang.t(d.name)
	if SkillData.SKILLS.has(id):
		return Lang.t(SkillData.SKILLS[id].name)
	return id


# --- Mahlstrom: mastery level L (never capped) ---
## Ball at mastery 0: speed (px/s), range (px), hitbox radius (px), tick (s).
const RAS_SPEED := 420.0
const RAS_RANGE := 380.0
const RAS_RADIUS := 24.0
const RAS_TICK := 0.1
## Mastery level that unlocks the explosion at the end of the flight.
const RAS_EXPLODE_LEVEL := 30
## Großer Mahlstrom: bigger and stronger (like the Sonnenlanze / Leerenschnitt tiers).
const RAS_ODAMA_LEVEL := 55
const RAS_CHO_LEVEL := 100
const RAS_TIER_NAMES := ["Mahlstrom", "Großer Mahlstrom", "Auge des Sturms"]
const RAS_TIER_DAMAGE := [1.0, 1.5, 3.0]
const RAS_TIER_SIZE := [1.0, 1.5, 2.0]
const RAS_COLOR := Color(0.25, 0.85, 0.7)


## Flight speed multiplier: +4 % per step, up to x2.5.
static func ras_speed(lvl: int) -> float:
	return minf(1.0 + 0.04 * steps(lvl), 2.5)


## Range multiplier: +6 % per step, no limit.
static func ras_range(lvl: int) -> float:
	return 1.0 + 0.06 * steps(lvl)


## Size multiplier: +4 % per step, up to x2.5 (times the Großer Mahlstrom size).
static func ras_size(lvl: int) -> float:
	return minf(1.0 + 0.04 * steps(lvl), 2.5)


static func ras_tier(lvl: int) -> int:
	if lvl >= RAS_CHO_LEVEL:
		return 2
	return 1 if lvl >= RAS_ODAMA_LEVEL else 0


# --- Energieniveau: mastery trained by spending energy ---
## Energy that has to be spent for one point of mastery XP.
const ENERGY_PER_XP := 10.0


## +10 max energy per step (no limit).
static func energy_max_bonus(lvl: int) -> float:
	return 10.0 * steps(lvl)


## Energy regeneration: +10 % of the base value per step (no limit).
static func energy_regen_bonus(lvl: int) -> float:
	return 0.1 * steps(lvl)


## Energy cost multiplier: -2 % of the current cost per step (never 0).
static func energy_cost_mult(lvl: int) -> float:
	return pow(0.98, steps(lvl))
