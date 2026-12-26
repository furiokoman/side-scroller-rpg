class_name BossData
## Every stage has its own boss (stages 1-25; the endless stages after
## that replay the five of stages 21-25, stronger).
##
## A boss fights over several life bars ("bars"). What a new bar changes is
## different for every boss: new moves, another body, a rule ("mods"), help
## for the players, ... so no two fights follow the same scheme.
##
## Boss keys
##   name, title, line   shown in the intro banner (story text)
##   win                 optional: replaces the chapter's victory line
##   body                how it is drawn (boss_art.gd)
##   look                colors / parts for the "rig" body
##   size, speed, hp     hurtbox, walk speed, total HP factor (all bars)
##   damage              optional damage factor (the very first boss is gentler)
##   fly, hover          floats `hover` px above the ground
##   profile             [cut, blunt, bleeds, energy] damage multipliers
##   elements            {"fire": 1.2, ...}
##   brain               how it plays:
##                         range  [min, max] distance it likes to keep
##                         idle   pause between attacks (1 = normal)
##                         dodge  chance to evade a swing / a charged beam
##                         combo  chance to chain the next attack at once
##                         lead   seconds it aims ahead of a running target
##                         evade  "hop" (jump back), "blink" (teleport),
##                                "dash" (through the player)
##   bars                list of life bars, first to last
##
## Bar keys
##   hp        share of the total HP
##   attacks   move set while this bar lasts (boss.gd explains every move)
##   label, line   banner when the bar starts (not for the first one)
##   speed     tempo of this bar (1 = normal)
##   phase     1-3: how many shots / pillars / ... the shared moves use
##   mods      rules that hold while the bar lasts (explained in boss_core.gd)
##   enter     things that happen once when the bar starts (boss_core.gd)
##   body, size, fly, hover   the boss changes shape for this bar

const BOSSES := [
	# ------------------------------------------------------------ Akt I
	{"id": "vael", "name": "Vael", "title": "Die Klinge der Leere",
	 "line": "„Jeder Wächter trägt am Ende eine Maske.“",
	 "body": "vael", "size": Vector2(70, 150), "speed": 210.0, "hp": 1.15, "damage": 0.7,
	 "profile": [0.85, 1.2, true, 0.9], "elements": {"fire": 0.9},
	 "brain": {"range": [120, 300], "combo": 0.1},
	 "bars": [
		{"hp": 0.55, "attacks": ["dash", "volley", "slam", "cero"]},
		{"hp": 0.45, "label": "DIE KLINGE SINGT", "line": "Vaels Klinge beginnt zu singen!",
		 "attacks": ["dash", "volley", "slam", "cero", "crescent", "triple_dash"], "speed": 1.2, "phase": 2},
	 ]},
	{"id": "korrag", "name": "Korrag", "title": "Admiral der Flut",
	 "line": "„Die Flut nimmt alles. Auch die Tapferen.“",
	 "body": "korrag", "size": Vector2(100, 175), "speed": 160.0, "hp": 1.7,
	 "profile": [1.2, 0.8, true, 1.0], "elements": {"lightning": 1.25, "water": 0.7},
	 "brain": {"range": [140, 420], "idle": 1.1},
	 "bars": [
		{"hp": 0.4, "attacks": ["anchor", "cannon", "slam", "summon"]},
		{"hp": 0.35, "label": "DIE FLUT KOMMT", "line": "Korrag ruft die Flut. Sie rollt immer wieder herein!",
		 "attacks": ["anchor", "cannon", "slam", "tide", "vortex"], "mods": ["flood"], "phase": 2},
		{"hp": 0.25, "label": "OHNE ANKER", "line": "Der Admiral wirft den Anker weg und ballt die Fäuste!",
		 "attacks": ["rush", "quake", "slam", "cleave"], "speed": 1.35, "phase": 3, "form": "fists"},
	 ]},
	{"id": "sarukh", "name": "Sarukh", "title": "Der Sonnenbrecher",
	 "line": "„Ich habe die Sonne zerbrochen. Was ist dagegen eine Wacht?“",
	 "body": "sarukh", "size": Vector2(62, 140), "speed": 270.0, "hp": 1.6,
	 "profile": [1.0, 1.0, true, 0.75], "elements": {"water": 1.1},
	 "brain": {"range": [200, 480], "lead": 0.2, "dodge": 0.15, "evade": "hop"},
	 "bars": [
		{"hp": 0.34, "attacks": ["barrage", "rush", "big_bang"]},
		{"hp": 0.33, "label": "GESTOHLENES LICHT", "line": "Sarukh trinkt die Sonne. Treffer unterbrechen ihn!",
		 "attacks": ["barrage", "rush", "big_bang", "skyfall", "kame"], "phase": 2, "enter": ["fill:0.5"]},
		{"hp": 0.33, "label": "SONNENBRECHER", "line": "Noch einmal greift er nach dem Licht!",
		 "attacks": ["barrage", "rush", "big_bang", "skyfall", "kame", "nova", "triple_dash"],
		 "speed": 1.25, "phase": 3, "enter": ["fill:0.4"]},
	 ]},
	{"id": "ren", "name": "Ren", "title": "Herr der roten Schatten",
	 "line": "„Niemand sieht mich. Man sieht nur meine Schatten.“",
	 "body": "ren", "size": Vector2(48, 140), "speed": 290.0, "hp": 1.5,
	 "profile": [1.2, 0.85, true, 1.0], "elements": {"fire": 0.85, "lightning": 1.15},
	 "brain": {"range": [160, 420], "dodge": 0.25, "evade": "blink", "combo": 0.15},
	 "bars": [
		{"hp": 0.3, "attacks": ["blink", "fireball", "shuriken", "fan"]},
		{"hp": 0.4, "label": "VIELE SCHATTEN", "line": "Ren teilt sich. Solange Schatten leben, kommen neue!",
		 "attacks": ["blink", "fireball", "shuriken", "fan", "afterimages"], "mods": ["clones"], "phase": 2},
		{"hp": 0.3, "label": "DER LETZTE SCHATTEN", "line": "Die Schatten sind fort. Jetzt kämpft Ren selbst!",
		 "attacks": ["blink", "snare", "pillars", "triple_dash", "fan", "shuriken"], "speed": 1.4, "phase": 3,
		 "enter": ["clear"]},
	 ]},
	{"id": "nihil", "name": "Nihil", "title": "Der Leere Kaiser",
	 "line": "„Ich bin das Ende jeder Geschichte.“",
	 "body": "nihil", "size": Vector2(80, 170), "speed": 240.0, "hp": 2.2,
	 "profile": [0.9, 0.9, false, 1.0],
	 "brain": {"range": [220, 520], "lead": 0.15, "dodge": 0.15, "evade": "blink", "combo": 0.15},
	 "bars": [
		{"hp": 0.2, "attacks": ["smite", "volley", "seekers"], "mods": ["ward", "still"],
		 "enter": ["guard:shield!,lancer!"], "hint": "Die Ehrengarde schützt den Kaiser!"},
		{"hp": 0.3, "label": "DER KAISER ERHEBT SICH", "line": "Nihil erhebt sich vom Thron!",
		 "attacks": ["blink", "beam", "big_bang", "pillars", "seekers"], "phase": 2},
		{"hp": 0.3, "label": "ZORN DER LEERE", "line": "Der Riss schreit.",
		 "attacks": ["blink", "beam", "big_bang", "pillars", "skyfall", "pincer", "fan"], "phase": 2, "speed": 1.15},
		{"hp": 0.2, "label": "WAHRE GESTALT", "line": "Nihil zeigt seine wahre Gestalt!",
		 "attacks": ["blink", "beam", "nova", "smite", "pincer", "triple_dash", "big_bang"], "phase": 3, "speed": 1.35},
	 ]},
	# ----------------------------------------------------------- Akt II
	{"id": "maske", "name": "Die Gesprungene Maske", "title": "Was von Vael im Riss blieb",
	 "line": "„Diese Klinge gehorcht mir nicht mehr!“",
	 "body": "mask", "size": Vector2(110, 120), "speed": 250.0, "hp": 1.7, "fly": true, "hover": 46.0,
	 "profile": [0.8, 1.3, false, 1.0], "elements": {"lightning": 1.2},
	 "brain": {"range": [180, 420], "lead": 0.2, "combo": 0.2},
	 "bars": [
		{"hp": 0.4, "attacks": ["dive", "crescent", "seekers", "volley"]},
		{"hp": 0.35, "label": "EIN SPLITTER BRICHT AB", "line": "Die Maske wird kleiner. Und schneller.",
		 "attacks": ["dive", "crescent", "seekers", "smite", "iaido"], "speed": 1.2, "phase": 2,
		 "size": Vector2(88, 96), "enter": ["minions:shard,shard"]},
		{"hp": 0.25, "label": "NUR NOCH EIN AUGE", "line": "Die Leere zerrt an dem, was von Vael blieb!",
		 "attacks": ["dive", "crescent", "nova", "smite", "iaido"], "speed": 1.45, "phase": 3,
		 "size": Vector2(66, 72), "enter": ["minions:shard,shard,shard"]},
	 ]},
	{"id": "gloeckner", "name": "Der Ertrunkene Glöckner", "title": "Er läutet für Korrags Flotte",
	 "line": "„Ich habe geschworen zu schweigen. Die Flut vergisst nichts.“",
	 "body": "rig", "size": Vector2(104, 170), "speed": 150.0, "hp": 1.9,
	 "look": {"bulk": 1.5, "body": Color(0.13, 0.22, 0.24), "trim": Color(0.55, 0.5, 0.3), "skin": Color(0.5, 0.65, 0.62),
		"head": "helmet", "weapon": "bell", "extras": ["drip"]},
	 "profile": [0.8, 1.25, false, 1.1], "elements": {"lightning": 1.35, "water": 0.6, "fire": 0.8},
	 "brain": {"range": [140, 380], "idle": 1.1},
	 "bars": [
		{"hp": 0.4, "attacks": ["toll", "anchor", "slam", "summon"]},
		{"hp": 0.3, "label": "DIE GLOCKE RUFT DIE FLUT", "line": "Mit jedem Schlag steigt das Wasser!",
		 "attacks": ["toll", "anchor", "vortex", "cannon", "summon"], "mods": ["flood"], "phase": 2},
		{"hp": 0.3, "label": "DIE GLOCKE SPRINGT", "line": "Ohne Glocke schlägt der Glöckner blind um sich!",
		 "attacks": ["quake", "rush", "cleave", "slam", "vortex"], "speed": 1.4, "phase": 3, "form": "fists"},
	 ]},
	{"id": "koloss", "name": "Koloss der Namen", "title": "Hüter der Chronik",
	 "line": "„Wie viele Lichter hat der Orden gelöscht, um eines zu hüten?“",
	 "body": "rig", "size": Vector2(130, 190), "speed": 90.0, "hp": 2.0,
	 "look": {"bulk": 1.9, "body": Color(0.55, 0.45, 0.3), "trim": Color(1.0, 0.75, 0.3), "skin": Color(0.4, 0.32, 0.22),
		"head": "block", "weapon": "fists", "extras": ["plates"]},
	 "profile": [0.5, 1.5, false, 1.25], "elements": {"water": 1.4, "lightning": 0.6, "fire": 0.7},
	 "brain": {"range": [120, 380], "idle": 1.3},
	 "bars": [
		{"hp": 0.2, "attacks": ["quake", "slam", "meteor"], "speed": 0.75, "mods": ["armor"]},
		{"hp": 0.2, "label": "ERSTE TAFEL BRICHT", "line": "Ohne Panzer wird der Koloss schneller!",
		 "attacks": ["quake", "slam", "meteor", "cannon"], "speed": 0.9, "mods": ["armor"], "enter": ["stagger:2.0"]},
		{"hp": 0.2, "label": "ZWEITE TAFEL BRICHT", "line": "Namen rieseln aus den Rissen.",
		 "attacks": ["quake", "slam", "cleave", "rain", "dash"], "speed": 1.1, "phase": 2, "enter": ["stagger:1.8"]},
		{"hp": 0.2, "label": "DRITTE TAFEL BRICHT", "line": "Jeder Name war ein Wächter.",
		 "attacks": ["rush", "cleave", "rain", "dash", "quake"], "speed": 1.3, "phase": 2, "enter": ["stagger:1.6"]},
		{"hp": 0.2, "label": "DER KERN LIEGT FREI", "line": "Nur noch Licht und Zorn. Kein Panzer mehr!",
		 "attacks": ["rush", "triple_dash", "nova", "cleave", "rain"], "speed": 1.55, "phase": 3,
		 "size": Vector2(90, 150), "enter": ["stagger:1.4"]},
	 ]},
	{"id": "schatten", "name": "Der Schatten ohne Herr", "title": "Rens verkaufter Schatten",
	 "line": "„Auf der Tafel stand kein fremder Name.“",
	 "body": "shadow", "size": Vector2(60, 150), "speed": 300.0, "hp": 1.35,
	 "profile": [1.0, 0.8, false, 1.2], "elements": {"fire": 1.2, "lightning": 1.15},
	 "brain": {"range": [80, 240], "idle": 0.9, "combo": 0.1},
	 "bars": [
		{"hp": 0.5, "attacks": ["cleave", "pillars", "snare", "afterimages"], "mods": ["submerge"],
		 "hint": "Im Boden ist der Schatten unverwundbar!"},
		{"hp": 0.5, "label": "SCHATTEN ÜBERALL", "line": "Das Licht geht aus. Er taucht nur zum Angriff auf!",
		 "attacks": ["cleave", "pillars", "snare", "afterimages", "smite", "eruption"],
		 "mods": ["submerge", "dark"], "speed": 1.25, "phase": 2},
	 ]},
	{"id": "thron", "name": "Thron der vier Masken", "title": "Nihil sieht nur zu",
	 "line": "„Tausend Jahre. Und noch immer schickt der Orden Kinder.“",
	 "body": "throne", "size": Vector2(150, 190), "speed": 120.0, "hp": 2.2, "fly": true, "hover": 24.0,
	 "profile": [0.9, 1.1, false, 1.0],
	 "brain": {"range": [300, 620], "lead": 0.2, "evade": "blink", "idle": 0.9},
	 "bars": [
		{"hp": 0.25, "attacks": ["crescent", "cero", "smite", "volley"], "form": "sword",
		 "hint": "Maske des Schwertes"},
		{"hp": 0.25, "label": "MASKE DER KRAFT", "line": "Die erste Maske zerspringt. Die zweite öffnet die Augen!",
		 "attacks": ["cannon", "tide", "anchor", "summon", "meteor"], "form": "force", "phase": 2, "enter": ["relocate"]},
		{"hp": 0.25, "label": "MASKE DER ENERGIE", "line": "Die dritte Maske glüht auf!",
		 "attacks": ["barrage", "big_bang", "beam", "nova"], "form": "energy", "phase": 2, "speed": 1.15, "enter": ["relocate"]},
		{"hp": 0.25, "label": "MASKE DER TECHNIK", "line": "Die letzte Maske. Dahinter rührt sich der Kaiser.",
		 "attacks": ["fan", "shuriken", "fireball", "seekers", "snare", "pillars"], "form": "tech", "phase": 3, "speed": 1.3,
		 "enter": ["relocate"]},
	 ],
	 "win": "Der Thron bricht. Dahinter flüstert ein Gesicht: „Endlich.“"},
	# ---------------------------------------------------------- Akt III
	{"id": "gm_vael", "name": "Großmeister Vael", "title": "Meister des Schwertes",
	 "line": "„Keine Maske mehr. Diesmal schlage ich mit Absicht zu.“",
	 "body": "rig", "size": Vector2(60, 150), "speed": 260.0, "hp": 1.9,
	 "look": {"bulk": 1.0, "body": Color(0.92, 0.9, 0.86), "trim": Color(0.85, 0.2, 0.3), "skin": Color(0.93, 0.78, 0.66),
		"head": "hair", "hair": Color(0.85, 0.85, 0.9), "weapon": "katana", "extras": ["sash"]},
	 "profile": [0.9, 1.1, true, 1.0],
	 "brain": {"range": [110, 260], "dodge": 0.3, "evade": "hop", "combo": 0.25, "idle": 0.85},
	 "bars": [
		{"hp": 0.3, "attacks": ["cleave", "dash", "crescent"], "hint": "Erste Lektion"},
		{"hp": 0.4, "label": "ZWEITE LEKTION", "line": "Vael pariert jeden Hieb von vorn. Lücke nach seinem Angriff!",
		 "attacks": ["cleave", "dash", "crescent", "iaido", "counter"], "mods": ["parry"], "phase": 2,
		 "enter": ["heal:0.2"]},
		{"hp": 0.3, "label": "LETZTE LEKTION", "line": "Vael hält nichts mehr zurück!",
		 "attacks": ["cleave", "triple_dash", "crescent", "iaido", "counter"], "mods": ["parry"],
		 "speed": 1.45, "phase": 3, "enter": ["heal:0.2"]},
	 ]},
	{"id": "gm_korrag", "name": "Großmeister Korrag", "title": "Meister der Kraft",
	 "line": "„Kraft heißt: stehen bleiben, wenn die Flut kommt.“",
	 "body": "rig", "size": Vector2(110, 180), "speed": 150.0, "hp": 2.2,
	 "look": {"bulk": 1.7, "body": Color(0.9, 0.9, 0.86), "trim": Color(0.3, 0.55, 0.9), "skin": Color(0.9, 0.72, 0.58),
		"head": "bald", "weapon": "stone", "extras": ["sash", "mustache"]},
	 "profile": [1.0, 0.8, true, 1.0], "elements": {"water": 0.7, "lightning": 1.2},
	 "brain": {"range": [120, 320], "idle": 1.1},
	 "bars": [
		{"hp": 0.55, "attacks": ["quake", "slam", "meteor", "vortex"], "mods": ["armor", "heartbeat"],
		 "hint": "Der Stein schlägt wie ein Herz. Im Takt springen!"},
		{"hp": 0.45, "label": "ÄRMEL HOCH", "line": "Korrag setzt den Stein ab und legt richtig los!",
		 "attacks": ["rush", "quake", "cleave", "tide", "slam", "dash"], "mods": ["heartbeat"],
		 "speed": 1.35, "phase": 3, "form": "fists", "enter": ["stone", "heal:0.15"]},
	 ]},
	{"id": "gm_sarukh", "name": "Großmeister Sarukh", "title": "Meister der Energie",
	 "line": "„Energie leiht man sich nur. Mal sehen, was zurückkommt.“",
	 "body": "rig", "size": Vector2(58, 142), "speed": 280.0, "hp": 1.8, "fly": true, "hover": 30.0,
	 "look": {"bulk": 0.95, "body": Color(0.92, 0.9, 0.84), "trim": Color(1.0, 0.8, 0.25), "skin": Color(0.5, 0.33, 0.23),
		"head": "sun", "weapon": "none", "extras": ["sash", "aura"]},
	 "profile": [1.0, 1.0, true, 0.7], "elements": {"water": 1.15},
	 "brain": {"range": [260, 560], "lead": 0.3, "dodge": 0.25, "evade": "hop", "combo": 0.2},
	 "bars": [
		{"hp": 0.3, "attacks": ["kame", "barrage", "big_bang", "seekers"], "mods": ["sunorbs"],
		 "hint": "Sonnenkugeln heilen ihn. Zerschlagen!"},
		{"hp": 0.4, "label": "MITTAG", "line": "Sarukh leiht der Wacht Energie. Und holt sich mehr zurück!",
		 "attacks": ["kame", "barrage", "big_bang", "seekers", "nova", "skyfall"], "mods": ["sunorbs"],
		 "phase": 2, "enter": ["energy"]},
		{"hp": 0.3, "label": "ZENIT", "line": "Sarukh strahlt wie der Mittag!",
		 "attacks": ["kame", "barrage", "nova", "skyfall", "smite", "big_bang"], "mods": ["sunorbs"],
		 "speed": 1.3, "phase": 3, "enter": ["energy"]},
	 ]},
	{"id": "gm_ren", "name": "Großmeister Ren", "title": "Meister der Technik",
	 "line": "„Technik ist, was bleibt, wenn die Kraft nicht reicht.“",
	 "body": "rig", "size": Vector2(46, 138), "speed": 310.0, "hp": 1.6,
	 "look": {"bulk": 0.85, "body": Color(0.9, 0.9, 0.85), "trim": Color(0.3, 0.75, 0.4), "skin": Color(0.95, 0.85, 0.75),
		"head": "hair", "hair": Color(0.1, 0.1, 0.14), "weapon": "kunai", "extras": ["sash", "scarf"]},
	 "profile": [1.15, 0.9, true, 1.0], "elements": {"lightning": 1.15},
	 "brain": {"range": [160, 440], "dodge": 0.4, "evade": "blink", "combo": 0.3, "idle": 0.8, "lead": 0.2},
	 "bars": [
		{"hp": 0.3, "attacks": ["blink", "fan", "shuriken", "snare"], "mods": ["substitute"],
		 "hint": "Zu viel Schaden auf einmal, und Ren ist weg!"},
		{"hp": 0.35, "label": "LICHTER AUS", "line": "Ren löscht alle Lichter!",
		 "attacks": ["blink", "fan", "shuriken", "snare", "afterimages", "fireball"], "mods": ["substitute", "dark"], "phase": 2},
		{"hp": 0.35, "label": "TAUSEND VERSTECKE", "line": "Ren ist überall zugleich. Nur einer ist echt!",
		 "attacks": ["blink", "fan", "snare", "afterimages", "iaido", "triple_dash"],
		 "mods": ["substitute", "dark", "split:2"], "speed": 1.3, "phase": 3},
	 ]},
	{"id": "kaisermaske", "name": "Die Kaisermaske", "title": "Die Maske der Ersten Wächterin",
	 "line": "„Sie gehört mir. Ich habe tausend Jahre an ihr genagt.“",
	 "body": "nihil", "form": "lihin", "size": Vector2(80, 170), "speed": 250.0, "hp": 2.4,
	 "profile": [0.9, 0.9, false, 1.0],
	 "brain": {"range": [220, 520], "lead": 0.25, "dodge": 0.2, "evade": "blink", "combo": 0.25},
	 "bars": [
		{"hp": 0.3, "attacks": ["beam", "pillars", "big_bang", "blink", "seekers"], "mods": ["falter"],
		 "hint": "Lihin hält die Maske immer wieder fest. Dann zuschlagen!"},
		{"hp": 0.3, "label": "LIHIN WEHRT SICH", "line": "Sie hält länger fest. Die Maske schlägt härter zurück!",
		 "attacks": ["beam", "pillars", "big_bang", "blink", "pincer", "nova", "skyfall"], "mods": ["falter"],
		 "phase": 2, "speed": 1.2},
		{"hp": 0.25, "label": "ZWEI STIMMEN", "line": "„Nicht nachlassen“, bittet eine von ihnen.",
		 "attacks": ["beam", "smite", "blink", "pincer", "nova", "triple_dash", "seekers"], "mods": ["falter"],
		 "phase": 3, "speed": 1.35},
		{"hp": 0.15, "label": "DIE MASKE LÖST SICH", "line": "Lihin ist frei. Die Maske kämpft allein weiter!",
		 "attacks": ["dive", "nova", "seekers", "crescent", "smite"], "phase": 3, "speed": 1.5,
		 "body": "mask", "size": Vector2(80, 90), "fly": true, "hover": 46.0},
	 ]},
	# ----------------------------------------------------------- Akt IV
	{"id": "tausendklinge", "name": "Die Tausendklinge", "title": "Die Leere übt das Schwert",
	 "line": "„… Wächter … Maske … tragen …“",
	 "body": "blades", "size": Vector2(100, 130), "speed": 300.0, "hp": 1.9,
	 "profile": [0.7, 1.35, false, 1.1], "elements": {"lightning": 1.3},
	 "brain": {"range": [140, 380], "combo": 0.35, "idle": 0.8, "lead": 0.2},
	 "bars": [
		{"hp": 0.35, "attacks": ["triple_dash", "crescent", "fan", "shuriken", "cleave"]},
		{"hp": 0.35, "label": "KLINGEN REGNEN", "line": "Das Zerrbild wirft seine Klingen in den Himmel!",
		 "attacks": ["triple_dash", "crescent", "fan", "rain", "iaido", "cleave"], "phase": 2, "speed": 1.15,
		 "enter": ["nova"]},
		{"hp": 0.3, "label": "NUR NOCH SCHNEIDEN", "line": "Es hat verstanden, wie man schneidet. Sonst nichts.",
		 "attacks": ["triple_dash", "crescent", "rain", "iaido", "cleave", "nova"], "phase": 3, "speed": 1.4,
		 "size": Vector2(76, 104), "enter": ["nova"]},
	 ]},
	{"id": "schwarze_flut", "name": "Die Schwarze Flut", "title": "Die Leere übt die Kraft",
	 "line": "„… Flut … nimmt … alles …“",
	 "body": "flood", "size": Vector2(130, 160), "speed": 170.0, "hp": 1.9,
	 "profile": [0.9, 0.7, false, 1.2], "elements": {"lightning": 1.3, "fire": 1.15, "water": 0.4},
	 "brain": {"range": [160, 420], "evade": "blink"},
	 "bars": [
		{"hp": 0.35, "attacks": ["tide", "pillars", "vortex", "slam"], "mods": ["flood", "regen"],
		 "hint": "Die Flut heilt, wenn niemand sie trifft!"},
		{"hp": 0.35, "label": "DIE FLUT FLIESST AUFWÄRTS", "line": "Was unten war, bricht jetzt aus dem Boden!",
		 "attacks": ["eruption", "pillars", "vortex", "pincer", "blink", "smite"], "mods": ["flood", "regen"], "phase": 2},
		{"hp": 0.3, "label": "SPRINGFLUT", "line": "Die Leere probiert eine Admiralsstimme. Es gurgelt nur.",
		 "attacks": ["eruption", "pincer", "vortex", "blink", "smite", "quake", "tide"], "mods": ["flood", "regen"],
		 "phase": 3, "speed": 1.3},
	 ]},
	{"id": "schwarze_sonne", "name": "Die Schwarze Sonne", "title": "Die Leere übt die Energie",
	 "line": "„… Sonne … zerbrochen … was bist …“",
	 "body": "sun", "size": Vector2(120, 120), "speed": 220.0, "hp": 1.8, "fly": true, "hover": 250.0,
	 "profile": [1.0, 1.0, false, 0.6], "elements": {"water": 1.3, "fire": 0.5},
	 "brain": {"range": [150, 520], "lead": 0.3},
	 "bars": [
		{"hp": 0.35, "attacks": ["smite", "rain", "seekers", "barrage"], "mods": ["orbit"],
		 "hint": "Nach jedem Angriff sinkt die Sonne erschöpft herab!"},
		{"hp": 0.35, "label": "SCHATTEN AUS LICHT", "line": "Die schwarze Sonne löscht den Tag!",
		 "attacks": ["smite", "rain", "seekers", "barrage", "kame", "nova"], "mods": ["orbit", "dark"], "phase": 2},
		{"hp": 0.3, "label": "KOLLAPS", "line": "Die Sonne stürzt in sich zusammen und zieht alles an!",
		 "attacks": ["vortex", "nova", "meteor", "seekers", "dive"], "phase": 3, "speed": 1.3,
		 "size": Vector2(84, 84), "hover": 60.0},
	 ]},
	{"id": "vielschatten", "name": "Vielschatten", "title": "Die Leere übt die Technik",
	 "line": "„… siehst … nur … Schatten …“",
	 "body": "rig", "size": Vector2(46, 150), "speed": 320.0, "hp": 1.6,
	 "look": {"bulk": 0.8, "body": Color(0.03, 0.02, 0.06), "trim": Color(0.6, 0.35, 0.95), "skin": Color(0.03, 0.02, 0.06),
		"head": "blank", "weapon": "claws", "extras": ["wisps"]},
	 "profile": [1.2, 0.85, false, 1.0], "elements": {"fire": 1.2},
	 "brain": {"range": [140, 400], "dodge": 0.35, "evade": "blink", "combo": 0.3, "idle": 0.8},
	 "bars": [
		{"hp": 0.3, "attacks": ["blink", "fan", "afterimages", "triple_dash"]},
		{"hp": 0.35, "label": "ZWEI SCHATTEN ZU VIEL", "line": "Körper ohne Schatten, Schatten ohne Körper!",
		 "attacks": ["blink", "fan", "afterimages", "triple_dash", "snare", "shuriken"], "mods": ["split:2"], "phase": 2},
		{"hp": 0.35, "label": "AUS ALLEN SCHATTEN ZUGLEICH", "line": "Nur einer blutet. Den muss die Wacht finden!",
		 "attacks": ["blink", "fan", "afterimages", "triple_dash", "snare", "iaido"], "mods": ["split:4"],
		 "phase": 3, "speed": 1.3},
	 ]},
	{"id": "namenlos", "name": "Das Namenlose", "title": "Die Leere selbst",
	 "line": "„Ich brauche kein Gesicht. Ich nehme mir alle.“",
	 "body": "namenlos", "size": Vector2(80, 170), "speed": 250.0, "hp": 2.6,
	 "profile": [0.9, 0.9, false, 1.0],
	 "brain": {"range": [200, 520], "lead": 0.3, "dodge": 0.25, "evade": "blink", "combo": 0.35, "idle": 0.85},
	 "bars": [
		{"hp": 0.3, "attacks": ["triple_dash", "anchor", "big_bang", "shuriken", "blink", "pillars"], "phase": 2,
		 "hint": "Vier geliehene Hände"},
		{"hp": 0.3, "label": "ES VERSCHLINGT DIE RUINEN", "line": "Trümmer regnen ohne Pause!",
		 "attacks": ["blink", "beam", "pincer", "meteor", "vortex", "crescent", "kame"], "mods": ["debris"], "phase": 2,
		 "speed": 1.15},
		{"hp": 0.25, "label": "NICHTS", "line": "Unter jeder Maske war immer nur: nichts!",
		 "attacks": ["blink", "beam", "nova", "smite", "pincer", "iaido", "seekers", "eruption"],
		 "mods": ["debris", "dark"], "phase": 3, "speed": 1.3},
		{"hp": 0.15, "label": "DAS SIEGEL SCHLIESST SICH", "line": "Durchhalten! Die vier Feuer drücken die Leere zurück!",
		 "attacks": ["nova", "smite", "pincer", "triple_dash", "beam", "eruption", "meteor"],
		 "mods": ["sealing", "debris"], "phase": 3, "speed": 1.55},
	 ]},
	# ------------------------------------------------- Die Ewige Wacht
	{"id": "glutecho", "name": "Das Glutecho", "title": "Aus Lihins Wachfeuer gestiegen",
	 "line": "„Jeder Wächter trägt am Ende …“ Das Echo stockt.",
	 "body": "rig", "size": Vector2(70, 150), "speed": 280.0, "hp": 1.8,
	 "look": {"bulk": 1.1, "body": Color(0.25, 0.08, 0.04), "trim": Color(1.0, 0.55, 0.1), "skin": Color(1.0, 0.75, 0.3),
		"head": "flame", "weapon": "katana", "extras": ["fire"]},
	 "profile": [1.0, 1.0, false, 0.9], "elements": {"water": 1.5, "fire": 0.3},
	 "brain": {"range": [120, 360], "combo": 0.3, "idle": 0.85, "dodge": 0.15},
	 "bars": [
		{"hp": 0.4, "attacks": ["fireball", "embers", "dash", "crescent"], "mods": ["burning"]},
		{"hp": 0.35, "label": "DIE GLUT LODERT AUF", "line": "Wo das Echo läuft, bleibt Feuer stehen!",
		 "attacks": ["fireball", "embers", "triple_dash", "crescent", "meteor"], "mods": ["burning"], "phase": 2,
		 "speed": 1.2, "enter": ["nova"]},
		{"hp": 0.25, "label": "LETZTER FUNKE", "line": "Klein, schnell und wütend!",
		 "attacks": ["triple_dash", "embers", "nova", "dash", "cleave"], "mods": ["burning"], "phase": 3,
		 "speed": 1.6, "size": Vector2(44, 92), "enter": ["nova"]},
	 ]},
	{"id": "nebelkrake", "name": "Der Nebelkrake", "title": "Was die Flut an Land trägt",
	 "line": "„Die Flut nimmt …“ Etwas im Nebel sucht nach dem Rest.",
	 "body": "kraken", "size": Vector2(170, 200), "speed": 0.0, "hp": 2.0,
	 "profile": [1.2, 0.8, true, 1.0], "elements": {"lightning": 1.4, "water": 0.5},
	 "brain": {"range": [0, 2000], "idle": 0.8, "lead": 0.2},
	 "bars": [
		{"hp": 0.35, "attacks": ["eruption", "smite", "cannon", "tide"], "mods": ["still"],
		 "hint": "Der Krake weicht nicht. Seine Arme sind überall!"},
		{"hp": 0.35, "label": "DER KRAKE TAUCHT AB", "line": "Er kommt auf der anderen Seite wieder hoch!",
		 "attacks": ["eruption", "smite", "cannon", "tide", "vortex", "summon"], "mods": ["still", "flood"], "phase": 2,
		 "enter": ["relocate"]},
		{"hp": 0.3, "label": "TINTE", "line": "Schwarze Tinte füllt den Hafen!",
		 "attacks": ["eruption", "smite", "pincer", "vortex", "rain", "seekers"], "mods": ["still", "dark"], "phase": 3,
		 "speed": 1.3, "enter": ["relocate"]},
	 ]},
	{"id": "lichtfresser", "name": "Der Lichtfresser", "title": "Der Fleck in der Sonne",
	 "line": "„Ich habe die Sonne …“ Etwas blinzelt ins Licht.",
	 "body": "moth", "size": Vector2(120, 110), "speed": 300.0, "hp": 1.7, "fly": true, "hover": 110.0,
	 "profile": [1.3, 0.8, true, 0.8], "elements": {"fire": 1.3, "lightning": 1.2},
	 "brain": {"range": [160, 460], "lead": 0.25, "dodge": 0.25, "evade": "hop", "combo": 0.2},
	 "bars": [
		{"hp": 0.35, "attacks": ["dive", "fan", "seekers", "drink"],
		 "hint": "Er frisst Licht, um zu heilen. Treffer holen ihn herunter!"},
		{"hp": 0.35, "label": "ES WIRD DUNKLER", "line": "Der Fleck in der Sonne wächst!",
		 "attacks": ["dive", "fan", "seekers", "drink", "smite", "nova"], "mods": ["dark"], "phase": 2, "speed": 1.15},
		{"hp": 0.3, "label": "HUNGER", "line": "Er frisst jetzt alles, was leuchtet!",
		 "attacks": ["dive", "fan", "drink", "smite", "nova", "skyfall"], "mods": ["dark"], "phase": 3, "speed": 1.35},
	 ]},
	{"id": "spiegel", "name": "Spiegel der Wacht", "title": "Das, was keinen Schatten wirft",
	 "line": "„Niemand sieht …“ Der Spiegel sieht die Wacht an.",
	 "body": "rig", "size": Vector2(44, 130), "speed": 330.0, "hp": 1.8,
	 "look": {"bulk": 0.9, "body": Color(0.65, 0.8, 0.9), "trim": Color(0.95, 1.0, 1.0), "skin": Color(0.8, 0.92, 1.0),
		"head": "hair", "hair": Color(0.9, 0.97, 1.0), "weapon": "katana", "extras": ["glass"]},
	 "profile": [1.0, 1.3, false, 0.9], "elements": {"lightning": 0.8},
	 "brain": {"range": [120, 420], "dodge": 0.45, "evade": "dash", "combo": 0.35, "idle": 0.75, "lead": 0.3},
	 "bars": [
		{"hp": 0.35, "attacks": ["crescent", "rush", "blink", "kame"], "hint": "Er kämpft mit den Künsten der Wacht!"},
		{"hp": 0.35, "label": "DER SPIEGEL LERNT", "line": "Jetzt ahmt er auch die Schattenwacht nach!",
		 "attacks": ["crescent", "rush", "blink", "kame", "nova", "cleave"], "mods": ["split:2"], "phase": 2, "speed": 1.15},
		{"hp": 0.3, "label": "EVOLUTION", "line": "Der Spiegel verwandelt sich. Genau wie die Wacht!",
		 "attacks": ["crescent", "rush", "blink", "kame", "nova", "triple_dash", "iaido"], "phase": 3, "speed": 1.5,
		 "form": "super"},
	 ]},
	{"id": "truemmerkaiser", "name": "Der Trümmerkaiser", "title": "Die Leere erinnert sich",
	 "line": "„Ich bin das Ende jeder …“ „Nein“, sagt die Wacht.",
	 "body": "rubble", "size": Vector2(120, 200), "speed": 170.0, "hp": 2.1,
	 "profile": [0.7, 1.4, false, 1.1], "elements": {"water": 1.2, "lightning": 0.8},
	 "brain": {"range": [200, 520], "lead": 0.25, "evade": "blink", "combo": 0.3},
	 "bars": [
		{"hp": 0.2, "attacks": ["smite", "rain", "seekers"], "mods": ["ward", "still"],
		 "enter": ["guard:golem!,shaman!"], "hint": "Erst die Garde, dann der Thron!"},
		{"hp": 0.3, "label": "DER THRON ZERBRICHT", "line": "Der Kaiser aus Trümmern steht auf!",
		 "attacks": ["quake", "meteor", "rain", "slam", "cleave"], "mods": ["debris"], "phase": 2},
		{"hp": 0.3, "label": "DER MANTEL FÄLLT", "line": "Unter den Steinen ist nur noch Leere.",
		 "attacks": ["blink", "beam", "pillars", "pincer", "meteor", "eruption"], "mods": ["debris"], "phase": 3, "speed": 1.25},
		{"hp": 0.2, "label": "DER KERN", "line": "Ein letzter Rest Erinnerung. Er will nicht gehen!",
		 "attacks": ["nova", "seekers", "smite", "vortex", "dive"], "phase": 3, "speed": 1.5,
		 "body": "sun", "form": "core", "size": Vector2(80, 80), "fly": true, "hover": 60.0},
	 ]},
]

const BRAIN := {"range": [120, 320], "idle": 1.0, "dodge": 0.0, "combo": 0.0, "lead": 0.0, "evade": "hop"}


## Index into BOSSES: stages 1-25 have their own boss; the endless watch
## after that keeps meeting the five of stages 21-25, stronger each time.
static func index(stage: int) -> int:
	var s := maxi(stage, 1)
	if s <= BOSSES.size():
		return s - 1
	return BOSSES.size() - 5 + (s - 1) % 5


static func for_stage(stage: int) -> Dictionary:
	return BOSSES[index(stage)]


static func brain(def: Dictionary) -> Dictionary:
	var b := BRAIN.duplicate()
	b.merge(def.get("brain", {}), true)
	return b
