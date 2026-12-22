class_name MasteryData
## What every mastery (Meisterung) unlocks on its way to level 100.
## By level 100 everything is unlocked; the levels go on forever after that
## and keep raising the numbers (damage, range, ... see SkillData).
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
		{"lvl": 55, "key": "armor", "name": "Ki-Rüstung", "desc": "Über 50 % Energie: 10 % weniger Schaden"},
		{"lvl": 65, "key": "overdrive", "name": "Innere Kraft", "desc": "Der Overdrive füllt sich 30 % schneller"},
		{"lvl": 75, "key": "surplus", "name": "Ki-Überschuss", "desc": "Über 80 % Energie: Skills +20 % Schaden"},
		{"lvl": 88, "key": "free_cast", "name": "Reine Energie", "desc": "20 % Chance, dass ein Skill nichts kostet"},
		{"lvl": 100, "key": "master", "name": "Grenzenlos", "desc": "Alle Evolutionen halten gut 40 % länger"},
	],
	"kamehameha": [
		{"lvl": 8, "key": "salvo", "name": "Ki-Salve", "desc": "Antippen schießt drei Ki-Blasts"},
		{"lvl": 20, "key": "", "name": "Super-Kamehameha", "desc": "x1,5 Schaden, heller und größer"},
		{"lvl": 32, "key": "burn", "name": "Nachglühen", "desc": "Der Strahl setzt Gegner in Brand"},
		{"lvl": 45, "key": "blast", "name": "Druckwelle", "desc": "Beim Abfeuern fliegen nahe Gegner weg"},
		{"lvl": 60, "key": "", "name": "10×-Kamehameha", "desc": "10-facher Schaden"},
		{"lvl": 75, "key": "homing", "name": "Lenk-Ki", "desc": "Ki-Blasts verfolgen Gegner"},
		{"lvl": 88, "key": "twin", "name": "Doppelstrahl", "desc": "Ein zweiter Strahl nach hinten (50 % Schaden)"},
		{"lvl": 100, "key": "", "name": "Göttliches Kamehameha", "desc": "20-facher Schaden"},
	],
	"getsuga": [
		{"lvl": 10, "key": "deflect", "name": "Klingenwind", "desc": "Die Sichel wirft Geschosse zurück"},
		{"lvl": 20, "key": "", "name": "Getsuga Jūjishō", "desc": "Gekreuzte Sicheln, x1,5 Schaden"},
		{"lvl": 32, "key": "twin", "name": "Doppelsichel", "desc": "Eine zweite Sichel folgt (40 % Schaden)"},
		{"lvl": 45, "key": "quick", "name": "Schnellziehen", "desc": "30 % kürzerer Cooldown"},
		{"lvl": 60, "key": "", "name": "Saigo no Getsuga", "desc": "Riesige Sichel, x3 Schaden"},
		{"lvl": 75, "key": "return", "name": "Rückkehr", "desc": "Die Sichel fliegt zurück und trifft noch einmal"},
		{"lvl": 88, "key": "breaker", "name": "Panzerschnitt", "desc": "Die Sichel bricht Blocks"},
		{"lvl": 100, "key": "", "name": "Mugetsu", "desc": "Schwarze Sichel, x5 Schaden"},
	],
	"rasengan": [
		{"lvl": 30, "key": "", "name": "Rasengan-Explosion", "desc": "Die Kugel explodiert am Ende"},
		{"lvl": 55, "key": "", "name": "Ōdama-Rasengan", "desc": "x1,5 größer und stärker"},
		{"lvl": 68, "key": "pull", "name": "Sog", "desc": "Zieht Gegner vor der Kugel an"},
		{"lvl": 78, "key": "chain", "name": "Kettenexplosion", "desc": "Explodiert zweimal, das zweite Mal größer"},
		{"lvl": 90, "key": "twin", "name": "Rasenrengan", "desc": "Zwei Kugeln auf einmal (die zweite 60 % Schaden)"},
		{"lvl": 100, "key": "", "name": "Chō-Ōdama-Rasengan", "desc": "Doppelt so groß, x3 Schaden"},
	],
	"haoshoku": [
		{"lvl": 10, "key": "fear", "name": "Einschüchtern", "desc": "Getroffene werden 3 Sekunden langsam"},
		{"lvl": 25, "key": "ward", "name": "Unantastbar", "desc": "Danach 1 Sekunde unverwundbar"},
		{"lvl": 40, "key": "breaker", "name": "Willensbrecher", "desc": "Blocks sind 3 Sekunden gebrochen"},
		{"lvl": 55, "key": "echo", "name": "Nachbeben", "desc": "Eine zweite Welle folgt (halb so stark)"},
		{"lvl": 70, "key": "drain", "name": "Kampfgeist", "desc": "Jeder Getroffene gibt Energie und Overdrive"},
		{"lvl": 85, "key": "heal", "name": "Eroberer", "desc": "Jeder Getroffene heilt 1 % HP (bis 10 %)"},
		{"lvl": 100, "key": "", "name": "Haki des Königs", "desc": "Schaltet auch Gegner auf deinem Level sofort aus, außer Bossen"},
	],
	"clones": [
		{"lvl": 90, "key": "burst", "name": "Explosive Klone", "desc": "Besiegte Klone explodieren"},
	],
	"super_saiyan": [
		{"lvl": 10, "key": "armor", "name": "Goldene Haut", "desc": "Verwandelt 15 % weniger Schaden"},
		{"lvl": 25, "key": "", "name": "Super-Saiyajin 2", "desc": "+100 % Schaden, schneller"},
		{"lvl": 35, "key": "aura", "name": "Brennende Aura", "desc": "Die Aura verletzt nahe Gegner"},
		{"lvl": 48, "key": "frenzy", "name": "Kampfrausch", "desc": "Jeder besiegte Gegner verlängert die Verwandlung"},
		{"lvl": 60, "key": "", "name": "Super-Saiyajin 3", "desc": "+180 % Schaden, läuft schneller ab"},
		{"lvl": 75, "key": "calm", "name": "Ruhige Kraft", "desc": "SSJ und SSJ2 halten gut 40 % länger"},
		{"lvl": 88, "key": "rage", "name": "Zorn", "desc": "Verwandelt unter 30 % HP: +50 % Schaden"},
		{"lvl": 100, "key": "", "name": "Super-Saiyajin Blue", "desc": "+260 % Schaden"},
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
		for a: Array in SkillData.CLONE_ABILITIES:
			if int(a[0]) > 0:
				out.append({"lvl": int(a[0]), "name": "Klone können", "desc": SkillData.clone_ability_text(a, can_fly)})
	out.sort_custom(func(a, b) -> bool: return a.lvl < b.lvl)
	return out
