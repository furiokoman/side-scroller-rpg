class_name StoryData
## All story text of the game (docs/STORY.md). Text only, no gameplay.
##
## One stage = one chapter. The five regions (EnemyData.THEMES) repeat every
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
## last entry is always shown for the last wave before the boss), boss
## (name), title, line (boss quote), p2 / p3 (banner when the boss reaches
## phase 2 / 3), win (line under "STAGE N GESCHAFFT").
const ACTS := [
	{"name": "Der Riss der Leere", "chapters": [
		{"intro": ["Neumond über Aurem. Der Himmel reißt auf, und Leere regnet auf Ascheheim.",
			"Wen sie berührt, der verliert sein Gesicht und wird zur Maske.",
			"Vael, einst Schwertmeister des Ordens, hält hier den ersten Siegelstein."],
		 "waves": ["Masken brechen aus den Hütten!", "Schützen auf den Dächern!",
			"Ein Panzerhüne bricht durch die Scheune!", "Das Dorf brennt. Die Wacht hält!",
			"Hinter diesen Masken waren einmal Nachbarn.", "Die letzte Welle vor Vael!"],
		 "boss": "Vael", "title": "Die Klinge der Leere",
		 "line": "„Jeder Wächter trägt am Ende eine Maske.“",
		 "p2": "Vaels Klinge beginnt zu singen!", "p3": "Die Leere übernimmt Vael!",
		 "win": "Siegelstein 1/4 zurückerobert. Vaels Maske zerfällt."},
		{"intro": ["Im Nebel liegt eine Flotte ohne Gesichter vor Anker.",
			"Admiral Korrag, die Faust des Ordens, segelt jetzt für die Leere.",
			"Der zweite Siegelstein liegt im Bauch seines Flaggschiffs."],
		 "waves": ["Entermannschaft an Land!", "Bomben aus dem Nebel!",
			"Die Schildwall-Garde rückt vor!", "Der Hafen bebt unter schweren Stiefeln.",
			"Die Hafenglocken läuten von allein.", "Korrags Leibgarde!"],
		 "boss": "Korrag", "title": "Admiral der Flut",
		 "line": "„Die Flut nimmt alles. Auch die Tapferen.“",
		 "p2": "Korrag ruft die Flut!", "p3": "Die Leere übernimmt Korrag!",
		 "win": "Siegelstein 2/4 zurückerobert. Der Nebel lichtet sich."},
		{"intro": ["Die Wüstenfestung glüht, doch der Himmel über ihr ist dunkel.",
			"Sarukh, Meister der Energie, trinkt das Licht der Sonne.",
			"Der dritte Siegelstein brennt in seiner Faust."],
		 "waves": ["Flatterer aus der Sonne!", "Die Mauern spucken Masken!",
			"Bullen stürmen durch das Tor!", "Hitze und Staub. Weiter!",
			"Der Sand unter den Füßen wird zu Glas.", "Sarukhs Wüstengarde!"],
		 "boss": "Sarukh", "title": "Der Sonnenbrecher",
		 "line": "„Ich habe die Sonne zerbrochen. Was ist dagegen eine Wacht?“",
		 "p2": "Sarukh entfesselt das gestohlene Licht!", "p3": "Die Leere übernimmt Sarukh!",
		 "win": "Siegelstein 3/4 zurückerobert. Die Sonne geht wieder auf."},
		{"intro": ["Im alten Tempel des Ordens bewegen sich die Schatten von selbst.",
			"Ren, Meister der Technik, hat seinen Schatten an die Leere verkauft.",
			"Er hütet den vierten und letzten Siegelstein."],
		 "waves": ["Klingen aus dem Unterholz!", "Pfeile zwischen den Kiefern!",
			"Die Schatten werden mehr!", "Der Tempel erinnert sich an die Wacht.",
			"Irrlichter tanzen über den Übungsplatz.", "Rens Schattenzirkel!"],
		 "boss": "Ren", "title": "Herr der roten Schatten",
		 "line": "„Niemand sieht mich. Man sieht nur meine Schatten.“",
		 "p2": "Ren teilt sich in viele Schatten!", "p3": "Die Leere übernimmt Ren!",
		 "win": "Siegelstein 4/4 zurückerobert. Der Weg in den Riss ist frei."},
		{"intro": ["Alle vier Siegelsteine leuchten. Ihr Licht trägt die Wacht in den Riss hinauf.",
			"Zwischen schwebenden Ruinen wartet Nihil, der Leere Kaiser."],
		 "waves": ["Die Leere formt neue Masken!", "Ruinen stürzen, Feinde fallen mit!",
			"Schatten der vier Herolde!", "Der Riss schreit.",
			"Unter den Ruinen liegt ein Thron.", "Nihils Ehrengarde!"],
		 "boss": "Nihil", "title": "Der Leere Kaiser",
		 "line": "„Ich bin das Ende jeder Geschichte.“",
		 "p2": "Nihil erhebt sich vom Thron!", "p3": "Nihil zeigt seine wahre Gestalt!",
		 "win": "Nihil ist zurückgeworfen. Doch der Riss schließt sich nicht."},
	]},
	{"name": "Die Echos", "chapters": [
		{"intro": ["Die Siegelsteine haben Sprünge. Der Riss steht wieder offen, weiter als zuvor.",
			"In Ascheheim steht Vael erneut auf. Doch seine Maske hat einen Riss,",
			"und durch ihn spricht eine Stimme, die die Wacht kennt: die ihres Lehrers."],
		 "waves": ["Masken steigen aus der kalten Asche!", "Sie kämpfen klüger als beim ersten Mal.",
			"In den Trümmern liegt ein Übungsschwert des Ordens.", "Die Echos kennen jeden Schritt der Wacht.",
			"Vaels Stimme ruft durch den Rauch.", "Das Echo wartet auf dem Dorfplatz!"],
		 "boss": "Echo von Vael", "title": "Die gesprungene Klinge",
		 "line": "„Diese Klinge gehorcht mir nicht mehr!“",
		 "p2": "Das Echo erinnert sich an jede Lektion!", "p3": "Die Leere zerrt an Vaels Maske!",
		 "win": "Vael: „Ich ging, damit es keinen meiner Schüler trifft.“"},
		{"intro": ["Vael ging freiwillig in den Riss. Aber wovor wollte er seine Schüler bewahren?",
			"Korrags Flotte ist zurück. Ihre Glocken läuten wie zu einem Begräbnis.",
			"Im Logbuch des Admirals fehlt eine Seite: die über das Siegel."],
		 "waves": ["Die toten Decks spucken Masken aus!", "Bomben aus dem Nebel, näher als zuvor!",
			"Die Garde hält die Kaimauer!", "Im Wasser treiben Seiten eines Logbuchs.",
			"Die Flut steigt bis an die Dächer.", "Korrags Echo betritt den Kai!"],
		 "boss": "Echo von Korrag", "title": "Der ertrunkene Admiral",
		 "line": "„Ich habe geschworen zu schweigen. Die Flut vergisst nichts.“",
		 "p2": "Das Echo reißt die Anker los!", "p3": "Die Leere zerrt an Korrags Maske!",
		 "win": "Korrag: „Das Siegel hält nicht von selbst. Es wird gefüttert.“"},
		{"intro": ["Das Siegel wird gefüttert. Womit, das steht in der Chronik des Ordens.",
			"Sie liegt in der Sonnenfeste, und Sarukhs Echo bewacht sie.",
			"Über der Wüste flackert die Sonne wie eine Kerze im Wind."],
		 "waves": ["Die Tore der Feste stehen offen. Eine Falle!", "Flatterer verdunkeln die Sonne!",
			"Kolosse aus Sand und Leere!", "An den Wänden stehen Namen. Einer pro Generation.",
			"Die Hitze flüstert die Namen nach.", "Sarukhs Echo steigt vom Turm!"],
		 "boss": "Echo von Sarukh", "title": "Der erloschene Stern",
		 "line": "„Wie viele Lichter hat der Orden gelöscht, um eines zu hüten?“",
		 "p2": "Das Echo brennt heller als die Sonne!", "p3": "Die Leere zerrt an Sarukhs Maske!",
		 "win": "Sarukh: „Jede Generation ging ein Wächter in den Stein.“"},
		{"intro": ["Jede Generation ein Wächter, für immer im Stein. So hielt das Siegel tausend Jahre.",
			"Im Waldtempel hat die Wacht alles gelernt, nur das nicht.",
			"Rens Echo hütet die letzte Tafel: wer als Nächstes gehen sollte."],
		 "waves": ["Schatten fallen von den Übungspfählen!", "Pfeile aus dem alten Schlafsaal!",
			"Die Schatten tragen vertraute Umrisse.", "Auf der Tafel steht frische Tinte.",
			"Der Tempel hält den Atem an.", "Rens Echo tritt aus dem eigenen Schatten!"],
		 "boss": "Echo von Ren", "title": "Der Schatten ohne Herr",
		 "line": "„Auf der Tafel stand kein fremder Name.“",
		 "p2": "Das Echo verschwindet zwischen den Kiefern!", "p3": "Die Leere zerrt an Rens Maske!",
		 "win": "Ren: „Als Nächstes stand die junge Wacht auf der Tafel.“"},
		{"intro": ["Vier Meister gingen in den Riss, um ihre Schüler vor dem Stein zu retten.",
			"Alle vier fielen und wurden zu Masken. Sie wollten Nihil töten.",
			"Keiner von ihnen hat gefragt, wer Nihil eigentlich ist."],
		 "waves": ["Die Leere wirft alles nach vorn!", "Ruinen stürzen, Masken fallen mit!",
			"Echos aller vier Meister!", "Der Riss flüstert einen Namen. Rückwärts.",
			"Die Ehrengarde schließt die Reihen.", "Der Kaiser erhebt sich vom Thron!"],
		 "boss": "Nihil", "title": "Der Leere Kaiser",
		 "line": "„Tausend Jahre. Und noch immer schickt der Orden Kinder.“",
		 "p2": "Nihils Stimme klingt plötzlich doppelt!", "p3": "Nihils Maske bekommt Risse!",
		 "win": "Nihils Maske springt. Darunter flüstert ein Gesicht: „Endlich.“"},
	]},
	{"name": "Die Erste Wächterin", "chapters": [
		{"intro": ["Unter Nihils Maske liegt Lihin, die Erste Wächterin, Gründerin der Vier Pfade.",
			"Vor tausend Jahren schloss sie die Leere in sich ein. Die Steine halten sie fest.",
			"Wer sie befreien will, muss die Pfade meistern. Vael, ohne Maske, prüft als Erster."],
		 "waves": ["Die Leere spürt, was die Wacht vorhat!", "Masken stürzen sich auf den Siegelstein!",
			"Vael sieht zu und zählt die Fehler.", "Die Asche formt alte Übungsgegner.",
			"Im Stein schlägt etwas gegen die Wand.", "Vael zieht blank. Die Prüfung beginnt!"],
		 "boss": "Großmeister Vael", "title": "Meister des Schwertes",
		 "line": "„Keine Maske mehr. Diesmal schlage ich mit Absicht zu.“",
		 "p2": "Vael hält nichts mehr zurück!", "p3": "Die Leere greift ein letztes Mal nach Vael!",
		 "win": "Prüfung des Schwertes bestanden. Lihins Wille ist frei (1/4)."},
		{"intro": ["Der erste Stein hielt Lihins Willen. Der zweite hält ihr Herz.",
			"Korrag hat ihn tausend Faden tief versenkt, damit ihn niemand je öffnet.",
			"Jetzt holt er ihn selbst herauf. Geschenkt wird er trotzdem nicht."],
		 "waves": ["Die Leere will den Stein zuerst erreichen!", "Bomben aus dem Nebel!",
			"Masken entern das Flaggschiff!", "Das Herz im Stein schlägt hörbar.",
			"Der ganze Kai zittert im Takt.", "Korrag krempelt die Ärmel hoch!"],
		 "boss": "Großmeister Korrag", "title": "Meister der Kraft",
		 "line": "„Kraft heißt: stehen bleiben, wenn die Flut kommt.“",
		 "p2": "Korrag lacht und legt richtig los!", "p3": "Die Leere greift ein letztes Mal nach Korrag!",
		 "win": "Prüfung der Kraft bestanden. Lihins Herz ist frei (2/4)."},
		{"intro": ["Der dritte Stein hält Lihins Licht. Darum wurde es in Aurem jedes Jahr dunkler.",
			"Sarukh wollte dieses Licht einst für sich allein.",
			"Jetzt wartet er auf dem höchsten Turm, um es weiterzugeben."],
		 "waves": ["Masken stürmen die Treppen der Feste!", "Flatterer stürzen aus dem Gegenlicht!",
			"Kolosse versperren den Turm!", "Der Stein leuchtet durch die Mauern.",
			"Die Wüste hält den Atem an.", "Sarukh sammelt die Sonne in den Händen!"],
		 "boss": "Großmeister Sarukh", "title": "Meister der Energie",
		 "line": "„Energie leiht man sich nur. Mal sehen, was zurückkommt.“",
		 "p2": "Sarukh strahlt wie der Mittag!", "p3": "Die Leere greift ein letztes Mal nach Sarukh!",
		 "win": "Prüfung der Energie bestanden. Lihins Licht ist frei (3/4)."},
		{"intro": ["Der letzte Stein hält Lihins Schatten: alles, woran sie sich erinnert.",
			"Ren kennt tausend Verstecke. Die Wahrheit liegt im letzten.",
			"Im Tempel laufen die Erinnerungen der Ersten Wächterin frei herum."],
		 "waves": ["Diese Schatten sind Erinnerungen!", "Klingen aus dem Unterholz!",
			"Ein Schatten zeigt Lihin als junge Wächterin.", "Ein Schatten zeigt den ersten Riss.",
			"Ein Schatten zeigt vier Schüler, die ein Siegel bauen.", "Ren löscht alle Lichter!"],
		 "boss": "Großmeister Ren", "title": "Meister der Technik",
		 "line": "„Technik ist, was bleibt, wenn die Kraft nicht reicht.“",
		 "p2": "Ren ist überall zugleich!", "p3": "Die Leere greift ein letztes Mal nach Ren!",
		 "win": "Prüfung der Technik bestanden. Lihins Schatten ist frei (4/4)."},
		{"intro": ["Wille, Herz, Licht und Schatten sind frei. Nichts hält Lihin mehr im Siegel.",
			"Jetzt muss die Wacht sie von der Leere trennen, die tausend Jahre an ihr genagt hat.",
			"Die vier Meister halten den Rücken frei. Den Rest muss die Wacht selbst tun."],
		 "waves": ["Die Leere klammert sich an ihre Maske!", "Ruinen stürzen wie Zähne!",
			"Die Meister halten die Flanken!", "Der Riss schreit mit zwei Stimmen.",
			"Eine der Stimmen bittet: „Nicht nachlassen.“", "Die Maske des Kaisers dreht sich zur Wacht!"],
		 "boss": "Nihil", "title": "Die Maske der Ersten Wächterin",
		 "line": "„Sie gehört mir. Ich habe tausend Jahre an ihr genagt.“",
		 "p2": "Lihin wehrt sich von innen!", "p3": "Die Leere will ihre Maske nicht hergeben!",
		 "win": "Die Maske fällt. Lihin ist frei, die Leere gesichtslos."},
	]},
	{"name": "Das Namenlose", "chapters": [
		{"intro": ["Ohne Maske kennt die Leere keine Grenze mehr. Der Himmel über Aurem wird schwarz.",
			"Lihin: „Ein Siegel aus Opfern bricht. Eines aus den Vier Pfaden kann halten.“",
			"Vier Wachfeuer sollen es tragen. Das erste muss in Ascheheim brennen."],
		 "waves": ["Die Leere baut Ascheheim falsch nach!", "Masken ohne Umriss, nur noch Hunger!",
			"Hütten stehen kopf, Dächer schießen zurück!", "Die Leere probiert Gesichter an.",
			"Sie hat Vaels Haltung gefunden.", "Ein Zerrbild zieht eine Klinge aus dem Nichts!"],
		 "boss": "Zerrbild von Vael", "title": "Die Leere übt das Schwert",
		 "line": "„… Wächter … Maske … tragen …“",
		 "p2": "Das Zerrbild lernt dazu!", "p3": "Das Zerrbild zerfließt zu reiner Leere!",
		 "win": "Wachfeuer 1/4 entzündet. Vael hält es am Brennen."},
		{"intro": ["Die Leere hat den Hafen leergetrunken. Die Schiffe hängen im Nichts.",
			"Das zweite Wachfeuer braucht jemanden, der nicht weicht.",
			"Korrag meldet sich, bevor jemand fragt."],
		 "waves": ["Die Flut ist schwarz und fließt aufwärts!", "Bomben, die rückwärts fallen!",
			"Ein Schildwall aus Nebel und Hunger!", "Die Leere probiert eine Admiralsstimme.",
			"Der Kai löst sich auf. Weiter!", "Ein Zerrbild wirft einen Anker aus dem Nichts!"],
		 "boss": "Zerrbild von Korrag", "title": "Die Leere übt die Kraft",
		 "line": "„… Flut … nimmt … alles …“",
		 "p2": "Das Zerrbild lernt dazu!", "p3": "Das Zerrbild zerfließt zu reiner Leere!",
		 "win": "Wachfeuer 2/4 entzündet. Korrag hält die Stellung."},
		{"intro": ["Über der Sonnenfeste steht eine schwarze Sonne. Sie wirft Schatten aus Licht.",
			"Sarukh will das dritte Wachfeuer mit dem anzünden, was er einst gestohlen hat.",
			"Lihin lächelt zum ersten Mal seit tausend Jahren."],
		 "waves": ["Die schwarze Sonne spuckt Flatterer!", "Bullen aus glühendem Glas!",
			"Die Mauern schmelzen nach oben!", "Die Leere probiert ein Lachen. Es misslingt.",
			"Lihins Licht hält die Wacht aufrecht.", "Ein Zerrbild greift nach der Sonne!"],
		 "boss": "Zerrbild von Sarukh", "title": "Die Leere übt die Energie",
		 "line": "„… Sonne … zerbrochen … was bist …“",
		 "p2": "Das Zerrbild lernt dazu!", "p3": "Das Zerrbild zerfließt zu reiner Leere!",
		 "win": "Wachfeuer 3/4 entzündet. Die echte Sonne kehrt zurück."},
		{"intro": ["Im Waldtempel vergisst die Welt sich selbst. Bäume wissen nicht mehr, wie man steht.",
			"Das letzte Wachfeuer braucht eine Erinnerung als Zunder.",
			"Ren gibt seine liebste: den Tag, an dem die junge Wacht zum Orden kam."],
		 "waves": ["Schatten ohne Körper, Körper ohne Schatten!", "Der Wald wächst seitwärts!",
			"Irrlichter tragen gestohlene Erinnerungen.", "Die Leere probiert Rens Schritte.",
			"Die Tafel im Tempel ist leer. Gut so.", "Ein Zerrbild tritt aus allen Schatten zugleich!"],
		 "boss": "Zerrbild von Ren", "title": "Die Leere übt die Technik",
		 "line": "„… siehst … nur … Schatten …“",
		 "p2": "Das Zerrbild lernt dazu!", "p3": "Das Zerrbild zerfließt zu reiner Leere!",
		 "win": "Wachfeuer 4/4 entzündet. Das neue Siegel ist bereit."},
		{"intro": ["Vier Wachfeuer brennen. Das neue Siegel ist fertig, nur der Riss steht noch offen.",
			"Dort wartet die Leere selbst: ohne Maske, ohne Namen, ohne Ende.",
			"Lihin geht voran. Diesmal geht niemand allein in den Riss."],
		 "waves": ["Das Namenlose wirft seine letzten Masken!", "Der Thron des Kaisers zerbricht!",
			"Zerrbilder aller vier Meister!", "Lihin: „Tausend Jahre hielt ich. Jetzt hält die Wacht.“",
			"Die vier Feuer leuchten bis in den Riss.", "Die Leere nimmt die Gestalt des Kaisers an!"],
		 "boss": "Das Namenlose", "title": "Die Leere selbst",
		 "line": "„Ich brauche kein Gesicht. Ich nehme mir alle.“",
		 "p2": "Das Namenlose verschlingt die Ruinen!", "p3": "Unter jeder Maske war immer nur: nichts!",
		 "win": "Das neue Siegel schließt sich. Über Aurem stehen wieder Sterne."},
	]},
]

## Endless epilogue after the last written act, one entry per region.
## "intros" rotate from round to round; "%d" is the number of the round.
const ETERNAL_NAME := "Die Ewige Wacht"
const ETERNAL := [
	{"keeper": "Vael",
	 "intros": [
		["Die Leere drückt gegen das neue Siegel, und Vaels Wachfeuer flackert.",
			"Aus der Glut steigt ein Echo. Es muss fallen, bevor das Feuer erlischt."],
		["In Ascheheim wird wieder gebaut. Die Leere mag keine neuen Dächer.",
			"Vael hält das Feuer. Den Rest hält die Wacht."],
		["Die Kinder von Ascheheim spielen „Wächter und Maske“. Heute wird es ernst.",
			"Am Dorfrand reißt der Himmel einen Spalt weit auf."],
	 ],
	 "waves": ["Masken sickern durch einen Spalt im Siegel!", "Schützen auf den neuen Dächern!",
		"Die Leere schickt, was sie noch hat.", "Vaels Feuer wirft lange Schatten.",
		"Das Dorf steht hinter der Wacht.", "Ein Echo tritt aus der Glut!"],
	 "boss": "Echo von Vael", "title": "Schatten am Wachfeuer",
	 "line": "„Jeder Wächter trägt am Ende …“ Das Echo stockt.",
	 "win": "Vaels Wachfeuer brennt weiter."},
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
		"Korrags Feuer schneidet durch den Nebel.", "Ein Echo steigt aus der Flut!"],
	 "boss": "Echo von Korrag", "title": "Schatten am Wachfeuer",
	 "line": "„Die Flut nimmt …“ Das Echo sucht nach dem Rest.",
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
		"Sarukhs Feuer steht wie eine zweite Sonne.", "Ein Echo fällt aus der Sonne!"],
	 "boss": "Echo von Sarukh", "title": "Schatten am Wachfeuer",
	 "line": "„Ich habe die Sonne …“ Das Echo blinzelt ins Licht.",
	 "win": "Sarukhs Wachfeuer brennt weiter."},
	{"keeper": "Ren",
	 "intros": [
		["Im Waldtempel lehrt Lihin die nächsten Wächter. Die ganze Wahrheit, von Anfang an.",
			"Heute bewegen sich die Schatten wieder von selbst. Der Unterricht wird praktisch."],
		["Rens Wachfeuer brennt im Innenhof, klein und ruhig.",
			"Zwischen den Kiefern steht etwas, das keinen Schatten wirft."],
		["Auf der Tafel im Tempel steht nur noch ein Satz: „Niemand geht allein.“",
			"Die Leere versucht, ihn wegzuwischen."],
	 ],
	 "waves": ["Klingen aus dem Unterholz!", "Schatten fallen von den Übungspfählen!",
		"Die Schüler sehen von den Dächern zu.", "Irrlichter umkreisen das Wachfeuer.",
		"Lihin nickt der Wacht zu.", "Ein Echo tritt aus dem Schatten des Feuers!"],
	 "boss": "Echo von Ren", "title": "Schatten am Wachfeuer",
	 "line": "„Niemand sieht …“ Das Echo sieht die Wacht an.",
	 "win": "Rens Wachfeuer brennt weiter."},
	{"keeper": "",
	 "intros": [
		["Alle vier Feuer brennen. Die Wacht steigt zum Siegel hinauf und sieht nach.",
			"Dahinter drückt die Leere. Sie hat sich an die Gestalt des Kaisers erinnert."],
		["Das Siegel hält, aber es hält nicht von selbst. Es will gehütet werden.",
			"Am Riss formt die Leere einen Thron aus Trümmern."],
		["Von hier oben sieht man ganz Aurem, und vier kleine Lichter darin.",
			"Die Leere sieht sie auch."],
	 ],
	 "waves": ["Die Leere presst Masken durch das Siegel!", "Ruinen stürzen, Feinde fallen mit!",
		"Echos aller vier Meister!", "Das Siegel knirscht, aber es hält.",
		"Unten brennen vier Feuer.", "Die Leere setzt sich eine Krone auf!"],
	 "boss": "Echo des Kaisers", "title": "Die Leere erinnert sich",
	 "line": "„Ich bin das Ende jeder …“ „Nein“, sagt die Wacht.",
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
		return "%s · %d. Wacht" % [ETERNAL_NAME, watch(stage)]
	var a := act(stage)
	return "Akt %s · %s" % [ROMAN[a - 1], ACTS[a - 1].name]


## Short form for the HUD: "Akt II" / "3. Wacht".
static func act_short(stage: int) -> String:
	if is_eternal(stage):
		return "%d. Wacht" % watch(stage)
	return "Akt %s" % ROMAN[act(stage) - 1]


static func intro(stage: int) -> Array:
	var c := _chapter(stage)
	if is_eternal(stage):
		var sets: Array = c.intros
		return sets[(watch(stage) - 1) % sets.size()].duplicate()
	return c.intro.duplicate()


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
	return w[wave_slot(index, total, w.size())]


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
		[["grunt", "leaper"], ["leaper", "flyer"], FOUR, ["wisp", "shaman"], ["golem"], ["golem", "shaman", "shield"]],
	],
	[   # Akt II: the echoes fight in the Order's formations
		[["grunt", "grunt", "archer"], ["shield", "lancer", "archer"], ["lancer", "assassin"], ["assassin", "assassin"], ["shaman", "shield"], ["lancer!", "shield", "shaman"]],
		[["lancer", "grunt"], ["bomber", "bomber"], ["shield", "shield", "archer"], ["bomber", "lancer"], ["brute", "bomber"], ["brute!", "shield", "bomber"]],
		[["archer", "archer", "assassin"], ["flyer", "flyer"], ["golem", "golem"], ["shaman", "shield"], ["wisp", "flyer"], ["charger!", "golem", "flyer"]],
		[["assassin", "leaper"], ["archer", "archer"], ["lancer", "shield", "assassin"], ["shaman", "assassin"], ["wisp", "leaper"], ["assassin!", "leaper", "shaman"]],
		[["grunt", "lancer", "archer"], ["leaper", "flyer"], FOUR, ["wisp", "shaman"], ["shield", "shield", "golem"], ["golem!", "shaman", "shield"]],
	],
	[   # Akt III: each master's test is fought with his own path
		[["grunt", "leaper"], ["leaper", "assassin"], ["lancer", "lancer"], ["shield", "lancer", "assassin"], ["shaman", "brute"], ["assassin!", "lancer!", "shield"]],
		[["lancer", "bomber"], ["bomber", "bomber"], ["lancer", "shield"], ["brute", "shaman"], ["charger", "brute"], ["brute!", "charger!", "shield"]],
		[["grunt", "lancer", "archer"], ["flyer", "flyer"], ["golem", "golem"], ["wisp", "shaman"], ["charger", "flyer"], ["golem!", "shaman!", "wisp"]],
		[["assassin", "leaper"], ["assassin", "assassin"], ["lancer", "archer"], ["leaper", "wisp"], ["assassin", "brute", "charger", "leaper"], ["assassin!", "leaper!", "wisp"]],
		[["leaper", "wisp"], ["leaper", "flyer"], ["golem", "shield"], ["shaman", "shaman"], ["charger", "golem"], ["golem!", "shaman!", "leaper"]],
	],
	[   # Akt IV: creatures of the void, and its copies of the masters
		[["grunt", "wisp"], ["leaper", "leaper"], ["archer", "archer", "bomber"], ["shaman", "assassin"], ["lancer!", "assassin"], ["assassin!", "lancer!", "wisp"]],
		[["flyer", "bomber"], ["bomber", "bomber"], ["shield", "shield", "wisp"], ["brute!", "shaman"], ["leaper", "charger"], ["brute!", "charger!", "bomber"]],
		[["flyer", "flyer"], ["charger", "charger"], ["golem", "wisp"], ["shaman", "wisp"], ["golem!", "flyer"], ["golem!", "charger!", "wisp"]],
		[["assassin", "wisp"], ["leaper", "leaper"], ["wisp", "wisp"], ["assassin!", "leaper"], ["shaman", "lancer"], ["assassin!", "leaper!", "shaman"]],
		[["grunt", "lancer", "shield"], ["golem", "leaper"], FOUR, ["wisp", "shaman"], ["golem", "shield"], ["golem!", "shaman!", "wisp"]],
	],
]
const CASTS_ETERNAL := [
	[["grunt", "leaper"], ["archer", "archer"], ["lancer", "shield", "bomber"], ["assassin", "assassin"], ["brute", "shaman"], ["lancer!", "assassin", "shaman"]],
	[["lancer", "leaper"], ["bomber", "bomber"], ["shield", "shield"], ["flyer", "archer"], ["brute", "charger"], ["brute!", "bomber", "shield"]],
	[["flyer", "flyer"], ["charger"], ["golem", "golem"], ["wisp", "shaman"], ["charger", "flyer"], ["charger!", "golem", "flyer"]],
	[["assassin", "assassin"], ["leaper", "assassin"], ["lancer", "archer"], ["wisp", "wisp"], ["shaman", "shield"], ["assassin!", "leaper", "wisp"]],
	[["grunt", "leaper"], ["leaper", "flyer"], FOUR, ["golem", "shaman"], ["wisp", "shield"], ["golem!", "shaman", "shield"]],
]

## Enemy types an act prefers on top of the region's own (EnemyData.THEMES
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
	return _chapter(stage).boss


static func boss_title(stage: int) -> String:
	return _chapter(stage).title


static func boss_line(stage: int) -> String:
	return _chapter(stage).line


## Banner text when the boss reaches phase 2 or 3.
static func boss_phase_line(stage: int, phase: int) -> String:
	var c := _chapter(stage)
	if phase >= 3:
		return c.get("p3", "Die Leere bäumt sich im Echo auf!")
	return c.get("p2", "Das Echo wird stärker!")


## Line under "STAGE N GESCHAFFT".
static func victory_line(stage: int) -> String:
	return _chapter(stage).win


## ---- Erinnerungssplitter -------------------------------------------------
## Every Leerenkristall on a sky tower shows one memory: [source, line].
## One list per act (the endless epilogue has its own), so a crystal never
## gives away more than the act has already told.
const MEMORIES := [
	[
		["Vaels Übungsbuch", "„Erste Lektion: Die Klinge schützt. Wer nur zerschneidet, hat sie nie verstanden.“"],
		["Kinderreim aus Ascheheim", "„Vier Steine hält der Himmel fest, damit er uns in Ruhe lässt.“"],
		["Korrags Logbuch", "„Nebel seit drei Tagen. Die Mannschaft spricht nicht mehr. Sie sieht mich nur an.“"],
		["Ordensregel, Tafel 1", "„Ein Wächter fragt nicht, was hinter dem Siegel liegt.“"],
		["Sarukhs Notizen", "„Die Sonne wird jedes Jahr ein wenig schwächer. Niemand im Orden will es messen.“"],
		["Rens Zettel im Tempel", "„Wenn du das liest, bin ich Vael gefolgt. Übt weiter. Der Tee steht im Schrank.“"],
	],
	[
		["Vaels Brief, nie abgeschickt", "„Ich habe die Tafel gesehen. Ich gehe, bevor sie die Namen laut vorlesen.“"],
		["Korrags Logbuch, lose Seite", "„Das Siegel wird gefüttert. Ich habe geschworen, es nie aufzuschreiben. Hier steht es.“"],
		["Chronik des Ordens", "„Jahr 412: Wächterin Imra geht in den Stein. Das Siegel hält wieder.“"],
		["Chronik des Ordens", "„Jahr 980: Wächter Tavin geht in den Stein. Er war sechzehn.“"],
		["Sarukhs Notizen", "„Ich könnte das Licht im Stein nehmen und selbst zum Siegel werden. Nur ich. Kein Kind.“"],
		["Rens Zettel im Tempel", "„Ich habe die Tafel abgewischt. Die Tinte kommt jede Nacht zurück.“"],
	],
	[
		["Lihins Erinnerung", "Ein Himmel ohne Riss. Vier Schüler lachen über etwas, das längst vergessen ist."],
		["Lihins Erinnerung", "„Sie lässt sich nicht töten. Aber sie lässt sich tragen. Dann trage ich sie eben.“"],
		["Lihins Erinnerung", "Vier Schüler bauen vier Steine. Keiner von ihnen weint, bis sie fertig sind."],
		["Lihins Erinnerung", "„Flickt das Siegel nicht. Wenn es bricht, lasst mich gehen.“ Niemand hat es aufgeschrieben."],
		["Lihins Erinnerung", "Tausend Jahre Dunkel. Jede Generation eine neue Stimme im Stein, die Angst hat."],
		["Lihins Erinnerung", "Ein Name, immer wieder rückwärts geflüstert, bis er klingt wie ein Kaiser."],
	],
	[
		["Lihin", "„Ich hatte vergessen, wie Wind sich anfühlt. Er ist lauter, als ich dachte.“"],
		["Vael, am Wachfeuer", "„Erste Lektion, neu: Niemand geht allein. Die alte streiche ich.“"],
		["Korrag, am Wachfeuer", "„Ein Feuer hüten ist wie Wache schieben. Nur wärmer. Ich beschwere mich nicht.“"],
		["Sarukh, am Wachfeuer", "„Ich wollte das Licht für mich allein. Geteilt brennt es länger. Ärgerlich.“"],
		["Ren, am Wachfeuer", "„Die Tafel bleibt leer. Ich sehe jede Nacht nach.“"],
		["Stimme aus dem Stein", "„Danke.“ Dann noch eine. Und noch eine. Tausend Jahre Namen, die endlich gehen dürfen."],
	],
]
const MEMORIES_ETERNAL := [
	["Schülerheft im Waldtempel", "„Heute gelernt: Was das Siegel ist, wer es gebaut hat, und was es gekostet hat.“"],
	["Lihin, im Unterricht", "„Die Leere ist nicht böse. Sie ist hungrig. Das ist schlimmer, aber man kann es verstehen.“"],
	["Korrags Logbuch, neue Seite", "„Klare Sicht. Mannschaft vollzählig. Alle haben ein Gesicht.“"],
	["Wandspruch in Ascheheim", "„Hier brennt ein Feuer. Lass es nicht ausgehen.“"],
	["Sarukhs Notizen", "„Die Sonne wird stärker. Diesmal habe ich es gemessen.“"],
	["Rens Zettel im Tempel", "„Der Tee steht immer noch im Schrank. Bedient euch.“"],
]


## Memory shown by crystal number `index` of a stage: [source, line].
static func memory(stage: int, index: int) -> Array:
	var list: Array = MEMORIES_ETERNAL if is_eternal(stage) else MEMORIES[act(stage) - 1]
	return list[(_region(stage) + index * 2 + (watch(stage) - 1 if is_eternal(stage) else 0)) % list.size()]


## ---- Look and bosses that follow the story -------------------------------

## Act IV: the void rebuilds the regions from memory, and gets them wrong.
static func is_warped(stage: int) -> bool:
	return act(stage) == 4


## A watchfire stands in the boss arena of the four regions from act IV on.
## "" = none, "unlit" = lit by beating the boss, "lit" = burns from the start.
static func watchfire(stage: int) -> String:
	if act(stage) < 4 or _region(stage) == REGIONS - 1:
		return ""
	return "lit" if is_eternal(stage) else "unlit"


static func keeper(stage: int) -> String:
	return ETERNAL[_region(stage)].keeper


## How the boss looks beyond its archetype:
## "cracked" (Nihil's mask breaks in the last phase), "lihin" (her face and
## light show through), "namenlos" (the void itself, own body), "zerrbild"
## (the void's bad copy of a master), "" = as always.
static func boss_form(stage: int) -> String:
	var last := _region(stage) == REGIONS - 1
	match act(stage):
		2:
			return "cracked" if last else ""
		3:
			return "lihin" if last else ""
		4:
			return "namenlos" if last else "zerrbild"
	return ""
