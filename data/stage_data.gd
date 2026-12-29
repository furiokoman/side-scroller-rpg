class_name StageData
## Everything about a stage that is not an enemy: the five regions, which
## act and region a stage belongs to, its titles and story lines, and its
## layout (the map plus the waves fought in it).
##
## Where the rest lives: story text in StoryData (asked through here), the
## bosses in BossData, the map in MapGen, the enemy types and which of them
## fight in a stage in EnemyData.

## The waves of stage 1, written by hand (all later stages: EnemyData.waves).
## When the player reaches `at` (px), an arena locks around that point and
## the wave spawns. side: "right", "left" or "both" (alternating). `at`
## is set from the map's arenas in layout().
const FIRST_STAGE := {
	"length": 5600.0,
	"waves": [
		{"at": 900.0, "side": "right", "enemies": ["grunt", "grunt", "grunt"]},
		{"at": 1900.0, "side": "both", "enemies": ["grunt", "archer", "grunt", "archer"]},
		{"at": 2900.0, "side": "both", "enemies": ["brute", "grunt", "flyer", "archer"]},
		{"at": 3900.0, "side": "both", "enemies": ["archer", "shield", "brute", "grunt", "flyer", "grunt"]},
	],
	"boss_at": 4900.0,
}


## Story regions (docs/STORY.md), one per stage, cycling every 5 stages.
## Look and favorite enemies per region. The story text of each chapter is
## in data/story_data.gd, the bosses are in data/boss_data.gd.
## Palette index matches parallax_background.gd PALETTES.
const THEMES := [
	{"name": "Ascheheim", "skyline": "roofs",
	 "enemy_tint": Color(0.5, 0.2, 0.3), "favored": ["grunt", "archer", "shaman"],
	 "ground": Color(0.16, 0.12, 0.14), "edge": Color(0.45, 0.32, 0.3), "boss_tint": Color(1, 1, 1),},
	{"name": "Nebelhafen", "skyline": "masts",
	 "enemy_tint": Color(0.3, 0.45, 0.7), "favored": ["brute", "bomber", "shield", "lancer"],
	 "ground": Color(0.1, 0.13, 0.17), "edge": Color(0.35, 0.45, 0.5), "boss_tint": Color(0.6, 0.85, 1.0),},
	{"name": "Sonnenfeste", "skyline": "towers",
	 "enemy_tint": Color(0.7, 0.5, 0.25), "favored": ["charger", "golem", "flyer", "shield"],
	 "ground": Color(0.3, 0.2, 0.12), "edge": Color(0.75, 0.55, 0.3), "boss_tint": Color(1.0, 0.8, 0.45),},
	{"name": "Waldtempel", "skyline": "pines",
	 "enemy_tint": Color(0.25, 0.45, 0.3), "favored": ["assassin", "leaper", "wisp", "archer"],
	 "ground": Color(0.1, 0.14, 0.1), "edge": Color(0.35, 0.5, 0.3), "boss_tint": Color(0.6, 1.0, 0.6),},
	{"name": "Himmelsriss", "skyline": "ruins",
	 "enemy_tint": Color(0.45, 0.3, 0.75), "favored": ["leaper", "wisp", "shaman", "golem", "assassin"],
	 "ground": Color(0.1, 0.08, 0.16), "edge": Color(0.55, 0.4, 0.85), "boss_tint": Color(0.8, 0.6, 1.0),},
]

## The Waldtempel before the rift.
const PROLOGUE_THEME := {"name": "Waldtempel", "skyline": "pines", "enemy_tint": Color(0.25, 0.45, 0.3), "favored": [],
	"ground": PrologueData.GROUND, "edge": PrologueData.EDGE, "boss_tint": Color(1, 1, 1)}

## The prologue is running (GameState.start_prologue): its own map in the
## daylight of the Waldtempel, no waves.
static var prologue := false
## The village is open (GameState.start_village): its own map in Ascheheim.
static var village := false
const VILLAGE_STAGE := 1
const PROLOGUE_STAGE := 4   # whose region and music it borrows

## The daily random stage that is running (ChallengeData.daily), {} = story.
## While it runs, GameState.stage is the story stage it borrows its look from.
static var daily := {}


## No stage at all: the prologue or the village. Nothing is fought for,
## trained or found there.
static func peaceful() -> bool:
	return prologue or village


## A number the rules of the daily stage change. `normal` outside of it.
static func mod(key: String, normal := 1.0) -> float:
	return normal if daily.is_empty() else float(daily.mods.get(key, normal))


## Definition of the boss at the end of the running stage.
static func boss_def(stage: int) -> Dictionary:
	return BossData.for_stage(stage if daily.is_empty() else int(daily.boss))


## Story cycle (1 = stages 1-5, 2 = 6-10, ...). One cycle is one act of
## the story (StoryData).
static func cycle(stage: int) -> int:
	return (maxi(stage, 1) - 1) / THEMES.size() + 1


static func region(stage: int) -> int:
	return (maxi(stage, 1) - 1) % THEMES.size()


## Short form for the HUD and the stage picker: "Akt II · Ascheheim",
## in the endless epilogue "3. Wacht · Ascheheim".
static func stage_title(stage: int) -> String:
	return "%s · %s" % [StoryData.act_short(stage), Lang.t(theme(stage).name)]


## Headline of the chapter card: "Akt II · Die Echos · Ascheheim".
static func chapter_title(stage: int) -> String:
	return "%s · %s" % [StoryData.act_title(stage), Lang.t(theme(stage).name)]


## The story texts live in StoryData; these stay as the one place the game
## asks, so the callers don't care where the text comes from.
static func boss_name(stage: int) -> String:
	return StoryData.boss_name(stage)


static func boss_title(stage: int) -> String:
	return StoryData.boss_title(stage)


static func boss_line(stage: int) -> String:
	return StoryData.boss_line(stage)


## Lines of the chapter card.
static func story_intro(stage: int) -> Array:
	return StoryData.intro(stage)


static func wave_line(stage: int, wave_index: int, total := 0) -> String:
	return StoryData.wave_line(stage, wave_index, total)


## Line under "STAGE N GESCHAFFT".
static func victory_line(stage: int) -> String:
	return StoryData.victory_line(stage)


static func theme(stage: int) -> Dictionary:
	if prologue:
		return PROLOGUE_THEME
	return THEMES[(stage - 1) % THEMES.size()]


## Layout of a stage: the map (MapGen: ground, platforms, arenas, boss
## arena) plus the waves that are fought in its arenas. Same stage = same
## layout.
static func layout(stage: int) -> Dictionary:
	if VersusData.on():
		return VersusMaps.layout(VersusData.running.map)
	if prologue:
		return PrologueData.layout()
	if village:
		return VillageData.layout()
	if not daily.is_empty():
		if not daily.has("layout"):
			daily["layout"] = ChallengeData.daily_layout(daily)
		return daily.layout
	return story_layout(stage)


## ... of the story, whatever is running right now.
static func story_layout(stage: int) -> Dictionary:
	var m: Dictionary = MapGen.build(stage)
	if m.has("waves"):
		return m
	var rng := RandomNumberGenerator.new()
	rng.seed = stage * 7919 + 17
	var waves: Array
	if stage <= 1:
		waves = FIRST_STAGE.waves.duplicate(true)
	else:
		waves = EnemyData.waves(stage, m.arenas.size(), rng)
	for i in waves.size():
		waves[i].at = float(m.arenas[i].x)
	m.waves = waves
	return m
