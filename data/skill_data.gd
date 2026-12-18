class_name SkillData
## Everything about the level-up system lives here as plain data:
## paths, active skills (K / L), upgrade cards, evolutions (U) and fusions.
## To add a new upgrade, append an entry to UPGRADES. No other code needed
## for passives; actives and flags are handled in scripts/player/skills.gd.

## The four affinities. Colors are used for cards, auras and the HUD.
const PATHS := {
	"sword":     {"name": "Pfad des Schwertes", "short": "Schwert",  "color": Color(0.85, 0.2, 0.25), "universe": "Bleach"},
	"energy":    {"name": "Pfad der Energie",   "short": "Energie",  "color": Color(1.0, 0.8, 0.2),  "universe": "Dragon Ball"},
	"technique": {"name": "Pfad der Technik",   "short": "Technik",  "color": Color(1.0, 0.5, 0.15), "universe": "Naruto"},
	"power":     {"name": "Pfad der Kraft",     "short": "Kraft",    "color": Color(0.35, 0.6, 1.0), "universe": "One Piece"},
}

## Base values of every stat an upgrade can change (player_data.gd holds the
## core resources; these are the build-related multipliers/bonuses).
const BASE_STATS := {
	"damage_mult": 1.0,
	"attack_speed": 1.0,
	"crit_chance": 0.10,
	"crit_multiplier": 1.75,
	"reach_mult": 1.0,
	"aura_damage": 0.0,         # Reiatsu pressure: damage/sec to nearby enemies
	"energy_regen_mult": 1.0,
	"explosion_mult": 1.0,
	"knockback_mult": 1.0,
	"cooldown_reduction": 0.0,  # 0.3 = 30 % shorter cooldowns
	"move_speed_mult": 1.0,
	"dodge": 0.0,
	"multi_hit": 0.0,           # chance for an extra half-damage hit
	"lifesteal": 0.0,
	"stun_chance": 0.0,
	"magnet": 130.0,            # XP orb pickup radius
	"clone_count": 2,
}

## Active skills. cost = energy, cd = cooldown in seconds.
const SKILLS := {
	# --- K slot ---
	"energy_shot":  {"slot": "K", "name": "Energie-Schuss", "cost": 10.0, "cd": 0.35, "damage": 9},
	"getsuga":      {"slot": "K", "name": "Getsuga Tensho", "cost": 22.0, "cd": 0.8, "damage": 28},
	"kamehameha":   {"slot": "K", "name": "Ki-Blast / Kamehameha", "cost": 8.0, "cd": 0.25, "damage": 10,
					 "charge_cost": 30.0, "charge_time": 1.0, "beam_damage": 75},
	"rasengan":     {"slot": "K", "name": "Rasengan", "cost": 20.0, "cd": 0.9, "damage": 6, "explode_damage": 22},
	"getsuga_kamehameha": {"slot": "K", "name": "Getsuga-Kamehameha", "cost": 35.0, "cd": 1.2, "damage": 90},
	# --- L slot ---
	"shockwave":    {"slot": "L", "name": "Druckwelle", "cost": 15.0, "cd": 1.2, "damage": 8, "radius": 110.0},
	"aura_burst":   {"slot": "L", "name": "Aura-Schub", "cost": 20.0, "cd": 1.5, "damage": 16, "radius": 170.0},
	"clones":       {"slot": "L", "name": "Schattendoppelgänger", "cost": 30.0, "cd": 6.0, "damage": 7, "duration": 7.0},
	"haoshoku":     {"slot": "L", "name": "Königshaki", "cost": 35.0, "cd": 7.0, "damage": 6, "radius": 480.0, "stun": 2.2},
}

## Upgrade cards.
##   kind: passive  -> adds `stats` per level (up to max)
##         active   -> puts `skill` into its K or L slot
##         modifier -> sets `flag` (Shunpo, Rüstungshaki ...)
##         evolution-> unlocks `mode` for U; needs `requires` path levels
##         fusion   -> sets `flag`; needs two paths at level 2 (rare card)
const UPGRADES := [
	# ---------------- A. Schwert (Bleach) ----------------
	{"id": "sword_speed", "path": "sword", "kind": "passive", "max": 3,
	 "name": "Flinke Klinge", "desc": "+15 % Angriffstempo", "stats": {"attack_speed": 0.15}},
	{"id": "sword_crit", "path": "sword", "kind": "passive", "max": 3,
	 "name": "Kritische Klinge", "desc": "+8 % Krit-Chance", "stats": {"crit_chance": 0.08}},
	{"id": "sword_reach", "path": "sword", "kind": "passive", "max": 3,
	 "name": "Lange Klinge", "desc": "+15 % Schwertreichweite", "stats": {"reach_mult": 0.15}},
	{"id": "sword_pressure", "path": "sword", "kind": "passive", "max": 3,
	 "name": "Reiatsu-Druck", "desc": "Nahe Gegner nehmen 5 Schaden/Sek.", "stats": {"aura_damage": 5.0}},
	{"id": "getsuga", "path": "sword", "kind": "active", "skill": "getsuga", "max": 1,
	 "name": "Getsuga Tensho", "desc": "K: Sichelwelle, durchschlägt Gegner"},
	{"id": "shunpo", "path": "sword", "kind": "modifier", "flag": "shunpo", "max": 1,
	 "name": "Shunpo", "desc": "Dash: weiter, kürzerer Cooldown, schneidet durch Gegner"},

	# ---------------- B. Energie (Dragon Ball) ----------------
	{"id": "energy_max", "path": "energy", "kind": "passive", "max": 3,
	 "name": "Ki-Reserve", "desc": "+25 max. Energy", "stats": {"max_energy": 25.0}},
	{"id": "energy_regen", "path": "energy", "kind": "passive", "max": 3,
	 "name": "Ki-Fluss", "desc": "+40 % Energy-Regeneration", "stats": {"energy_regen_mult": 0.4}},
	{"id": "energy_radius", "path": "energy", "kind": "passive", "max": 3,
	 "name": "Große Explosion", "desc": "+25 % Explosionsradius", "stats": {"explosion_mult": 0.25}},
	{"id": "energy_knockback", "path": "energy", "kind": "passive", "max": 3,
	 "name": "Wucht", "desc": "+30 % Rückstoß, +5 % Schaden", "stats": {"knockback_mult": 0.3, "damage_mult": 0.05}},
	{"id": "kamehameha", "path": "energy", "kind": "active", "skill": "kamehameha", "max": 1,
	 "name": "Kamehameha", "desc": "K: Antippen = Ki-Blast, Halten = Laserstrahl"},
	{"id": "aura_burst", "path": "energy", "kind": "active", "skill": "aura_burst", "max": 1,
	 "name": "Aura-Schub", "desc": "L: Explosion um dich, wirft Projektile zurück"},

	# ---------------- C. Technik (Naruto) ----------------
	{"id": "tech_cooldown", "path": "technique", "kind": "passive", "max": 3,
	 "name": "Fingerzeichen", "desc": "-12 % Cooldowns", "stats": {"cooldown_reduction": 0.12}},
	{"id": "tech_speed", "path": "technique", "kind": "passive", "max": 3,
	 "name": "Ninja-Tempo", "desc": "+10 % Laufgeschwindigkeit", "stats": {"move_speed_mult": 0.10}},
	{"id": "tech_dodge", "path": "technique", "kind": "passive", "max": 3,
	 "name": "Tausch-Jutsu", "desc": "+8 % Ausweichchance", "stats": {"dodge": 0.08}},
	{"id": "tech_multihit", "path": "technique", "kind": "passive", "max": 3,
	 "name": "Schattenhiebe", "desc": "+20 % Chance auf Extra-Treffer", "stats": {"multi_hit": 0.20}},
	{"id": "clones", "path": "technique", "kind": "active", "skill": "clones", "max": 1,
	 "name": "Schattendoppelgänger", "desc": "L: 2 Klone kämpfen kurz mit"},
	{"id": "rasengan", "path": "technique", "kind": "active", "skill": "rasengan", "max": 1,
	 "name": "Rasengan", "desc": "K: Wirbelkugel, Multi-Hit + Explosion"},

	# ---------------- D. Kraft & Haki (One Piece) ----------------
	{"id": "power_hp", "path": "power", "kind": "passive", "max": 3,
	 "name": "Eiserner Körper", "desc": "+25 max. HP", "stats": {"max_hp": 25.0}},
	{"id": "power_armor", "path": "power", "kind": "passive", "max": 3,
	 "name": "Haki-Panzer", "desc": "+8 % Schadensreduktion", "stats": {"armor": 0.08}},
	{"id": "power_lifesteal", "path": "power", "kind": "passive", "max": 3,
	 "name": "Lebenshunger", "desc": "3 % Lebensraub, +40 Essenz-Magnet", "stats": {"lifesteal": 0.03, "magnet": 40.0}},
	{"id": "power_stun", "path": "power", "kind": "passive", "max": 3,
	 "name": "Betäubungsschlag", "desc": "+10 % Chance auf Stun", "stats": {"stun_chance": 0.10}},
	{"id": "armament", "path": "power", "kind": "modifier", "flag": "armament", "max": 1,
	 "name": "Rüstungshaki", "desc": "3. Kombo-Treffer: doppelter Schaden, bricht Panzer"},
	{"id": "haoshoku", "path": "power", "kind": "active", "skill": "haoshoku", "max": 1,
	 "name": "Königshaki", "desc": "L: Druckwelle betäubt alle Gegner"},

	# ---------------- Evolutionen (U, ab Pfad-Stufe 3) ----------------
	{"id": "evo_bankai", "path": "sword", "kind": "evolution", "mode": "bankai", "max": 1, "requires": {"sword": 3},
	 "name": "BANKAI", "desc": "U: Reichweite, Tempo, schwarz-rote Schwertwellen"},
	{"id": "evo_ssj", "path": "energy", "kind": "evolution", "mode": "super_saiyan", "max": 1, "requires": {"energy": 3},
	 "name": "SUPER-SAIYAJIN", "desc": "U: Goldene Aura, +50 % Schaden, 3x Energy-Regen"},
	{"id": "evo_sage", "path": "technique", "kind": "evolution", "mode": "sage", "max": 1, "requires": {"technique": 3},
	 "name": "SAGE-MODUS", "desc": "U: Dauerklon, +25 % Krit, +30 % Tempo"},
	{"id": "evo_gear", "path": "power", "kind": "evolution", "mode": "gear", "max": 1, "requires": {"power": 3},
	 "name": "GEAR-MODUS", "desc": "U: Dampf, +60 % Schlagkraft, 60 HP-Schild"},

	# ---------------- Fusionen (2 Pfade auf Stufe 2) ----------------
	{"id": "fusion_gk", "path": "fusion", "kind": "fusion", "flag": "getsuga_kamehameha", "max": 1,
	 "requires": {"sword": 2, "energy": 2}, "paths": ["sword", "energy"],
	 "name": "Getsuga-Kamehameha", "desc": "K wird zum riesigen Schnitt-Strahl"},
	{"id": "fusion_hd", "path": "fusion", "kind": "fusion", "flag": "haki_clones", "max": 1,
	 "requires": {"technique": 2, "power": 2}, "paths": ["technique", "power"],
	 "name": "Haki-Doppelgänger", "desc": "Klone: Treffer betäuben, +50 % Schaden auf Betäubte"},
	{"id": "fusion_sr", "path": "fusion", "kind": "fusion", "flag": "shunpo_rasengan", "max": 1,
	 "requires": {"sword": 2, "technique": 2}, "paths": ["sword", "technique"],
	 "name": "Shunpo-Rasengan", "desc": "Dash endet mit einer Explosion"},
	{"id": "fusion_sg", "path": "fusion", "kind": "fusion", "flag": "super_gear", "max": 1,
	 "requires": {"energy": 2, "power": 2}, "paths": ["energy", "power"],
	 "name": "Super-Gear", "desc": "Dauer-Aura: stößt Gegner weg, regeneriert HP"},
]

## Fallback card when nothing else is available.
const HEAL_CARD := {"id": "heal", "path": "none", "kind": "heal", "max": 999,
	"name": "Senzu-Bohne", "desc": "+40 HP heilen"}

## Pick weights: evolutions show up often once unlocked, fusions are rare.
const WEIGHTS := {"passive": 1.0, "active": 1.2, "modifier": 1.0, "evolution": 2.5, "fusion": 0.7}

## Evolution modes (U). Values are added to the stats while active.
const MODES := {
	"overdrive":    {"name": "OVERDRIVE", "duration": 8.0, "color": Color(1, 1, 1),
					 "stats": {"damage_mult": 0.25}},
	"bankai":       {"name": "BANKAI", "duration": 12.0, "color": Color(0.7, 0.05, 0.1),
					 "stats": {"reach_mult": 0.4, "attack_speed": 0.3, "move_speed_mult": 0.2, "damage_mult": 0.2}},
	"super_saiyan": {"name": "SUPER-SAIYAJIN", "duration": 12.0, "color": Color(1.0, 0.85, 0.2),
					 "stats": {"damage_mult": 0.5, "energy_regen_mult": 2.0}},
	"sage":         {"name": "SAGE-MODUS", "duration": 12.0, "color": Color(1.0, 0.5, 0.1),
					 "stats": {"crit_chance": 0.25, "attack_speed": 0.3, "move_speed_mult": 0.3}},
	"gear":         {"name": "GEAR-MODUS", "duration": 12.0, "color": Color(1.0, 0.45, 0.55),
					 "stats": {"damage_mult": 0.6, "knockback_mult": 0.5, "move_speed_mult": 0.15}},
}

## XP needed for the next level.
static func xp_for_level(level: int) -> int:
	return 5 + level * 4


static func find(id: String) -> Dictionary:
	for u: Dictionary in UPGRADES:
		if u.id == id:
			return u
	return HEAL_CARD if id == "heal" else {}
