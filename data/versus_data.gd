class_name VersusData
## Versus mode (players against each other): all rules and numbers.
##
## How the pieces fit together:
##   data/versus_maps.gd           the nine maps
##   scripts/versus/versus.gd      autoload "Versus": the room, everyone's setup,
##                                 borrowing GameState for a match
##   scripts/versus/match.gd       one running match: hits, score, the four modes
##   scripts/versus/guard.gd       defence of one fighter: block, parry, Wachten
##   scripts/versus/rival.gd       an opponent the way the skills see an enemy
##   scripts/versus/bot_brain.gd   fills empty places
##   scripts/versus/arena.gd       what the maps do on their own
##
## Nothing here touches the story: damage in a match is a share of the
## opponent's life (HITS), and whatever the player has reached is put back
## after the match (Versus.end).

## The running match, {} = story: {mode, map, powers: {id: percent}, fighters:
## [...], seed}. StageData and MapGen ask for it.
static var running := {}

const MAX_FIGHTERS := 12
## Everybody has this much life.
const LIFE := 1000.0
## Player level and mastery at 100 %.
const LEVEL := 50

## harm: factor for all damage; with many opponents one falls too fast otherwise.
const MODES := {
	"duel": {"name": "Duell", "desc": "Einer gegen einen. Wer zuerst drei Runden gewinnt.", "min": 2, "max": 2,
		"sizes": ["small", "medium"], "harm": 0.42, "color": Color(1.0, 0.55, 0.45)},
	"all": {"name": "Alle gegen alle", "desc": "Fünf Minuten, die meisten Siege zählen.", "min": 3, "max": 12,
		"sizes": ["small", "medium", "large"], "harm": 0.42, "color": Color(1.0, 0.85, 0.35)},
	"fires": {"name": "Wachfeuer", "desc": "Zwei Teams halten fünf Feuer. Jedes gehaltene Feuer bringt Punkte.", "min": 4, "max": 12,
		"sizes": ["medium", "large"], "harm": 0.85, "color": Color(0.55, 0.85, 1.0)},
	"last": {"name": "Letzte Wacht", "desc": "Ein Leben. Der Riss frisst die Karte von außen auf.", "min": 4, "max": 12,
		"sizes": ["medium", "large"], "harm": 0.4, "color": Color(0.75, 0.55, 1.0)},
}

const DUEL_WINS := 3
const DUEL_TIME := 90.0          # then the one with more life wins the round
const ALL_TIME := 300.0
const FIRES_TIME := 480.0
const FIRES_GOAL := 400
const LAST_TIME := 300.0         # the rift has eaten everything
const LAST_CALM := 40.0          # before it starts
const RESPAWN := 3.0
const ROUND_PAUSE := 3.0
const COUNTDOWN := 3.0
## Watchfires: how close, and seconds alone to take one.
const FIRE_REACH := 130.0
const FIRE_SECONDS := 2.5
## Share of life per second outside in Letzte Wacht.
const RIFT_HURT := 0.12

const TEAMS := [
	{"name": "Sonne", "color": Color(1.0, 0.72, 0.25), "sign": "sun"},
	{"name": "Mond", "color": Color(0.45, 0.7, 1.0), "sign": "moon"},
]
## Twelve colors to tell the fighters apart (the first eight as in co-op).
const COLORS := [Color(0.95, 0.55, 0.3), Color(0.35, 0.75, 1.0), Color(0.5, 0.95, 0.4), Color(0.95, 0.4, 0.8),
	Color(0.75, 0.55, 1.0), Color(0.95, 0.95, 0.95), Color(1.0, 0.35, 0.3), Color(0.3, 0.95, 0.9),
	Color(1.0, 0.88, 0.3), Color(0.55, 0.62, 0.35), Color(0.62, 0.45, 0.35), Color(0.45, 0.45, 0.75)]

## Powers the host can set, in percent. 100 = mastery level 100 and the damage
## of HITS. What is needed for the basics (`base`) never goes away completely.
const POWERS := [
	{"id": "getsuga"}, {"id": "kamehameha"}, {"id": "rasengan"}, {"id": "clones"}, {"id": "haoshoku"},
	{"id": "sword", "base": true}, {"id": "fist", "base": true}, {"id": "flight", "base": true, "name": "Sprung & Flug"}, {"id": "energy_mastery", "base": true, "name": "Energieniveau"},
	{"id": "bankai", "of": "getsuga"}, {"id": "super_saiyan", "of": "kamehameha"}, {"id": "sage", "of": "rasengan"}, {"id": "dusk", "of": "clones"}, {"id": "gear", "of": "haoshoku"},
]
const POWER_STEP := 10
const POWER_MAX := 200

## Mastery abilities that have no place between players: chance instead of
## skill, killing at once, or hurting everyone nearby all the time.
const OFF_PERKS := ["execute", "double", "aura", "free_cast", "last", "armament"]

## Clones: how many each fighter has at most, and what they can do (a clone
## mastery of the story). The host can raise both. CLONES_ROOM is the start:
## two that can only do what the very first clone can.
const CLONES_MAX := 4
const CLONE_LEVELS := [["Anfänger", 0], ["Geübt", 50], ["Meister", 100]]
const CLONES_ROOM := {"count": 2, "level": 0}

## What a hit takes at 100 %, as a share of the full life, and at most this much
## from the same attack within CAP_TIME. (A full combo is `melee` in total.)
const HITS := {
	"melee": [0.15, 1.0],
	"getsuga": [0.08, 0.12],
	"ki": [0.012, 0.08],
	"lance": [0.10, 0.40],           # the first hit, x lance_power
	"lance_tick": [0.018, 0.40],
	"mahlstrom": [0.012, 0.15],
	"core": [0.09, 0.20],
	"blast": [0.03, 0.08],
	"sword_wave": [0.012, 0.04],
	"bankai_wave": [0.02, 0.10],
	"air_ball": [0.025, 0.05],
	"shadow": [0.02, 0.10],
	"tide_wave": [0.07, 0.07],
	"dash": [0.02, 0.04],
	"skill": [0.025, 0.08],          # everything else
	"raw": [0.02, 0.06],
	"map": [0.08, 0.16],
}
const CAP_TIME := 1.5
## The Leerenschnitt is smaller than in the story: with twelve players one has to
## see who stands where, and be able to jump over it.
const SLASH_SIZE := 0.55
## Charging makes a Leerenschnitt or Mahlstrom at most this much bigger, and its
## damage (HITS, also the most within CAP_TIME) at most this much stronger.
const CHARGE_SIZE_MAX := 1.5
const CHARGE_POWER_MAX := 2.2
## Skills that can be charged, as numbered in the messages.
const CHARGE_SKILLS := ["kamehameha", "getsuga", "rasengan"]
## Hits that count as the same attack for the cap.
const SAME := {"lance_tick": "lance"}
## Hits of a clone.
const CLONE_PART := 0.2
## Everyone who is transformed.
const FORM_BONUS := 1.2
## Taken from one opponent within CAP_TIME: what goes beyond counts half.
const BURST := 0.4
## Life of a clone as a share of LIFE.
const CLONE_LIFE := 0.06

## Which power a hit belongs to (its percent scales the damage).
const POWER_OF := {"getsuga": "getsuga", "ki": "kamehameha", "lance": "kamehameha", "lance_tick": "kamehameha",
	"mahlstrom": "rasengan", "sword_wave": "sword", "air_ball": "fist", "bankai_wave": "bankai", "shadow": "dusk", "tide_wave": "gear", "dash": "getsuga"}

# --- Defence ---------------------------------------------------------------------
const BLOCK_PART := 0.3              # of the damage that comes through
const POSTURE := 100.0
const POSTURE_PER_LIFE := 260.0      # Haltung per share of life blocked
const POSTURE_REGEN := 28.0
const POSTURE_WAIT := 0.9            # after the last blocked hit
const BROKEN := 1.2                  # wide open when it is empty
const PARRY := 0.2
const PARRY_NET := 0.08              # more for whoever plays over the net
const PARRY_AGAIN := 0.45            # time between two chances
const PARRY_STAGGER := 0.55
const PARRY_ENERGY := 15.0
const GUARD_SPEED := 0.35
const STUN_MAX := 0.6
const STUN_FREE := 1.5
const BREAK_FREE_COST := 50.0

## The five Wachten. `kind`: whose attack it stops without any loss. Colors and
## signs are those of the skills, as on enemies with wards (WardSign).
const WARDS := {
	"blade": {"name": "Klingenwacht", "kind": "getsuga", "color": Color("a67bff"), "desc": "Der Leerenschnitt zersplittert an deinem Block"},
	"mirror": {"name": "Spiegelwacht", "kind": "kamehameha", "color": Color("ffc93d"), "desc": "Dein Block wirft die Sonnenlanze zurück"},
	"root": {"name": "Wurzelstand", "kind": "rasengan", "color": Color("3fdcb5"), "desc": "Der Mahlstrom schiebt dich nicht und löst sich auf"},
	"clear": {"name": "Klarer Blick", "kind": "clones", "color": Color("c3cdf2"), "desc": "Du erkennst Klone, dein Block löst sie auf"},
	"calm": {"name": "Ruhiger Geist", "kind": "haoshoku", "color": Color("4aa6ff"), "desc": "Wille der Wacht betäubt dich nicht, auch ohne Block"},
}
const REFLECT := 0.5                 # of the lance goes back

## What everybody starts with.
const DEFAULT_SETUP := {"style": "sword", "evo": "bankai", "fusion": ["getsuga", "kamehameha"], "wards": ["blade", "mirror"]}


static func on() -> bool:
	return not running.is_empty()


static func mode() -> Dictionary:
	return MODES.get(running.get("mode", ""), {})


static func teams() -> bool:
	return running.get("mode", "") == "fires"


## Percent of a power in the running match.
static func percent(power: String) -> float:
	return float(running.get("powers", {}).get(power, 100))


static func clean_clones(d: Variant) -> Dictionary:
	var out := CLONES_ROOM.duplicate()
	if d is Dictionary:
		out.count = clampi(int(d.get("count", out.count)), 1, CLONES_MAX)
		out.level = clampi(int(d.get("level", out.level)), 0, CLONE_LEVELS.size() - 1)
	return out


static func clone_count() -> int:
	return int(running.get("clones", CLONES_ROOM).count)


## The clone mastery the clones of the running match act on.
static func clone_level() -> int:
	return int(CLONE_LEVELS[int(running.get("clones", CLONES_ROOM).level)][1])


## Factor for the damage of a power: even a weak one is worth using.
static func power_mult(power: String) -> float:
	return 0.3 + 0.7 * percent(power) / 100.0 if power != "" else 1.0


static func power_name(id: String) -> String:
	for p: Dictionary in POWERS:
		if p.id == id and p.has("name"):
			return p.name
	if SkillData.STYLES.has(id):
		return SkillData.STYLES[id].name
	if SkillData.MODES.has(id):
		return SkillData.MODES[id].name
	return SkillData.SKILLS[id].name


static func full_powers() -> Dictionary:
	var out := {}
	for p: Dictionary in POWERS:
		out[p.id] = 100
	return out


## Percentages from a message or a file, only what makes sense.
static func clean_powers(d: Variant) -> Dictionary:
	var out := full_powers()
	if d is Dictionary:
		for id: String in out:
			var v: Variant = d.get(id, 100)
			if v is int or v is float:
				out[id] = clampi(int(v), 0, POWER_MAX)
	return out


## A setup from a message or a file: {style, evo, fusion, wards}, repaired where
## something is unknown or its power is switched off.
static func clean_setup(d: Variant, powers := {}) -> Dictionary:
	var s := DEFAULT_SETUP.duplicate(true)
	if not d is Dictionary:
		d = {}
	if SkillData.STYLES.has(str(d.get("style", ""))):
		s.style = str(d.style)
	var evo := str(d.get("evo", s.evo))
	s.evo = evo if evo in evolutions(powers) else ("" if evolutions(powers).is_empty() else evolutions(powers)[0])
	var parts := []
	var wish: Variant = d.get("fusion", s.fusion)
	for p: Variant in (wish if wish is Array else []):
		if SkillData.FUSION_TRAITS.has(str(p)) and not parts.has(str(p)) and int(powers.get(str(p), 100)) > 0:
			parts.append(str(p))
	parts = parts.slice(0, 2)
	parts.sort()
	s.fusion = parts if parts.size() == 2 else []
	var wards := []
	wish = d.get("wards", s.wards)
	for w: Variant in (wish if wish is Array else []):
		if WARDS.has(str(w)) and not wards.has(str(w)):
			wards.append(str(w))
	for w: String in DEFAULT_SETUP.wards:
		if wards.size() < 2 and not wards.has(w):
			wards.append(w)
	s.wards = wards.slice(0, 2)
	return s


## Evolutions one can choose: neither they nor their skill are switched off.
static func evolutions(powers: Dictionary) -> Array:
	var out := []
	for p: Dictionary in POWERS:
		if p.has("of") and int(powers.get(p.id, 100)) > 0 and int(powers.get(p.of, 100)) > 0:
			out.append(p.id)
	return out


## Maps one can play this mode on.
static func maps_for(mode_id: String) -> Array:
	return VersusMaps.MAPS.keys().filter(func(m: String) -> bool: return VersusMaps.MAPS[m].size in MODES[mode_id].sizes)


## The map size that fits this many players.
static func size_for(count: int) -> String:
	return "small" if count <= 4 else "medium" if count <= 8 else "large"


## The game's proposal: a map of the fitting size.
static func suggest_map(mode_id: String, count: int, not_this := "") -> String:
	var fits := maps_for(mode_id).filter(func(m: String) -> bool: return VersusMaps.MAPS[m].size == size_for(count))
	if fits.is_empty():
		fits = maps_for(mode_id)
	if fits.size() > 1:
		fits.erase(not_this)
	return fits[randi() % fits.size()]


## Changes to a fighter's stats: no luck, the same life for everyone.
static func level_stats(s: Dictionary) -> void:
	s.max_hp = LIFE
	s.damage_mult = 1.0
	for key: String in ["armor", "dodge", "crit_chance", "stun_chance", "multi_hit", "lifesteal"]:
		s[key] = 0.0
	s.knockback_mult = 1.0
	s.cooldown_reduction = minf(s.cooldown_reduction, 0.3)
