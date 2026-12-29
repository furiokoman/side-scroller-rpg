class_name StoryData
## All story text of the game (docs/STORY.md). Text only, no gameplay.
##
## One stage = one chapter. The five regions (StageData.THEMES) repeat every
## five stages; each pass is one act with its own text. After the four
## written acts (stages 1-20) the story goes on forever as "Die Ewige Wacht".
##
## The text never says "du" or "ihr": the heroes are "die Wacht", so the same
## lines work solo and with up to 8 players.
##
## Length limits (nothing wraps on screen): intro lines ~80 characters,
## wave lines ~60, boss "line" ~70, "win" ~62.

const REGIONS := 5

## Chapter keys: intro (lines on the chapter card), waves (in order, the
## last entry is always shown for the last wave before the boss), win (line
## under "STAGE N GESCHAFFT"). The bosses and what they say are in
## data/boss_data.gd.
const ACTS := [
	{"name": "Der Riss der Leere", "chapters": [
		{"intro": ["Neumond über Aurem. Der Himmel reißt auf, und Leere regnet auf Ascheheim.",
			"Wen sie berührt, der verliert sein Gesicht und wird zur Maske.",
			"Vael, der Lehrer der Wacht, trägt eine Maske und hält den ersten Siegelstein."],
		 "waves": ["Masken brechen aus den Hütten!", "Schützen auf den Dächern!",
			"Ein Panzerhüne bricht durch die Scheune!", "Das Dorf brennt. Die Wacht hält!",
			"Hinter diesen Masken waren einmal Nachbarn.", "Die letzte Welle vor Vael!"],
		 "win": "Siegelstein 1/5 zurückerobert. Vael nickt und verschwindet."},
		{"intro": ["Im Nebel liegt eine Flotte ohne Gesichter vor Anker.",
			"Admiral Korrag, die Faust des Ordens, segelt jetzt für die Leere.",
			"Der zweite Siegelstein liegt im Bauch seines Flaggschiffs."],
		 "waves": ["Entermannschaft an Land!", "Bomben aus dem Nebel!",
			"Die Schildwall-Garde rückt vor!", "Der Hafen bebt unter schweren Stiefeln.",
			"Die Hafenglocken läuten von allein.", "Korrags Leibgarde!"],
		 "win": "Siegelstein 2/5 zurückerobert. Der Nebel lichtet sich."},
		{"intro": ["Die Wüstenfestung glüht, doch der Himmel über ihr ist dunkel.",
			"Sarukh, Meister der Energie, trinkt alles Licht. Kein Strahl bleibt übrig.",
			"Der dritte Siegelstein brennt in seiner Faust."],
		 "waves": ["Flatterer aus der Sonne!", "Die Mauern spucken Masken!",
			"Bullen stürmen durch das Tor!", "Hitze und Staub. Weiter!",
			"Der Sand unter den Füßen wird zu Glas.", "Sarukhs Wüstengarde!"],
		 "win": "Siegelstein 3/5 zurückerobert. Die Sonne geht wieder auf."},
		{"intro": ["Im alten Tempel gehorchen die Schatten niemandem mehr, auch nicht der Wacht.",
			"Ren, Meister der Technik, hat seinen Schatten an die Leere verkauft.",
			"Er hütet den vierten Siegelstein. Über den fünften spricht im Orden niemand."],
		 "waves": ["Klingen aus dem Unterholz!", "Pfeile zwischen den Kiefern!",
			"Die Schatten werden mehr!", "Der Tempel erinnert sich an die Wacht.",
			"Irrlichter tanzen über den Übungsplatz.", "Rens Schattenzirkel!"],
		 "win": "Siegelstein 4/5 zurückerobert. Der Weg in den Riss ist frei."},
		{"intro": ["Vier Siegelsteine leuchten. Ihr Licht trägt die Wacht in den Riss hinauf.",
			"Dort wartet Nihil, der Leere Kaiser. Der fünfte Stein steckt in seinem Thron."],
		 "waves": ["Die Leere formt neue Masken!", "Thronwächter treten vor den Riss!",
			"Schatten der vier Herolde!", "Der Riss schreit.",
			"Unter den Ruinen liegt ein Thron.", "Nihils Ehrengarde!"],
		 "win": "Siegelstein 5/5 leuchtet. Doch der Riss schließt sich nicht."},
	]},
	{"name": "Die Echos", "chapters": [
		{"intro": ["Die Siegelsteine haben Sprünge. Der Riss steht wieder offen, weiter als zuvor.",
			"Über Ascheheim schwebt Vaels Maske, riesig und gesprungen, ohne Träger.",
			"Durch den Sprung spricht ihr Lehrer. Den Schnitt, den er lehrte, fängt er ab."],
		 "waves": ["Masken steigen aus der kalten Asche!", "Unter dem Banner kämpfen sie wie ein Orden!",
			"In den Trümmern liegt ein Übungsschwert des Ordens.", "Die Echos kennen jeden Schritt der Wacht.",
			"Vaels Stimme ruft durch den Rauch.", "Die Maske senkt sich auf den Dorfplatz!"],
		 "win": "Vael: „Ich ging, damit es keinen meiner Schüler trifft.“"},
		{"intro": ["Vael ging freiwillig in den Riss. Aber wovor wollte er seine Schüler bewahren?",
			"Korrags Flotte ist zurück. Glocken übertönen den Willen, die Flut jeden Strudel.",
			"Im Logbuch des Admirals fehlt eine Seite: die über das Siegel."],
		 "waves": ["Die toten Decks spucken Masken aus!", "Haken und Bomben aus dem Nebel!",
			"Die Garde hält die Kaimauer!", "Im Wasser treiben Seiten eines Logbuchs.",
			"Die Flut steigt bis an die Dächer.", "Der Glöckner der Flotte steigt aus dem Wasser!"],
		 "win": "Korrag: „Das Siegel hält nicht von selbst. Es wird gefüttert.“"},
		{"intro": ["Das Siegel wird gefüttert. Womit, das steht in der Chronik des Ordens.",
			"Sie liegt in der Sonnenfeste. Ein Koloss aus Namenstafeln bewacht sie.",
			"Über der Wüste flackert die Sonne wie eine Kerze im Wind."],
		 "waves": ["Die Tore der Feste stehen offen. Eine Falle!", "Flatterer verdunkeln die Sonne!",
			"Etwas gräbt sich durch den Sand!", "An den Wänden stehen Namen. Einer pro Generation.",
			"Die Hitze flüstert die Namen nach.", "Die Wand mit den Namen steht auf!"],
		 "win": "Sarukh: „Jede Generation ging ein Wächter in den Stein.“"},
		{"intro": ["Jede Generation ein Wächter, für immer im Stein. So hielt das Siegel tausend Jahre.",
			"Was die Wacht im Tempel lernte, stiehlt ihr dort ein Schatten, Stück für Stück.",
			"Rens verkaufter Schatten hütet die letzte Tafel: wer als Nächstes gehen sollte."],
		 "waves": ["Schatten fallen von den Übungspfählen!", "Wurfmesser aus dem alten Schlafsaal!",
			"Die Schatten tragen vertraute Umrisse.", "Auf der Tafel steht frische Tinte.",
			"Der Tempel hält den Atem an.", "Ein Schatten ohne Herr löst sich vom Boden!"],
		 "win": "Ren: „Als Nächstes stand die junge Wacht auf der Tafel.“"},
		{"intro": ["Vier Meister gingen in den Riss, um ihre Schüler zu retten. So sagt es Vael.",
			"Alle vier fielen und wurden zu Masken. Sie wollten Nihil töten.",
			"Keiner von ihnen hat gefragt, wer Nihil eigentlich ist."],
		 "waves": ["Die Leere wirft alles nach vorn!", "Leerenmagier reißen den Boden auf!",
			"Echos aller vier Meister!", "Der Riss flüstert einen Namen. Rückwärts.",
			"Die Ehrengarde schließt die Reihen.", "Der Kaiser bleibt sitzen. Sein Thron kämpft!"],
		 "win": "Nihils Maske springt. Darunter flüstert ein Gesicht: „Endlich.“"},
	]},
	{"name": "Die Erste Wächterin", "chapters": [
		{"intro": ["Unter Nihils Maske liegt Lihin. Seit tausend Jahren trägt sie die Leere in sich.",
			"Nur wer alle fünf Pfade beherrscht, kann sie ablösen. Vael wusste das.",
			"Die Namen auf der Tafel stehen dort in seiner Handschrift."],
		 "waves": ["Vaels letzte Lektion: Hier zählt nur die Klinge!", "Übungspuppen mit echten Klingen!",
			"Vael sieht zu und zählt die Fehler.", "Die Asche formt alte Übungsgegner.",
			"Im Stein schlägt etwas gegen die Wand.", "Vael zieht blank. Die letzte Lektion!"],
		 "win": "Vael flieht in den Riss. Lihins Wille ist frei (1/5)."},
		{"intro": ["Der erste Stein hielt Lihins Willen. Der zweite hält ihr Herz.",
			"Korrag hat ihn tausend Faden tief versenkt, damit ihn niemand je öffnet.",
			"Jetzt holt er ihn selbst herauf. Geschenkt wird er trotzdem nicht."],
		 "waves": ["Korrags Prüfung: Hier zählen nur Faust und Wille!", "Ankerträger stampfen über den Kai!",
			"Masken entern das Flaggschiff!", "Das Herz im Stein schlägt hörbar.",
			"Der ganze Kai zittert im Takt.", "Korrag krempelt die Ärmel hoch!"],
		 "win": "Prüfung der Kraft bestanden. Lihins Herz ist frei (2/5)."},
		{"intro": ["Der dritte Stein hält Lihins Licht. Darum wurde es in Aurem jedes Jahr dunkler.",
			"Sarukh wollte dieses Licht einst für sich allein.",
			"Jetzt wartet er auf dem höchsten Turm, um es weiterzugeben."],
		 "waves": ["Sarukhs Prüfung: Hier zählt nur das Licht!", "Sonnenspiegel drehen sich zur Wacht!",
			"Kolosse versperren den Turm!", "Der Stein leuchtet durch die Mauern.",
			"Die Wüste hält den Atem an.", "Sarukh sammelt die Sonne in den Händen!"],
		 "win": "Prüfung der Energie bestanden. Lihins Licht ist frei (3/5)."},
		{"intro": ["Der vierte Stein hält Lihins Gedächtnis: alles, woran sie sich erinnert.",
			"Ren kennt tausend Verstecke. Die Wahrheit liegt im letzten.",
			"Im Tempel laufen die Erinnerungen der Ersten Wächterin frei herum."],
		 "waves": ["Rens Prüfung: Hier zählt nur der Strudel!", "Klingen aus dem Unterholz!",
			"Ein Schatten zeigt Lihin als junge Wächterin.", "Ein Schatten zeigt den ersten Riss.",
			"Ein Schatten zeigt vier Schüler, die ein Siegel bauen.", "Ren löscht alle Lichter!"],
		 "win": "Prüfung der Technik bestanden. Lihins Gedächtnis ist frei (4/5)."},
		{"intro": ["Wille, Herz, Licht und Gedächtnis sind frei. Im fünften Stein liegt ihr Schatten.",
			"Er war Lihins eigener Pfad. Nur er kann sie noch von der Leere trennen.",
			"Drei Meister halten den Rücken frei. Den Rest muss die Wacht selbst tun."],
		 "waves": ["Nur Stahl, Fäuste und Schatten kommen hier noch durch!", "Aus den Rissen kriecht Leerenbrut!",
			"Die Meister halten die Flanken!", "Der Riss schreit mit zwei Stimmen.",
			"Eine der Stimmen bittet: „Nicht nachlassen.“", "Die Maske des Kaisers dreht sich zur Wacht!"],
		 "win": "Lihins Schatten ist frei (5/5). Die Maske der Leere fällt."},
	]},
	{"name": "Das Namenlose", "chapters": [
		{"intro": ["Ohne Maske kennt die Leere keine Grenze mehr. Der Himmel über Aurem wird schwarz.",
			"Lihin: „Ein Siegel aus Opfern bricht. Eines aus den Fünf Pfaden kann halten.“",
			"Fünf Wachfeuer sollen es tragen. Das erste muss in Ascheheim brennen."],
		 "waves": ["Die Leere baut Ascheheim falsch nach!", "Masken ohne Umriss, nur noch Hunger!",
			"Hütten stehen kopf, Dächer schießen zurück!", "Die Leere probiert Gesichter an.",
			"Sie hat Vaels Haltung. Er hat sie ihr beigebracht.", "Tausend Klingen, und niemand, der sie hält!"],
		 "win": "Wachfeuer 1/5 entzündet. Lihin hält es am Brennen."},
		{"intro": ["Die Leere trank den Hafen leer, dazu jede Kraft. Nur Stahl und Fäuste bleiben.",
			"Das zweite Wachfeuer braucht jemanden, der nicht weicht.",
			"Korrag meldet sich, bevor jemand fragt."],
		 "waves": ["Die Flut ist schwarz und fließt aufwärts!", "Arme greifen aus dem schwarzen Wasser!",
			"Ein Schildwall aus Nebel und Hunger!", "Die Leere probiert eine Admiralsstimme.",
			"Der Kai löst sich auf. Weiter!", "Die schwarze Flut richtet sich auf!"],
		 "win": "Wachfeuer 2/5 entzündet. Korrag hält die Stellung."},
		{"intro": ["Eine schwarze Sonne steht über der Feste. Licht und Schatten gehorchen nur ihr.",
			"Sarukh will das dritte Wachfeuer mit dem anzünden, was er einst gestohlen hat.",
			"Lihin lächelt zum ersten Mal seit tausend Jahren."],
		 "waves": ["Die schwarze Sonne spuckt Flatterer!", "Bullen aus glühendem Glas!",
			"Die Mauern schmelzen nach oben!", "Die Leere probiert ein Lachen. Es misslingt.",
			"Lihins Licht hält die Wacht aufrecht.", "Die schwarze Sonne sieht herab!"],
		 "win": "Wachfeuer 3/5 entzündet. Die echte Sonne kehrt zurück."},
		{"intro": ["Im Waldtempel vergisst die Welt sich selbst. Auch die Wacht vergisst, was sie kann.",
			"Das vierte Wachfeuer braucht eine Erinnerung als Zunder.",
			"Ren gibt seine liebste: den Tag, an dem die junge Wacht zum Orden kam."],
		 "waves": ["Schatten ohne Körper, Körper ohne Schatten!", "Diebe stehlen der Wacht die Kraft!",
			"Irrlichter tragen gestohlene Erinnerungen.", "Die Leere probiert Rens Schritte.",
			"Die Tafel im Tempel ist leer. Gut so.", "Etwas tritt aus allen Schatten zugleich!"],
		 "win": "Wachfeuer 4/5 entzündet. Das letzte gehört an den Riss."},
		{"intro": ["Vier Wachfeuer brennen. Das fünfte, das des Schattens, gehört oben an den Riss.",
			"Dort wartet die Leere selbst und nimmt alles. Nur die Feuer geben es zurück.",
			"Ascheheim hütet Lihins Feuer, sie geht voran. Niemand geht allein in den Riss."],
		 "waves": ["Das Namenlose wirft seine letzten Masken!", "Ritter der Leere treten aus dem Riss!",
			"Zerrbilder aller vier Meister!", "Lihin: „Tausend Jahre hielt ich. Jetzt hält die Wacht.“",
			"Vael öffnet der Leere die letzte Tür. Dann holt sie ihn.", "Die Leere selbst stellt sich der Wacht!"],
		 "win": "Wachfeuer 5/5 entzündet. Über Aurem stehen wieder Sterne."},
	]},
]

## Endless epilogue after the last written act, one entry per region.
## "intros" rotate from round to round; "%d" is the number of the round.
const ETERNAL_NAME := "Die Ewige Wacht"
const ETERNAL := [
	{"keeper": "Lihin",
	 "intros": [
		["Die Leere drückt gegen das neue Siegel, und Lihins Wachfeuer flackert.",
			"Aus der Glut steigt ein Echo aus Feuer. Es muss fallen, bevor die Glut erlischt."],
		["In Ascheheim wird wieder gebaut. Die Leere mag keine neuen Dächer.",
			"Lihin hält das Feuer. Den Rest hält die Wacht."],
		["Die Kinder von Ascheheim spielen „Wächter und Maske“. Heute wird es ernst.",
			"Am Dorfrand reißt der Himmel einen Spalt weit auf."],
	 ],
	 "waves": ["Masken sickern durch einen Spalt im Siegel!", "Schützen auf den neuen Dächern!",
		"Die Leere schickt, was sie noch hat.", "Lihins Feuer wirft lange Schatten.",
		"Das Dorf steht hinter der Wacht.", "Das Glutecho tritt aus dem Feuer!"],
	 "win": "Lihins Wachfeuer brennt weiter."},
	{"keeper": "Korrag",
	 "intros": [
		["Nebel zieht in den Hafen, obwohl kein Wind geht.",
			"Korrags Wachfeuer brennt auf dem Leuchtturm. Etwas will es löschen."],
		["Im Nebelhafen laufen wieder Schiffe aus. Eines kommt ohne Mannschaft zurück.",
			"Korrag zählt die Glockenschläge. Es sind zu viele."],
		["Die Flut bringt Masken an Land wie Treibholz.",
			"Der Admiral steht am Feuer und winkt die Wacht heran."],
	 ],
	 "waves": ["Masken klettern über die Kaimauer!", "Bomben aus dem Nebel!",
		"Der Schildwall rückt gegen den Leuchtturm vor!", "Die Glocken warnen die Stadt.",
		"Korrags Feuer schneidet durch den Nebel.", "Etwas Riesiges steigt aus der Flut!"],
	 "win": "Korrags Wachfeuer brennt weiter."},
	{"keeper": "Sarukh",
	 "intros": [
		["Über der Wüste hängt ein dunkler Fleck in der Sonne.",
			"Sarukhs Wachfeuer brennt auf dem höchsten Turm. Die Leere klettert."],
		["Die Sonnenfeste ist wieder eine Schule. Heute fällt der Unterricht aus.",
			"Sarukh zeigt nach oben: Der Fleck in der Sonne wächst."],
		["Die Nächte in der Wüste werden länger, als sie sein dürften.",
			"Irgendwo am Siegel frisst die Leere Licht."],
	 ],
	 "waves": ["Flatterer aus dem dunklen Fleck!", "Bullen brechen durch das Tor!",
		"Kolosse wälzen sich die Dünen herab!", "Der Sand wird wieder zu Glas.",
		"Sarukhs Feuer steht wie eine zweite Sonne.", "Der Fleck löst sich aus der Sonne!"],
	 "win": "Sarukhs Wachfeuer brennt weiter."},
	{"keeper": "Ren",
	 "intros": [
		["Im Waldtempel lehrt Ren die nächsten Wächter. Die ganze Wahrheit, von Anfang an.",
			"Heute bewegen sich die Schatten wieder von selbst. Der Unterricht wird praktisch."],
		["Rens Wachfeuer brennt im Innenhof, klein und ruhig.",
			"Zwischen den Kiefern steht etwas, das keinen Schatten wirft."],
		["Auf der Tafel im Tempel steht nur noch ein Satz: „Niemand geht allein.“",
			"Die Leere versucht, ihn wegzuwischen."],
	 ],
	 "waves": ["Klingen aus dem Unterholz!", "Schatten fallen von den Übungspfählen!",
		"Die Schüler sehen von den Dächern zu.", "Irrlichter umkreisen das Wachfeuer.",
		"Ren nickt der Wacht zu.", "Ein Spiegelbild der Wacht tritt ans Feuer!"],
	 "win": "Rens Wachfeuer brennt weiter."},
	{"keeper": "Die Wacht",
	 "intros": [
		["Alle fünf Feuer brennen. Die Wacht steigt zum Siegel hinauf und sieht nach.",
			"Dahinter drückt die Leere. Sie hat sich an die Gestalt des Kaisers erinnert."],
		["Das Siegel hält, aber es hält nicht von selbst. Es will gehütet werden.",
			"Am Riss formt die Leere einen Thron aus Trümmern."],
		["Unten in Aurem leuchten vier kleine Feuer. Das fünfte brennt hier oben am Siegel.",
			"Die Leere sieht sie auch."],
	 ],
	 "waves": ["Die Leere presst Masken durch das Siegel!", "Ruinen stürzen, Feinde fallen mit!",
		"Echos aller vier Meister!", "Das Siegel knirscht, aber es hält.",
		"Unten brennen vier Feuer, hier oben das fünfte.", "Die Leere setzt sich eine Krone auf!"],
	 "win": "Das Siegel hält. Die Leere kommt wieder. Die Wacht auch."},
]

const ROMAN := ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]


## Act of a stage, counted from 1 (stages 1-5 = act 1, ...).
static func act(stage: int) -> int:
	return (maxi(stage, 1) - 1) / REGIONS + 1


static func _region(stage: int) -> int:
	return (maxi(stage, 1) - 1) % REGIONS


static func is_eternal(stage: int) -> bool:
	return act(stage) > ACTS.size()


## Round of the endless epilogue (1 = first pass after the written acts).
static func watch(stage: int) -> int:
	return maxi(act(stage) - ACTS.size(), 1)


static func _chapter(stage: int) -> Dictionary:
	if is_eternal(stage):
		return ETERNAL[_region(stage)]
	return ACTS[act(stage) - 1].chapters[_region(stage)]


## "Akt II · Die Echos" / "Die Ewige Wacht · 3. Wacht".
static func act_title(stage: int) -> String:
	if is_eternal(stage):
		return Lang.t("%s · %d. Wacht") % [Lang.t(ETERNAL_NAME), watch(stage)]
	var a := act(stage)
	return Lang.t("Akt %s · %s") % [ROMAN[a - 1], Lang.t(ACTS[a - 1].name)]


## Short form for the HUD: "Akt II" / "3. Wacht".
static func act_short(stage: int) -> String:
	if is_eternal(stage):
		return Lang.t("%d. Wacht") % watch(stage)
	return Lang.t("Akt %s") % ROMAN[act(stage) - 1]


static func intro(stage: int) -> Array:
	var c := _chapter(stage)
	if is_eternal(stage):
		var sets: Array = c.intros
		return sets[(watch(stage) - 1) % sets.size()].map(Lang.t)
	return c.intro.map(Lang.t)


## Which of a chapter's `lines` wave lines wave `index` (from 0) of `total`
## gets. The last wave before the boss always gets the last line; the others
## go through the rest in order, spread evenly when a stage has more waves
## than lines.
static func wave_slot(index: int, total: int, lines: int) -> int:
	if total > 0 and index >= total - 1:
		return lines - 1
	if total - 1 > lines - 1:
		return clampi(index * (lines - 1) / (total - 1), 0, lines - 2)
	return clampi(index, 0, lines - 2)


static func wave_line(stage: int, index: int, total := 0) -> String:
	var w: Array = _chapter(stage).waves
	return Lang.t(w[wave_slot(index, total, w.size())])


## ---- Who fights in which wave ---------------------------------------------
## One entry per wave line, in the same order: the enemies that line talks
## about. They lead the wave; EnemyData fills the rest. "key!" = elite.
## The four elites of "Echos aller vier Meister" stand for Vael (assassin),
## Korrag (brute), Sarukh (charger) and Ren (leaper).
const FOUR := ["assassin!", "brute!", "charger!", "leaper!"]
const CASTS := [
	[   # Akt I
		[["grunt"], ["archer"], ["brute"], ["grunt", "archer"], ["grunt"], ["shield", "brute"]],
		[["lancer", "grunt"], ["bomber", "bomber"], ["shield", "shield"], ["brute"], ["lancer", "bomber"], ["brute", "shield", "lancer"]],
		[["flyer", "flyer"], ["grunt", "archer"], ["charger"], ["lancer", "flyer"], ["golem"], ["golem", "charger", "shield"]],
		[["assassin", "assassin"], ["archer", "archer"], ["assassin", "leaper"], ["lancer", "shield"], ["wisp"], ["assassin", "leaper", "shaman"]],
		[["grunt", "leaper"], ["duelist", "flyer"], FOUR, ["duelist", "shaman"], ["golem", "duelist"], ["duelist!", "duelist", "shaman"]],
	],
	[   # Akt II: the echoes fight in the Order's formations
		[["grunt", "grunt", "archer"], ["banner", "shield", "lancer"], ["banner", "grunt", "archer"], ["banner", "assassin", "assassin"], ["shaman", "shield"], ["banner!", "lancer!", "shield"]],
		[["lancer", "grunt"], ["hooker", "bomber"], ["hooker", "shield", "shield"], ["hooker", "hooker", "brute"], ["banner", "brute", "bomber"], ["hooker!", "brute!", "banner"]],
		[["archer", "archer", "banner"], ["flyer", "flyer"], ["burrower", "burrower"], ["golem", "burrower"], ["hooker", "flyer"], ["burrower!", "golem", "charger!"]],
		[["assassin", "leaper"], ["student", "student"], ["student", "assassin", "banner"], ["student", "student", "wisp"], ["burrower", "leaper"], ["student!", "student", "assassin!"]],
		[["grunt", "lancer", "banner"], ["warlock", "duelist"], FOUR, ["warlock", "student", "student"], ["warlock", "duelist", "hooker"], ["warlock!", "duelist!", "banner"]],
	],
	[   # Akt III: each master's test is fought with his own path
		[["grunt", "assassin"], ["spinner", "lancer"], ["spinner", "spinner"], ["lancer", "lancer", "assassin"], ["spinner", "archer"], ["spinner!", "spinner", "assassin!"]],
		[["brute", "bomber"], ["juggernaut", "shield"], ["hooker", "hooker"], ["juggernaut", "spinner"], ["charger", "brute"], ["juggernaut!", "hooker", "shield"]],
		[["grunt", "lancer", "archer"], ["turret", "flyer"], ["golem", "golem", "turret"], ["turret", "turret", "burrower"], ["burrower", "wisp"], ["turret!", "turret", "juggernaut"]],
		[["ghost", "ghost"], ["assassin", "student"], ["ghost", "leaper"], ["student", "student", "ghost"], ["spinner", "ghost"], ["ghost!", "ghost", "student!"]],
		[["leaper", "wisp"], ["brood", "brood"], ["warlock", "duelist"], ["brood", "ghost", "ghost"], ["brood", "turret", "golem"], ["brood!", "brood", "warlock!"]],
	],
	[   # Akt IV: creatures of the void, and its copies of the masters
		[["grunt", "wisp"], ["glitch", "glitch"], ["archer", "archer", "spinner"], ["glitch", "banner", "leaper"], ["glitch", "spinner"], ["glitch!", "glitch", "lancer!"]],
		[["flyer", "bomber"], ["grabber", "glitch"], ["shield", "shield", "grabber"], ["juggernaut", "grabber"], ["grabber", "grabber", "archer"], ["grabber!", "juggernaut!", "glitch"]],
		[["flyer", "flyer"], ["glassbull", "wisp"], ["turret", "burrower"], ["glassbull", "glitch"], ["glassbull", "glassbull", "turret"], ["glassbull!", "burrower!", "turret"]],
		[["assassin", "wisp"], ["thief", "thief"], ["wisp", "thief", "ghost"], ["thief", "glitch"], ["thief", "ghost", "leaper"], ["thief!", "thief", "student!"]],
		[["duelist", "duelist", "wisp"], ["knight", "brood"], FOUR, ["warlock", "thief", "glitch"], ["knight", "grabber", "brood"], ["knight!", "warlock", "glassbull"]],
	],
]
const CASTS_ETERNAL := [
	[["grunt", "leaper"], ["spinner", "archer"], ["banner", "lancer", "shield"], ["glitch", "glitch"], ["brute", "shaman"], ["spinner!", "glitch", "banner"]],
	[["lancer", "leaper"], ["hooker", "bomber"], ["shield", "shield", "grabber"], ["flyer", "archer"], ["juggernaut", "hooker"], ["juggernaut!", "grabber", "bomber"]],
	[["flyer", "flyer"], ["charger", "glassbull"], ["golem", "golem", "turret"], ["glassbull", "wisp"], ["burrower", "turret"], ["glassbull!", "burrower", "turret"]],
	[["assassin", "assassin"], ["student", "leaper"], ["ghost", "ghost"], ["thief", "wisp"], ["student", "shield"], ["ghost!", "thief", "student"]],
	[["duelist", "leaper"], ["brood", "flyer"], FOUR, ["warlock", "duelist"], ["knight", "brood"], ["knight!", "warlock", "duelist"]],
]

## Enemy types an act prefers on top of the region's own (StageData.THEMES
## "favored"). Act III depends on whose test it is.
const ACT_FAVORED := {
	2: ["shield", "lancer", "archer"],
	4: ["wisp", "leaper", "flyer", "shaman"],
}
const TEST_FAVORED := [
	["assassin", "lancer"],            # Vael, sword
	["brute", "charger", "shield"],    # Korrag, force
	["flyer", "wisp", "golem"],        # Sarukh, energy
	["assassin", "leaper", "archer"],  # Ren, technique
	["shaman", "golem"],
]


static func wave_cast(stage: int, index: int, total: int) -> Array:
	var list: Array = CASTS_ETERNAL[_region(stage)] if is_eternal(stage) else CASTS[act(stage) - 1][_region(stage)]
	return list[wave_slot(index, total, list.size())]


static func act_favored(stage: int) -> Array:
	if act(stage) == 3:
		return TEST_FAVORED[_region(stage)]
	return ACT_FAVORED.get(act(stage), [])


static func boss_name(stage: int) -> String:
	return BossData.for_stage(stage).name


static func boss_title(stage: int) -> String:
	return BossData.for_stage(stage).title


static func boss_line(stage: int) -> String:
	return Lang.t(BossData.for_stage(stage).line)


## Line under "STAGE N GESCHAFFT" (a boss may bring its own).
static func victory_line(stage: int) -> String:
	return Lang.t(BossData.for_stage(stage).get("win", _chapter(stage).win))


## ---- Erinnerungssplitter -------------------------------------------------
## A Leerenkristall on a sky tower shows the next memory the player hasn't
## found yet (next_memory): [source, line]. They can be read again in the
## Chronik (scripts/ui/chronicle.gd). One list per act (the endless epilogue
## has its own), so a crystal never gives away more than the act has told.
const MEMORIES := [
	[
		["Vaels Übungsbuch", "„Erste Lektion: Die Klinge schützt. Wer nur zerschneidet, hat sie nie verstanden.“"],
		["Kinderreim aus Ascheheim", "„Fünf Steine hält der Himmel fest, damit er uns in Ruhe lässt.“"],
		["Korrags Logbuch", "„Nebel seit drei Tagen. Die Mannschaft spricht nicht mehr. Sie sieht mich nur an.“"],
		["Ordensregel, Tafel 1", "„Ein Wächter fragt nicht, was hinter dem Siegel liegt.“"],
		["Sarukhs Notizen", "„Die Sonne wird jedes Jahr ein wenig schwächer. Niemand im Orden will es messen.“"],
		["Rens Zettel im Tempel", "„Wenn du das liest, bin ich Vael gefolgt. Übt weiter. Der Tee steht im Schrank.“"],
		["Vaels Übungsbuch", "„Die Wacht lernt schnell. Schneller als alle vor ihr. Diesmal könnte es reichen.“"],
	],
	[
		["Vaels Brief, nie abgeschickt", "„Ich habe die Tafel gesehen. Ich gehe, bevor sie die Namen laut vorlesen.“"],
		["Korrags Logbuch, lose Seite", "„Das Siegel wird gefüttert. Ich habe geschworen, es nie aufzuschreiben. Hier steht es.“"],
		["Chronik des Ordens", "„Jahr 412: Wächterin Imra geht in den Stein. Das Siegel hält wieder.“"],
		["Chronik des Ordens", "„Jahr 980: Wächter Tavin geht in den Stein. Er war sechzehn.“"],
		["Sarukhs Notizen", "„Ich könnte das Licht im Stein nehmen und selbst zum Siegel werden. Nur ich. Kein Kind.“"],
		["Rens Zettel im Tempel", "„Ich habe die Tafel abgewischt. Die Tinte kommt jede Nacht zurück.“"],
		["Vaels Übungsbuch", "„Fünf Pfade in einem Körper. Bisher hat das nur eine getragen.“"],
	],
	[
		["Lihins Erinnerung", "Ein Himmel ohne Riss. Vier Schüler lachen über etwas, das längst vergessen ist."],
		["Lihins Erinnerung", "„Sie lässt sich nicht töten. Aber sie lässt sich tragen. Dann trage ich sie eben.“"],
		["Lihins Erinnerung", "Vier Schüler bauen vier Steine, Lihin den fünften. Keiner weint, bis sie fertig sind."],
		["Lihins Erinnerung", "„Flickt das Siegel nicht. Wenn es bricht, lasst mich gehen.“ Niemand hat es aufgeschrieben."],
		["Lihins Erinnerung", "Tausend Jahre Dunkel. Jede Generation eine neue Stimme im Stein, die Angst hat."],
		["Lihins Erinnerung", "Ein Name, immer wieder rückwärts geflüstert, bis er klingt wie ein Kaiser."],
		["Vaels Übungsbuch, letzte Seite", "„Ein Gefäß muss nicht einverstanden sein. Es muss nur halten.“"],
	],
	[
		["Lihin", "„Ich hatte vergessen, wie Wind sich anfühlt. Er ist lauter, als ich dachte.“"],
		["Lihin, am Wachfeuer", "„Vaels letzte Lektion hieß: allein. Die streiche ich.“"],
		["Korrag, am Wachfeuer", "„Ein Feuer hüten ist wie Wache schieben. Nur wärmer. Ich beschwere mich nicht.“"],
		["Sarukh, am Wachfeuer", "„Ich wollte das Licht für mich allein. Geteilt brennt es länger. Ärgerlich.“"],
		["Ren, am Wachfeuer", "„Die Tafel bleibt leer. Ich sehe jede Nacht nach.“"],
		["Stimme aus dem Stein", "„Danke.“ Dann noch eine. Und noch eine. Tausend Jahre Namen, die endlich gehen dürfen."],
	],
]
const MEMORIES_ETERNAL := [
	["Schülerheft im Waldtempel", "„Heute gelernt: Was das Siegel ist, wer es gebaut hat, und was es gekostet hat.“"],
	["Lihin, am Wachfeuer", "„Die Leere ist nicht böse. Sie ist hungrig. Das ist schlimmer, aber man kann es verstehen.“"],
	["Korrags Logbuch, neue Seite", "„Klare Sicht. Mannschaft vollzählig. Alle haben ein Gesicht.“"],
	["Wandspruch in Ascheheim", "„Hier brennt ein Feuer. Lass es nicht ausgehen.“"],
	["Sarukhs Notizen", "„Die Sonne wird stärker. Diesmal habe ich es gemessen.“"],
	["Rens Zettel im Tempel", "„Der Tee steht immer noch im Schrank. Bedient euch.“"],
]


## The endless epilogue counts as one act after the written ones.
static func memory_act(stage: int) -> int:
	return mini(act(stage), ACTS.size() + 1)


static func memory_list(act_no: int) -> Array:
	return MEMORIES[act_no - 1] if act_no <= MEMORIES.size() else MEMORIES_ETERNAL


static func memory_act_name(act_no: int) -> String:
	return ACTS[act_no - 1].name if act_no <= ACTS.size() else ETERNAL_NAME


static func memory_act_short(act_no: int) -> String:
	return Lang.t("Akt %s") % ROMAN[act_no - 1] if act_no <= ACTS.size() else Lang.t(ETERNAL_NAME)


## Id of a memory in the save file. New memories only go to the end of a
## list, otherwise saved ids point to other texts.
static func memory_id(act_no: int, index: int) -> int:
	return act_no * 100 + index


static func memory_total() -> int:
	var n := 0
	for a in range(1, ACTS.size() + 2):
		n += memory_list(a).size()
	return n


## The next memory for someone who has `found` (list of ids) in this stage:
## [act, index], or [] if everything up to this act is found. Always in the
## order of the story, never one twice, never one from a later act.
static func next_memory(stage: int, found: Array) -> Array:
	for a in range(1, memory_act(stage) + 1):
		for i in memory_list(a).size():
			if not found.has(memory_id(a, i)):
				return [a, i]
	return []


## ---- Look and bosses that follow the story -------------------------------

## Act IV: the void rebuilds the regions from memory, and gets them wrong.
static func is_warped(stage: int) -> bool:
	return act(stage) == 4


## A watchfire stands in every boss arena from act IV on. The fifth, at the
## rift, is kept by the Wacht itself.
## "" = none, "unlit" = lit by beating the boss, "lit" = burns from the start.
static func watchfire(stage: int) -> String:
	if act(stage) < 4:
		return ""
	return "lit" if is_eternal(stage) else "unlit"


static func keeper(stage: int) -> String:
	return ETERNAL[_region(stage)].keeper
