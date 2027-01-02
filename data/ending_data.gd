class_name EndingData
## Text of the ending after the last written stage (scripts/ui/ending.gd):
## closing scenes and credits. Same rules as StoryData: the heroes are
## "die Wacht", never "du" or "ihr", and nothing wraps (lines <= ~90
## characters).

## The stage whose boss leads to the ending.
const STAGE := 20

## One entry per picture. "art" picks what Ending draws behind the lines.
const SCENES := [
	{"art": "rift", "lines": [
		"Der Riss schließt sich. Zum ersten Mal seit tausend Jahren ist es still.",
		"Dann steht über Aurem ein einzelner Stern.",
		"Und noch einer."]},
	{"art": "souls", "lines": [
		"Aus den alten Siegelsteinen steigen Lichter auf. Eines für jede Generation.",
		"Imra. Tavin. Und alle, deren Namen an der Wand standen.",
		"Niemand muss mehr im Stein wachen."]},
	{"art": "fires", "lines": [
		"Fünf Feuer brennen: im Dorf, am Hafen, in der Wüste, im Wald und oben am Siegel.",
		"Lihin, Korrag, Sarukh und Ren hüten vier davon. Das fünfte hütet die Wacht.",
		"Im Riss blieb nur einer zurück. Niemand spricht seinen Namen."]},
	{"art": "lihin", "lines": [
		"Am Feuer von Ascheheim sitzt Lihin und zählt die neuen Sterne.",
		"„Morgen beginnt der Unterricht“, sagt sie. „Diesmal mit der ganzen Wahrheit.“"]},
	{"art": "watch", "lines": [
		"Die Leere ist nicht tot. Hinter dem Siegel wartet sie, hungrig wie immer.",
		"Aber vor dem Siegel steht jetzt jemand.",
		"Die Wacht."]},
]

## Credits: [heading, lines]. The game's name stands above them.
const CREDITS := [
	["Die Erste Wächterin", ["Lihin  ·  Schatten"]],
	["Die drei Meister", ["Korrag  ·  Kraft", "Sarukh  ·  Energie", "Ren  ·  Technik"]],
	["Gegen sie", ["Vael  ·  Schwert", "Das Namenlose"]],
	["Im Gedenken", ["Imra, Jahr 412", "Tavin, Jahr 980", "und alle Namen an der Wand"]],
	["Idee und Leitung", ["furiokoman"]],
	["Programm, Grafik, Musik und Texte", ["Entwickelt mit Claude"]],
	["Engine", ["Godot Engine, MIT-Lizenz", "© 2014 Godot Engine contributors", "© 2007–2014 Juan Linietsky, Ariel Manzur"]],
	["Aufgenommene Stimme", ["WelvynZPorterSamples, freesound.org (CC0)"]],
	["Körper, Fotos und Bewegungen", ["MakeHuman (CC0)", "Poly Haven (CC0)", "ambientCG (CC0)", "CMU Graphics Lab Motion Capture Database, mocap.cs.cmu.edu"]],
	["Schriften", ["DejaVu Fonts", "Noto Sans SC, SIL Open Font License 1.1"]],
	["", ["Niemand geht allein.", "Danke fürs Spielen!"]],
]
