class_name VillageData
## The village in Ascheheim: who lives there from when on, what they say, and
## the map. scripts/world/village.gd sets it up, ui/village_screen.gd shows the
## conversations and shops.
##
## Rule for the texts: nobody calls the hero "du", he is "die Wacht" (as in
## docs/STORY.md). Nothing is told before the act that reveals it: an answer
## belongs to the act the player has REACHED (Economy.act).
##
## A person:
##   from  : appears once this stage has been reached (1 = from the start)
##   until : ... and is gone again from this stage on
##   x     : place, walk = strolls that far to both sides
##   shop  : what the conversation offers: healer, mill, forge, smith, echo
##   look  : see scripts/world/villager.gd
##   hello : first line, another one each time
##   ask   : [question, [answer per act 1..5]]; fewer answers = the last one stays

const START := 240.0
const GATE := 2700.0
const LENGTH := 2900.0
const FIRE := 460.0

const PEOPLE := [
	{"id": "mira", "name": "Mira", "role": "Die große Eule", "from": 1, "x": 330.0, "look": {"kind": "owl"},
		"hello": ["Mira plustert sich auf und schuhut leise.", "Mira legt den Kopf schief. Fast ganz herum.", "Mira schließt die Augen und lässt sich kraulen."],
		"ask": [["Danke fürs Retten.", ["Sie zupft einmal am Mantel der Wacht. Es ist alles noch da."]],
			["Woher kommt Mira?", ["Sie saß am Morgen nach dem Riss auf dem Brunnen. Seitdem geht sie nicht mehr weg.", "An ihrem Bein hängt ein alter Ring mit dem Zeichen des Ordens.", "Im Ring steht ein Name, aber er ist abgewetzt. Er beginnt mit L.", "Seit Lihin da war, sitzt Mira manchmal die ganze Nacht am Wachfeuer."]]]},
	{"id": "oda", "name": "Oda", "role": "Die Dorfälteste", "from": 1, "x": 560.0,
		"look": {"coat": Color(0.45, 0.32, 0.42), "hair": Color(0.88, 0.88, 0.92), "style": "bun", "bent": true, "item": "stick"},
		"hello": ["Setz ab, Wacht. Das Feuer reicht für alle.", "Da ist ja die Wacht. Und noch an einem Stück.", "Die Suppe ist dünn, aber sie ist heiß."],
		"ask": [["Wie geht es dem Dorf?", ["Es steht noch. Das ist mehr, als ich in jener Nacht gedacht hätte.", "Zwei neue Dächer in einer Woche! Die Leere mag keine neuen Dächer.", "Die Kinder spielen wieder draußen. Vor einem Monat hätte ich das keinem geglaubt.", "Der Himmel ist schwarz, aber die Öfen brennen. Wir bleiben.", "Es riecht nach Brot statt nach Rauch. So muss ein Dorf riechen."]],
			["Was gibt es Neues?", ["Am Hafen liegt eine Flotte ohne Gesichter, sagen sie. Mir reicht der Ärger hier.", "Die Masken haben Sprünge, heißt es. Und es spricht jemand dahinter.", "Man erzählt, unter der letzten Maske sei eine Frau. Älter als ich, stell sich das einer vor.", "Hütten, die auf dem Kopf stehen! Als hätte jemand Ascheheim aus dem Gedächtnis gemalt.", "Sterne. Meine Großmutter hat davon erzählt, und ich habe sie für eine Lügnerin gehalten."]],
			["Wer war Vael für das Dorf?", ["Unser Meister. Er hat hier jedes Kind das Fallen gelehrt. Und das Aufstehen.", "Ich habe seine Stimme im Rauch gehört. Das war nicht der Mann, den ich kannte.", "Etwas an seiner Geschichte stimmt nicht. Für so etwas habe ich ein Ohr.", "Ein Verräter. Und ich habe ihm jeden Winter Suppe gebracht.", "Seinen Namen sagt hier keiner mehr. Den Rest soll der Riss behalten."]]]},
	{"id": "tilo", "name": "Tilo", "role": "Will später Wächter werden", "from": 1, "x": 690.0, "walk": 90.0,
		"look": {"coat": Color(0.3, 0.5, 0.55), "hair": Color(0.72, 0.42, 0.2), "size": 0.66, "item": "wood"},
		"hello": ["Die Wacht! Die echte Wacht!", "Ich habe heute schon dreimal gegen den Brunnen gewonnen!", "Pssst. Ich bin gerade ein Schatten."],
		"ask": [["Was übst du da?", ["Den Leerenschnitt! Bisher schneidet er nur Luft. Und einmal die Wäscheleine.", "Jetzt den Doppelsprung. Der erste Sprung klappt schon richtig gut.", "Klone! Meine Schwester sagt, sie sieht nur einen Tilo. Sie schaut nicht genau hin.", "Nicht wegzulaufen. Oda sagt, das ist die schwerste Lektion.", "Alle fünf Pfade. Bis zum Winter bin ich fertig, glaube ich."]],
			["Hast du keine Angst?", ["Doch. Aber Mira passt auf, und die sieht im Dunkeln.", "Nur nachts. Und ein bisschen morgens.", "Weniger als früher. Wächter haben auch Angst, sagt Oda, sie gehen nur trotzdem.", "Nein! Na ja. Der schwarze Himmel ist schon gemein.", "Jetzt nicht mehr. Jetzt gibt es ja Sterne."]]]},
	{"id": "ilka", "name": "Ilka", "role": "Heilerin", "from": 1, "x": 930.0, "shop": "healer",
		"look": {"coat": Color(0.42, 0.62, 0.45), "hair": Color(0.3, 0.18, 0.14), "style": "braid", "apron": true, "item": "bottle"},
		"hello": ["Hinsetzen, Ärmel hoch. Ach, die Wacht. Dann nur Ärmel hoch.", "Der Trank schmeckt scheußlich. Daran merkt man, dass er wirkt.", "Schon wieder Brandlöcher im Mantel? Ich heile, ich nähe nicht."],
		"ask": [["Was ist in den Tränken?", ["Aschekraut, Quellwasser und Glutsplitter. Und Honig, sonst trinkt es keiner.", "Seit der Hafen frei ist, auch Seetang. Es ist nicht besser geworden.", "Ein Tropfen Sonnenöl aus der Wüste. Bitte nicht in der Nähe von Feuer niesen.", "Alles, was noch wächst. Viel ist das unter diesem Himmel nicht.", "Honig. Fast nur noch Honig. Es hat sich ja niemand mehr beschwert, der lebt."]],
			["Wie geht es den Verletzten?", ["Drei schlafen, zwei schimpfen. Wer schimpft, wird gesund.", "Einer hatte schon eine halbe Maske im Gesicht. Er hat gestern wieder gelacht.", "Die Betten sind leer. Ich habe vor Schreck durchgezählt.", "Sie fragen alle dasselbe: Ob die Wacht wiederkommt. Ich sage immer ja.", "Der letzte ist heute nach Hause gegangen. Ich habe das Schild umgedreht: geschlossen."]]]},
	{"id": "jorun", "name": "Jorun", "role": "Müllerin und Tüftlerin", "from": 1, "x": 1330.0, "shop": "mill",
		"look": {"coat": Color(0.62, 0.5, 0.34), "hair": Color(0.85, 0.66, 0.35), "style": "short", "apron": true, "item": "wrench"},
		"hello": ["Finger weg vom Zahnrad! Ach so, die Wacht. Trotzdem Finger weg.", "Hört sich das gesund an? Für mich hört sich das gesund an.", "Früher habe ich Mehl gemahlen. Splitter stauben weniger."],
		"ask": [["Wie funktioniert die Mühle?", ["Fällt eine Horde Masken, zittert die Glut im Boden. Das Zittern dreht das Rad. Fertig.", "Je mehr die Wacht kämpft, desto schneller dreht sie. Steht die Wacht, steht das Rad.", "Ganz ehrlich? Beim dritten Rad habe ich aufgehört zu rechnen.", "Unter dem schwarzen Himmel läuft sie besser denn je. Das macht mir fast Sorgen.", "Wie eine Mühle. Nur dass der Wind aus lauter besiegten Masken besteht."]],
			["Was wird als Nächstes gebaut?", ["Ein Schmelzofen, sobald jemand Eisen bringt. Die Steine habe ich schon gestapelt.", "Ein Speicher für Echos. Klingt verrückt, darum fange ich heute an.", "Größere Räder. Es gibt immer größere Räder.", "Etwas, das leuchtet. Das Dorf braucht gerade etwas, das leuchtet.", "Einen Backofen. Nur einen Backofen. Herrlich."]]]},
	{"id": "pim", "name": "Pim", "role": "Lehrling am Schmelzofen", "from": 2, "x": 1590.0, "shop": "forge",
		"look": {"coat": Color(0.55, 0.38, 0.3), "hair": Color(0.9, 0.72, 0.42), "size": 0.88, "apron": true, "item": "hammer"},
		"hello": ["Vorsicht, heiß! Das hier auch. Und das da auch.", "Heute ist noch nichts explodiert. Fast nichts.", "Eisen rein, Klinge raus. Dazwischen bete ich."],
		"ask": [["Kann Pim das schon?", ["Schwerter ja. Handschuhe ja. Suppe nein.", "Der Ofen und ich haben uns geeinigt. Er wird heiß, ich bleibe weg.", "Meine erste Klinge hängt bei Oda in der Küche. Sie schneidet damit Rüben. Ehre!", "Unter diesem Himmel ist der Ofen das Hellste weit und breit. Ich lasse ihn an.", "Brann hat gestern genickt. Genickt! Ich habe es mir aufgeschrieben."]],
			["Was braucht der Ofen?", ["Glutstahl. Den tragen die Starken unter den Masken, und ihre Anführer erst recht.", "Tiefeneisen vom Hafen wird härter. Es zischt nur so beleidigt.", "Sonnenglas! Man darf es nur nicht fallen lassen. Das weiß ich jetzt.", "Zeit. Und dass die Wacht unterwegs ein paar Horden umwirft, das heizt ihn an."]]]},
	{"id": "brann", "name": "Brann", "role": "Schmied", "from": 4, "x": 2030.0, "shop": "smith",
		"look": {"coat": Color(0.36, 0.28, 0.26), "hair": Color(0.2, 0.15, 0.14), "style": "bald", "beard": true, "apron": true, "size": 1.12, "item": "hammer"},
		"hello": ["Hm. Zeig die Klinge. Hm. Das geht besser.", "Gutes Eisen lügt nicht. Leute schon.", "Leise. Der Stahl hört zu."],
		"ask": [["Woher kommt Brann?", ["Aus der Sonnenfeste. Als die Sonne ausging, gingen auch die Essen aus.", "Aus der Sonnenfeste. Zurück will ich noch nicht, hier wird mehr gebraucht.", "Aus der Sonnenfeste. Dort schmieden sie jetzt Löffel. Schöne Löffel.", "Das weiß der schwarze Himmel selbst nicht mehr. Aber der Amboss weiß es.", "Von hier. Das habe ich gestern beschlossen."]],
			["Was macht eine gute Waffe aus?", ["Die Hand, die sie hält. Die Hälfte vom Rest bin ich.", "Dass man sie weglegen kann.", "Geduld. Jeder Schlag zu viel ist einer zu viel.", "Dass sie am Ende noch ganz ist. Und der Mensch auch."]]]},
	{"id": "sefa", "name": "Sefa", "role": "Schülerin aus dem Waldtempel", "from": 6, "x": 2400.0, "shop": "echo",
		"look": {"coat": Color(0.52, 0.25, 0.28), "hair": Color(0.1, 0.1, 0.14), "style": "tail", "item": "scroll"},
		"hello": ["Hört die Wacht das auch? Der Stein summt.", "Jeder Schlag hinterlässt ein Echo. Man muss es nur auffangen.", "Bitte leise. Er ist gerade beim Zählen."],
		"ask": [["Was speichert der Stein?", ["Übung.", "Einen Teil von allem, was die Wacht im Kampf lernt. Der größte Teil bleibt immer im Körper.", "Erinnerungen von Händen und Füßen. Der Kopf vergisst zu viel.", "Auch das, was die Leere vergessen machen will. Darum ist er mir jetzt so wichtig.", "Alles, was die nächsten Schüler einmal brauchen."]],
			["Wie war es im Tempel?", ["Still.", "Still. Dann kam die Nacht, und die Schatten sind ohne ihre Leute gegangen.", "Leer. Nur nachts übt in der Halle jemand, und es klingt wie Meister Ren.", "Er steht kopf, sagen die Boten. Ich hoffe, das ist nur der falsche Tempel.", "Laut! Dreißig neue Schüler. Es ist wunderbar."]]]},
	{"id": "korrag", "name": "Korrag", "role": "Meister der Kraft", "from": 16, "x": 1035.0,
		"look": {"coat": Color(0.16, 0.3, 0.45), "hair": Color(0.2, 0.42, 0.36), "beard": true, "hat": "captain", "size": 1.22},
		"hello": ["Ha! Festen Boden mag ich nicht. Aber die Suppe ist gut.", "Die Wacht! Steht wie ein Mast. So gehört sich das."],
		"ask": [["Wie ist es ohne Maske?", ["Leicht. Und laut. Ich hatte vergessen, wie laut Möwen sind."]],
			["Ein Rat für den Kampf?", ["Wenn die Flut kommt, nicht schieben. Stehen. Die Flut wird zuerst müde."]]]},
	{"id": "sarukh", "name": "Sarukh", "role": "Meister der Energie", "from": 16, "x": 1845.0,
		"look": {"coat": Color(0.85, 0.62, 0.25), "style": "bald", "skin": Color(0.62, 0.42, 0.3), "sash": Color(0.95, 0.9, 0.75), "size": 1.1},
		"hello": ["Ich habe das Licht einmal gestohlen. Heute trage ich Lampen.", "Die Sonne und ich haben uns ausgesprochen."],
		"ask": [["Bereut Sarukh etwas?", ["Jeden Morgen, bis die Sonne aufgeht. Danach gibt es zu tun."]],
			["Ein Rat für den Kampf?", ["Energie ist wie Wasser in der Wüste. Wer sie hütet, muss nie um sie kämpfen."]]]},
	{"id": "ren", "name": "Ren", "role": "Meister der Technik", "from": 16, "x": 2210.0,
		"look": {"coat": Color(0.3, 0.42, 0.28), "hair": Color(0.2, 0.2, 0.22), "hat": "cone", "sash": Color(0.65, 0.2, 0.2)},
		"hello": ["Die Wacht geht leiser als früher. Gut.", "Ich zähle die Schatten im Dorf. Es sind genau so viele wie Leute. Gut so."],
		"ask": [["Woran denkt Ren?", ["An den Tag, an dem die junge Wacht zum Orden kam. Sie hat zuerst nach dem Essen gefragt."]],
			["Ein Rat für den Kampf?", ["Wer nur einen Pfad übt, dem kann man ihn versperren. Alle fünf versperrt niemand."]]]},
	{"id": "lihin", "name": "Lihin", "role": "Die Erste Wächterin", "from": 16, "x": 2540.0,
		"look": {"coat": Color(0.9, 0.9, 0.98), "hair": Color(0.95, 0.95, 1.0), "style": "long", "sash": Color(0.6, 0.5, 0.9), "glow": Color(0.8, 0.75, 1.0)},
		"hello": ["Tausend Jahre, und es riecht immer noch nach Holzfeuer.", "Sie backen hier Brot mit Körnern. Zu meiner Zeit gab es nur Brot mit Steinen."],
		"ask": [["Wie fühlt sich Freiheit an?", ["Wie ein Zimmer, in dem man das Fenster wiederfindet."]],
			["Kennt Lihin Mira?", ["Es gab einmal eine Eule, die mich jeden Abend nach Hause gebracht hat. Es kann nicht dieselbe sein. Oder?"]]]},
]

const GATE_TEXT := "Aufbrechen"


static func person(id: String) -> Dictionary:
	for p: Dictionary in PEOPLE:
		if p.id == id:
			return p
	return {}


static func here(p: Dictionary) -> bool:
	return GameState.best_stage >= int(p.from) and GameState.best_stage < int(p.get("until", 1 << 30))


static func answer(q: Array) -> String:
	return q[1][mini(Economy.act(), q[1].size()) - 1]


## Always the same place, only more houses with time. Format of MapGen.
static func layout() -> Dictionary:
	var roofs: Array = [Rect2(760, -158, 260, 18)]
	if GameState.best_stage >= 4:
		roofs.append(Rect2(1890, -164, 280, 18))
	if GameState.best_stage >= 6:
		roofs.append(Rect2(1440, -140, 170, 18))
	return {
		"length": LENGTH, "bottom": 700.0, "start": Vector2(START, 0.0),
		"ground": [{"x0": 0.0, "x1": LENGTH, "y": 0.0}],
		"platforms": roofs, "kinds": roofs.map(func(_r: Rect2) -> String: return "plat"),
		"pieces": [], "arenas": [], "waves": [], "boss_at": INF, "shards": [], "movers": [], "zones": [], "mechanic": "",
	}


## What the banner says on arrival.
static func arrival() -> String:
	if GameState.best_stage <= 1:
		return "Drei Dächer, ein Feuer, und alle rücken zusammen"
	return ["Hinter jedem Fenster brennt wieder Licht", "Zwischen den Ruinen wird gehämmert", "Das Dorf hat einen neuen Namen für die Wacht: Nachbar", "Schwarzer Himmel, helle Fenster", "Brot, Kinderlachen und ein warmer Ofen"][Economy.act() - 1]
