class_name AchievementData
## All achievements (Errungenschaften) as plain data. They work on every
## platform (scripts/core/achievements.gd) and are passed on to Steam where
## the game runs there (scripts/core/steam_bridge.gd).
##
## To add one, append an entry. No other code needed as long as its condition
## is one of these:
##   {"beat": n}            stage n was cleared
##   {"level": n}           player level
##   {"runs": n}            number of runs
##   {"prof": [id, n]}      a mastery reached level n
##   {"masters": n}         n masteries are at level 100
##   {"skill": id}          an active skill is available
##   {"evo": mode}          an evolution is learned
##   {"evos": n}            n evolutions are learned
##   {"skill_fusions": n}   fusion cores on the fusion buttons
##   {"evo_fusions": 1}     a fused evolution lies on U
##   {"elements": n}        elements learned for the Mahlstrom
##   {"memories": 1}        all Erinnerungssplitter found
##   {"tree": 1}            every crossing of the Skilltree is open
##   {"stat": [key, n]}     a counter (Achievements.add / Achievements.best)
##   {}                     only by hand: Achievements.unlock(id)
##
## id     : the "API Name" in Steamworks. Never change it after the release.
## hidden : name and text stay secret until unlocked (spoilers).
## tools/steam/export_achievements.gd lists everything for Steamworks.
const LIST := [
	# --- Story ---
	{"id": "FIRST_WAVE", "name": "Erste Wacht", "desc": "Besiege deine erste Gruppe", "if": {"stat": ["waves", 1]}},
	{"id": "STAGE_1", "name": "Asche und Glut", "desc": "Schaffe Stage 1", "if": {"beat": 1}},
	{"id": "ACT_1", "name": "Hinter dem Riss", "desc": "Beende den ersten Akt", "if": {"beat": 5}},
	{"id": "ACT_2", "name": "Echos verstummen", "desc": "Beende den zweiten Akt", "hidden": true, "if": {"beat": 10}},
	{"id": "ACT_3", "name": "Das Erbe der Wächterin", "desc": "Beende den dritten Akt", "hidden": true, "if": {"beat": 15}},
	{"id": "ACT_4", "name": "Beim Namen genannt", "desc": "Beende den vierten Akt", "hidden": true, "if": {"beat": 20}},
	{"id": "STAGE_25", "name": "Die Ewige Wacht", "desc": "Schaffe Stage 25", "hidden": true, "if": {"beat": 25}},
	{"id": "STAGE_50", "name": "Ohne Ablösung", "desc": "Schaffe Stage 50", "hidden": true, "if": {"beat": 50}},
	{"id": "ALL_MEMORIES", "name": "Nichts vergessen", "desc": "Finde alle Erinnerungssplitter", "if": {"memories": 1}},
	# --- Fight ---
	{"id": "KILLS_100", "name": "Leere vertreiben", "desc": "Besiege 100 Gegner", "if": {"stat": ["kills", 100]}},
	{"id": "KILLS_1000", "name": "Tausend Schatten", "desc": "Besiege 1000 Gegner", "if": {"stat": ["kills", 1000]}},
	{"id": "KILLS_10000", "name": "Niemand kommt vorbei", "desc": "Besiege 10000 Gegner", "if": {"stat": ["kills", 10000]}},
	{"id": "BOSSES_10", "name": "Maskenbrecher", "desc": "Besiege 10 Bosse", "if": {"stat": ["bosses", 10]}},
	{"id": "BOSSES_50", "name": "Schrecken der Masken", "desc": "Besiege 50 Bosse", "if": {"stat": ["bosses", 50]}},
	{"id": "COMBO_50", "name": "Im Fluss", "desc": "Lande 50 Treffer in Folge", "if": {"stat": ["combo", 50]}},
	{"id": "COMBO_200", "name": "Unaufhaltsam", "desc": "Lande 200 Treffer in Folge", "if": {"stat": ["combo", 200]}},
	{"id": "SECOND_RUN", "name": "Wieder aufgestanden", "desc": "Beginne einen neuen Run", "if": {"runs": 2}},
	{"id": "COOP_BOSS", "name": "Gemeinsam auf Wacht", "desc": "Besiege im Koop einen Boss", "if": {"stat": ["coop_bosses", 1]}},
	# --- Challenges and daily stage (counted in scripts/core/challenges.gd) ---
	{"id": "FLAWLESS_1", "name": "Kein Kratzer", "desc": "Besiege einen Boss, ohne Schaden zu nehmen", "if": {"stat": ["flawless", 1]}},
	{"id": "FLAWLESS_10", "name": "Unantastbar", "desc": "Besiege die Bosse von 10 Stages ohne Schaden", "if": {"stat": ["flawless", 10]}},
	{"id": "STAGE_MASTER", "name": "Nichts ausgelassen", "desc": "Schaffe alle Herausforderungen einer Stage", "if": {"stat": ["full_stages", 1]}},
	{"id": "CHALLENGES_25", "name": "Nie zufrieden", "desc": "Schaffe 25 Herausforderungen", "if": {"stat": ["challenges", 25]}},
	{"id": "DAILY_1", "name": "Tagwache", "desc": "Schaffe eine Tagesstage", "if": {"stat": ["dailies", 1]}},
	{"id": "DAILY_7", "name": "Sieben Tage Wacht", "desc": "Schaffe die Tagesstage an 7 Tagen in Folge", "if": {"stat": ["daily_streak", 7]}},
	# --- Growth ---
	{"id": "LEVEL_10", "name": "Lehrling der Wacht", "desc": "Erreiche Level 10", "if": {"level": 10}},
	{"id": "LEVEL_50", "name": "Hüter der Wacht", "desc": "Erreiche Level 50", "if": {"level": 50}},
	{"id": "LEVEL_100", "name": "Legende von Aurem", "desc": "Erreiche Level 100", "if": {"level": 100}},
	{"id": "TREE_COMPLETE", "name": "Alle Pfade gegangen", "desc": "Öffne jede Kreuzung im Skilltree", "if": {"tree": 1}},
	# --- Skills ---
	{"id": "SKILL_VOID_CUT", "name": "Riss in der Luft", "desc": "Lerne den Leerenschnitt", "if": {"skill": "getsuga"}},
	{"id": "SKILL_SUN_LANCE", "name": "Licht am Horizont", "desc": "Lerne die Sonnenlanze", "if": {"skill": "kamehameha"}},
	{"id": "SKILL_MAELSTROM", "name": "Im Auge des Sturms", "desc": "Lerne den Mahlstrom", "if": {"skill": "rasengan"}},
	{"id": "SKILL_SHADOW_WATCH", "name": "Nie mehr allein", "desc": "Schalte die Schattenwacht frei", "if": {"skill": "clones"}},
	{"id": "SKILL_WARDEN_WILL", "name": "Eiserner Blick", "desc": "Lerne den Willen der Wacht", "if": {"skill": "haoshoku"}},
	{"id": "ELEMENTS_5", "name": "Fünf Elemente", "desc": "Lerne alle Elemente des Mahlstroms", "if": {"elements": 5}},
	{"id": "SKILL_FUSION", "name": "Kernschmelze", "desc": "Fusioniere Skills zu einem Fusionskern", "if": {"skill_fusions": 1}},
	# --- Evolutions ---
	{"id": "EVO_EMBER", "name": "Schwarze Glut", "desc": "Lerne die Schwarzglut", "hidden": true, "if": {"evo": "bankai"}},
	{"id": "EVO_SUN", "name": "Morgenrot", "desc": "Lerne die Sonnenform", "hidden": true, "if": {"evo": "super_saiyan"}},
	{"id": "EVO_ROOT", "name": "Tief verwurzelt", "desc": "Lerne die Wurzelwacht", "hidden": true, "if": {"evo": "sage"}},
	{"id": "EVO_TIDE", "name": "Steigende Flut", "desc": "Lerne die Flutform", "hidden": true, "if": {"evo": "gear"}},
	{"id": "EVO_DUSK", "name": "Zwischen Tag und Nacht", "desc": "Lerne das Zwielicht", "hidden": true, "if": {"evo": "dusk"}},
	{"id": "EVO_FUSION", "name": "Zwei Formen, ein Wille", "desc": "Fusioniere zwei Evolutionen", "hidden": true, "if": {"evo_fusions": 1}},
	# --- Masteries ---
	{"id": "LEARN_TO_FLY", "name": "Kein Boden mehr", "desc": "Lerne zu fliegen", "hidden": true, "if": {"prof": ["flight", MasteryData.FLIGHT_LEVEL]}},
	{"id": "SWORD_50", "name": "Klingenmeister", "desc": "Schwertkampf auf Meisterung 50", "if": {"prof": ["sword", 50]}},
	{"id": "FIST_50", "name": "Eisenfaust", "desc": "Faustkampf auf Meisterung 50", "if": {"prof": ["fist", 50]}},
	{"id": "MASTER_1", "name": "Vollendung", "desc": "Bringe eine Meisterung auf 100", "if": {"masters": 1}},
	{"id": "MASTER_5", "name": "Wächter der fünf Pfade", "desc": "Bringe fünf Meisterungen auf 100", "if": {"masters": 5}},
]


static func find(id: String) -> Dictionary:
	for a: Dictionary in LIST:
		if a.id == id:
			return a
	return {}
