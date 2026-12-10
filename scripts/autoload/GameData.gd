extends Node

# Valkyrie Echo — Original Fantasy RPG Data & Combat Formulas

const ELEMENTS := ["Neutral", "Water", "Earth", "Fire", "Wind", "Poison", "Holy", "Shadow", "Ghost", "Undead"]
const SIZES := ["Small", "Medium", "Large"]
const RACES := ["Formless", "Plant", "Brute", "Insect", "Demi-Human", "Undead", "Demon"]

# Attack Element -> Defender Element multiplier (Level 1 defender table)
const ELEMENT_TABLE := {
	"Neutral": {"Neutral": 1.0, "Water": 1.0, "Earth": 1.0, "Fire": 1.0, "Wind": 1.0, "Poison": 1.0, "Holy": 1.0, "Shadow": 1.0, "Ghost": 0.25, "Undead": 1.0},
	"Water":   {"Neutral": 1.0, "Water": 0.25, "Earth": 1.0, "Fire": 1.5, "Wind": 0.9, "Poison": 1.0, "Holy": 0.75, "Shadow": 1.0, "Ghost": 1.0, "Undead": 1.0},
	"Earth":   {"Neutral": 1.0, "Water": 1.0, "Earth": 1.0, "Fire": 0.5, "Wind": 1.5, "Poison": 1.25, "Holy": 0.75, "Shadow": 1.0, "Ghost": 1.0, "Undead": 0.5},
	"Fire":    {"Neutral": 1.0, "Water": 0.5, "Earth": 1.5, "Fire": 0.25, "Wind": 1.0, "Poison": 1.0, "Holy": 0.75, "Shadow": 1.0, "Ghost": 1.0, "Undead": 1.25},
	"Wind":    {"Neutral": 1.0, "Water": 1.75, "Earth": 0.5, "Fire": 1.0, "Wind": 0.25, "Poison": 1.0, "Holy": 0.75, "Shadow": 1.0, "Ghost": 1.0, "Undead": 1.0},
	"Holy":    {"Neutral": 1.0, "Water": 1.0, "Earth": 1.0, "Fire": 1.0, "Wind": 1.0, "Poison": 1.0, "Holy": 0.0, "Shadow": 1.25, "Ghost": 1.0, "Undead": 1.5},
	"Shadow":  {"Neutral": 1.0, "Water": 1.0, "Earth": 1.0, "Fire": 1.0, "Wind": 1.0, "Poison": 0.5, "Holy": 1.25, "Shadow": 0.0, "Ghost": 1.0, "Undead": 0.0},
}

const WEAPON_SIZE_MOD := {
	"dagger": {"Small": 1.0, "Medium": 0.75, "Large": 0.5},
	"katar":  {"Small": 0.85, "Medium": 1.0, "Large": 0.85},
	"sword":  {"Small": 0.75, "Medium": 1.0, "Large": 0.75},
	"twohand":{"Small": 0.75, "Medium": 0.75, "Large": 1.0},
	"axe":    {"Small": 0.65, "Medium": 0.85, "Large": 1.0},
	"mace":   {"Small": 0.85, "Medium": 1.0, "Large": 1.0},
	"staff":  {"Small": 1.0, "Medium": 1.0, "Large": 1.0},
	"bow":    {"Small": 1.0, "Medium": 1.0, "Large": 0.75},
}

const CLASSES := {
	"novice": {
		"name": "Novice", "hp_mult": 1.0, "sp_mult": 1.0, "base_aspd": 156.0, "range": 2.1,
		"sprite": "res://assets/sprites/player/novice.png",
		"normal": "res://assets/sprites/player/novice_normal.png",
		"skills": ["first_aid"],
		"job_bonus": {"str": 1, "agi": 1, "vit": 1, "int": 1, "dex": 1, "luk": 1},
	},
	"swordsman": {
		"name": "Swordsman", "hp_mult": 1.55, "sp_mult": 0.9, "base_aspd": 158.0, "range": 2.35,
		"sprite": "res://assets/sprites/player/swordsman.png",
		"normal": "res://assets/sprites/player/swordsman_normal.png",
		"skills": ["bash", "magnum_break", "provoke", "endure"],
		"job_bonus": {"str": 7, "agi": 2, "vit": 4, "int": 0, "dex": 3, "luk": 2},
	},
	"mage": {
		"name": "Mage", "hp_mult": 0.85, "sp_mult": 1.85, "base_aspd": 150.0, "range": 2.2,
		"sprite": "res://assets/sprites/player/mage.png",
		"normal": "res://assets/sprites/player/mage_normal.png",
		"skills": ["fire_bolt", "cold_bolt", "frost_diver", "storm_gust"],
		"job_bonus": {"str": 0, "agi": 3, "vit": 0, "int": 8, "dex": 5, "luk": 2},
	},
	"archer": {
		"name": "Archer", "hp_mult": 1.15, "sp_mult": 1.15, "base_aspd": 162.0, "range": 8.5,
		"sprite": "res://assets/sprites/player/archer.png",
		"normal": "res://assets/sprites/player/archer_normal.png",
		"skills": ["double_strafe", "arrow_shower", "improve_conc", "first_aid"],
		"job_bonus": {"str": 3, "agi": 4, "vit": 1, "int": 2, "dex": 7, "luk": 2},
	},
	"assassin": {
		"name": "Assassin", "hp_mult": 1.25, "sp_mult": 1.05, "base_aspd": 168.0, "range": 2.3,
		"sprite": "res://assets/sprites/player/archer.png",
		"normal": "res://assets/sprites/player/archer_normal.png",
		"skills": ["venom_fang", "shadow_flurry", "smoke_veil", "crimson_tempest"],
		"job_bonus": {"str": 5, "agi": 9, "vit": 2, "int": 1, "dex": 5, "luk": 6},
	},
	"paladin": {
		"name": "Paladin", "hp_mult": 1.80, "sp_mult": 1.35, "base_aspd": 156.0, "range": 2.5,
		"sprite": "res://assets/sprites/player/swordsman.png",
		"normal": "res://assets/sprites/player/swordsman_normal.png",
		"skills": ["holy_smite", "sanctuary_light", "divine_aegis", "grand_judgement"],
		"job_bonus": {"str": 6, "agi": 2, "vit": 8, "int": 5, "dex": 3, "luk": 3},
	},
	"berserker": {
		"name": "Berserker", "hp_mult": 1.75, "sp_mult": 0.85, "base_aspd": 154.0, "range": 2.75,
		"sprite": "res://assets/sprites/player/swordsman.png",
		"normal": "res://assets/sprites/player/swordsman_normal.png",
		"skills": ["skull_cleave", "whirlwind_cleave", "war_cry", "earthshaker"],
		"job_bonus": {"str": 10, "agi": 3, "vit": 7, "int": 0, "dex": 3, "luk": 2},
	},
}

const SKILLS := {
	"first_aid": {
		"name": "First Aid", "icon": "res://assets/icons/skill_heal.png",
		"type": "heal", "element": "Holy", "sp": 6, "cast": 0.25, "acd": 0.6, "range": 0.0,
		"max_lv": 5, "power": 35.0, "desc": "Restore HP immediately."
	},
	"bash": {
		"name": "Bash", "icon": "res://assets/icons/skill_bash.png",
		"type": "physical", "element": "Neutral", "sp": 10, "cast": 0.0, "acd": 0.65, "range": 2.6,
		"max_lv": 10, "mult": 1.8, "mult_per_lv": 0.22, "stun_chance": 0.25,
		"desc": "Powerful sword strike with chance to stun."
	},
	"magnum_break": {
		"name": "Magnum Break", "icon": "res://assets/icons/skill_magnum.png",
		"type": "physical_aoe", "element": "Fire", "sp": 22, "cast": 0.0, "acd": 1.2, "range": 3.8, "aoe": 3.8,
		"max_lv": 10, "mult": 2.1, "mult_per_lv": 0.25,
		"desc": "Fiery 360-degree shockwave dealing Fire damage around you."
	},
	"provoke": {
		"name": "Provoke", "icon": "res://assets/icons/skill_bash.png",
		"type": "debuff", "element": "Neutral", "sp": 8, "cast": 0.0, "acd": 0.8, "range": 7.0,
		"max_lv": 5, "desc": "Taunts enemy, cutting their DEF by 30% for 12s."
	},
	"endure": {
		"name": "Endure", "icon": "res://assets/icons/armor.png",
		"type": "buff", "element": "Neutral", "sp": 10, "cast": 0.0, "acd": 0.8, "range": 0.0,
		"max_lv": 5, "desc": "Boosts DEF/MDEF and prevents hit flinching for 15s."
	},
	"fire_bolt": {
		"name": "Fire Bolt", "icon": "res://assets/icons/skill_fire.png",
		"type": "magic", "element": "Fire", "sp": 16, "cast": 1.35, "acd": 0.7, "range": 9.5,
		"max_lv": 10, "hits": 4, "mult": 1.15, "mult_per_lv": 0.28,
		"desc": "Summons blazing Fire Bolts from above."
	},
	"cold_bolt": {
		"name": "Cold Bolt", "icon": "res://assets/icons/skill_cold.png",
		"type": "magic", "element": "Water", "sp": 16, "cast": 1.35, "acd": 0.7, "range": 9.5,
		"max_lv": 10, "hits": 4, "mult": 1.15, "mult_per_lv": 0.28,
		"desc": "Rains piercing Water/Ice lances onto a target."
	},
	"frost_diver": {
		"name": "Frost Diver", "icon": "res://assets/icons/skill_cold.png",
		"type": "magic", "element": "Water", "sp": 20, "cast": 0.8, "acd": 0.9, "range": 8.5,
		"max_lv": 10, "hits": 1, "mult": 1.9, "mult_per_lv": 0.25, "freeze_chance": 0.55,
		"desc": "Chills a foe with Water magic and may Freeze them."
	},
	"storm_gust": {
		"name": "Storm Gust", "icon": "res://assets/icons/skill_storm.png",
		"type": "magic_aoe", "element": "Water", "sp": 42, "cast": 2.4, "acd": 1.6, "range": 9.0, "aoe": 4.8,
		"max_lv": 10, "hits": 3, "mult": 2.2, "mult_per_lv": 0.32, "freeze_chance": 0.45,
		"desc": "Iconic massive AoE blizzard that damages and freezes enemies."
	},
	"double_strafe": {
		"name": "Double Strafe", "icon": "res://assets/icons/skill_arrow.png",
		"type": "physical", "element": "Neutral", "sp": 12, "cast": 0.0, "acd": 0.45, "range": 9.5,
		"max_lv": 10, "hits": 2, "mult": 1.2, "mult_per_lv": 0.16,
		"desc": "Fires two rapid arrows in a single crisp volley."
	},
	"arrow_shower": {
		"name": "Arrow Shower", "icon": "res://assets/icons/skill_arrow.png",
		"type": "physical_aoe", "element": "Neutral", "sp": 18, "cast": 0.15, "acd": 0.95, "range": 9.0, "aoe": 4.0,
		"max_lv": 10, "mult": 1.65, "mult_per_lv": 0.2,
		"desc": "Rains a hail of arrows across an area."
	},
	"improve_conc": {
		"name": "Improve Conc.", "icon": "res://assets/icons/skill_arrow.png",
		"type": "buff", "element": "Neutral", "sp": 18, "cast": 0.0, "acd": 0.6, "range": 0.0,
		"max_lv": 5, "desc": "Boosts AGI & DEX by +18% for 25 seconds."
	},
	# Assassin Skills
	"venom_fang": {
		"name": "Venom Fang", "icon": "res://assets/icons/skill_bash.png",
		"type": "physical", "element": "Poison", "sp": 12, "cast": 0.0, "acd": 0.55, "range": 2.6,
		"max_lv": 10, "mult": 1.95, "mult_per_lv": 0.24,
		"desc": "Toxic twin-blade thrust dealing high Poison damage."
	},
	"shadow_flurry": {
		"name": "Shadow Flurry", "icon": "res://assets/icons/skill_bash.png",
		"type": "physical", "element": "Shadow", "sp": 18, "cast": 0.0, "acd": 0.65, "range": 2.8,
		"max_lv": 10, "hits": 3, "mult": 1.15, "mult_per_lv": 0.16,
		"desc": "Unleashes three blinding shadow strikes in rapid succession."
	},
	"smoke_veil": {
		"name": "Smoke Veil", "icon": "res://assets/icons/armor.png",
		"type": "buff", "element": "Shadow", "sp": 14, "cast": 0.0, "acd": 0.6, "range": 0.0,
		"max_lv": 5, "duration": 22.0, "stat_bonus": 0.16, "stat_per_lv": 0.02, "def_bonus": 5, "def_per_lv": 1,
		"desc": "Cloaks you in smoke for 22s: +16–24% AGI and DEX and +5–9 DEF."
	},
	"crimson_tempest": {
		"name": "Crimson Tempest", "icon": "res://assets/icons/skill_magnum.png",
		"type": "physical_aoe", "element": "Shadow", "sp": 28, "cast": 0.0, "acd": 1.1, "range": 4.2, "aoe": 4.2,
		"max_lv": 10, "mult": 2.45, "mult_per_lv": 0.28,
		"desc": "360-degree crimson blade vortex slicing all nearby foes."
	},
	# Paladin Skills
	"holy_smite": {
		"name": "Holy Smite", "icon": "res://assets/icons/skill_bash.png",
		"type": "physical", "element": "Holy", "sp": 14, "cast": 0.0, "acd": 0.65, "range": 2.8,
		"max_lv": 10, "mult": 2.05, "mult_per_lv": 0.25, "stun_chance": 0.30,
		"desc": "Radiant Holy strike (+50% DMG vs Undead) with stun chance."
	},
	"sanctuary_light": {
		"name": "Sanctuary Light", "icon": "res://assets/icons/skill_heal.png",
		"type": "heal", "element": "Holy", "sp": 18, "cast": 0.25, "acd": 0.8, "range": 0.0,
		"max_lv": 10, "power": 95.0,
		"desc": "Bathes you in Holy light, restoring a large amount of HP."
	},
	"divine_aegis": {
		"name": "Divine Aegis", "icon": "res://assets/icons/armor.png",
		"type": "buff", "element": "Holy", "sp": 16, "cast": 0.0, "acd": 0.7, "range": 0.0,
		"max_lv": 5, "duration": 20.0, "def_bonus": 16, "def_per_lv": 2, "poise": true,
		"desc": "Raises a golden barrier for 20s: +16–24 DEF and no hit flinch."
	},
	"grand_judgement": {
		"name": "Grand Judgement", "icon": "res://assets/icons/skill_storm.png",
		"type": "magic_aoe", "element": "Holy", "sp": 38, "cast": 1.4, "acd": 1.5, "range": 7.5, "aoe": 5.0,
		"max_lv": 10, "hits": 2, "mult": 2.4, "mult_per_lv": 0.30,
		"desc": "Calls down pillars of Holy radiance across the battlefield."
	},
	# Berserker Skills
	"skull_cleave": {
		"name": "Skull Cleave", "icon": "res://assets/icons/skill_bash.png",
		"type": "physical", "element": "Neutral", "sp": 14, "cast": 0.0, "acd": 0.75, "range": 3.0,
		"max_lv": 10, "mult": 2.35, "mult_per_lv": 0.28, "stun_chance": 0.35,
		"desc": "Brutal overhead greataxe chop with high stun chance."
	},
	"whirlwind_cleave": {
		"name": "Whirlwind Cleave", "icon": "res://assets/icons/skill_magnum.png",
		"type": "physical_aoe", "element": "Neutral", "sp": 24, "cast": 0.0, "acd": 1.05, "range": 4.2, "aoe": 4.2,
		"max_lv": 10, "mult": 2.3, "mult_per_lv": 0.26,
		"desc": "Spinning war-axe tornado cleaving every enemy around you."
	},
	"war_cry": {
		"name": "War Cry", "icon": "res://assets/icons/skill_magnum.png",
		"type": "buff", "element": "Fire", "sp": 16, "cast": 0.0, "acd": 0.7, "range": 0.0,
		"max_lv": 5, "duration": 20.0, "atk_bonus": 0.12, "atk_per_lv": 0.02, "poise": true,
		"desc": "Roars for 20s of battle fervor: +12–20% physical ATK and no hit flinch."
	},
	"earthshaker": {
		"name": "Earthshaker", "icon": "res://assets/icons/skill_magnum.png",
		"type": "physical_aoe", "element": "Earth", "sp": 30, "cast": 0.2, "acd": 1.35, "range": 4.8, "aoe": 4.8,
		"max_lv": 10, "mult": 2.65, "mult_per_lv": 0.32, "stun_chance": 0.40,
		"desc": "Shatters the earth in a seismic Earth shockwave that stuns foes."
	},
}

const ITEMS := {
	"red_potion": {"name": "Red Potion", "type": "consumable", "heal_hp": 85, "price": 45, "icon": "res://assets/icons/red_potion.png", "desc": "Restores 85 HP."},
	"blue_potion": {"name": "Blue Potion", "type": "consumable", "heal_sp": 65, "price": 120, "icon": "res://assets/icons/blue_potion.png", "desc": "Restores 65 SP."},
	"taming_collar": {"name": "Taming Collar", "type": "taming", "capture_bonus": 0.45, "price": 280, "icon": "res://assets/icons/card.png", "desc": "Press T near a weakened monster to tame it as your battle pet!"},
	"golden_taming_orb": {"name": "Golden Taming Orb", "type": "taming", "capture_bonus": 0.90, "price": 950, "icon": "res://assets/icons/ore.png", "desc": "Masterwork orb with 90%+ monster taming success rate!"},
	"pet_treat": {"name": "Savory Pet Treat", "type": "pet_food", "bond_gain": 25, "price": 120, "icon": "res://assets/icons/red_potion.png", "desc": "Feeds your active pet (+25 Bond), boosting its combat damage & aura!"},
	"oridecon": {"name": "Sunsteel Ore", "type": "ore", "price": 450, "icon": "res://assets/icons/ore.png", "desc": "Refines Weapons (+1 to +10) at the Blacksmith."},
	"elunium": {"name": "Moonstone Ore", "type": "ore", "price": 400, "icon": "res://assets/icons/ore.png", "desc": "Refines Armor/Shield/Headgear at the Blacksmith."},

	# Weapons
	"main_gauche": {"name": "Main Gauche [2]", "type": "equip", "slot": "weapon", "wtype": "dagger", "wlv": 1, "atk": 38, "matk": 0, "slots": 2, "price": 320, "icon": "res://assets/icons/sword.png", "desc": "Crisp novice dagger with 2 card slots."},
	"bastard_sword": {"name": "Bastard Sword [2]", "type": "equip", "slot": "weapon", "wtype": "sword", "wlv": 2, "atk": 92, "matk": 0, "slots": 2, "price": 1200, "icon": "res://assets/icons/sword.png", "desc": "Balanced knight's broadsword."},
	"claymore": {"name": "Valkyrie Claymore [3]", "type": "equip", "slot": "weapon", "wtype": "twohand", "wlv": 3, "atk": 152, "matk": 0, "slots": 3, "price": 3400, "icon": "res://assets/icons/sword.png", "desc": "High-tier greatsword built for bosses."},
	"arc_wand": {"name": "Arc Wand [2]", "type": "equip", "slot": "weapon", "wtype": "staff", "wlv": 3, "atk": 34, "matk": 95, "int": 3, "slots": 2, "price": 1600, "icon": "res://assets/icons/staff.png", "desc": "Arcane crystal staff (+95 MATK, +3 INT)."},
	"hunter_bow": {"name": "Hunter Bow [2]", "type": "equip", "slot": "weapon", "wtype": "bow", "wlv": 3, "atk": 118, "matk": 0, "dex": 3, "slots": 2, "price": 1800, "icon": "res://assets/icons/bow.png", "desc": "Precision longbow (+3 DEX)."},
	# New Class & Endgame Weapons
	"shadow_katar": {"name": "Nightfang Katar [2]", "type": "equip", "slot": "weapon", "wtype": "katar", "wlv": 2, "atk": 112, "matk": 0, "agi": 4, "luk": 4, "slots": 2, "price": 1950, "icon": "res://assets/icons/sword.png", "desc": "Twin shadow blades (+4 AGI, +4 LUK, high CRIT)."},
	"eclipse_blades": {"name": "Eclipse Twinblades [3]", "type": "equip", "slot": "weapon", "wtype": "katar", "wlv": 4, "atk": 184, "matk": 0, "agi": 7, "luk": 6, "slots": 3, "price": 6200, "icon": "res://assets/icons/sword.png", "desc": "Masterwork assassin katars forged in obsidian (+7 AGI, +6 LUK)."},
	"sunblade": {"name": "Dawnbreaker Blade [2]", "type": "equip", "slot": "weapon", "wtype": "sword", "wlv": 3, "atk": 128, "matk": 42, "vit": 3, "int": 3, "slots": 2, "price": 2400, "icon": "res://assets/icons/sword.png", "desc": "Holy paladin blade (+3 VIT, +3 INT, +42 MATK)."},
	"paladin_mace": {"name": "Sanctuary Warhammer [2]", "type": "equip", "slot": "weapon", "wtype": "mace", "wlv": 3, "atk": 146, "matk": 55, "vit": 5, "slots": 2, "price": 3200, "icon": "res://assets/icons/sword.png", "desc": "Crushing radiant warhammer (+5 VIT, +55 MATK)."},
	"seraph_greatsword": {"name": "Seraphim Greatsword [3]", "type": "equip", "slot": "weapon", "wtype": "twohand", "wlv": 4, "atk": 218, "matk": 65, "all_stats": 3, "slots": 3, "price": 7500, "icon": "res://assets/icons/sword.png", "desc": "Mythic radiant greatsword (+3 All Stats, +65 MATK)."},
	"iron_battleaxe": {"name": "Iron Battleaxe [2]", "type": "equip", "slot": "weapon", "wtype": "axe", "wlv": 2, "atk": 134, "matk": 0, "str": 4, "slots": 2, "price": 2100, "icon": "res://assets/icons/sword.png", "desc": "Heavy two-handed war-axe (+4 STR)."},
	"bloodreaver_axe": {"name": "Bloodreaver Greataxe [3]", "type": "equip", "slot": "weapon", "wtype": "axe", "wlv": 3, "atk": 188, "matk": 0, "str": 6, "vit": 3, "slots": 3, "price": 4600, "icon": "res://assets/icons/sword.png", "desc": "Jagged berserker axe (+6 STR, +3 VIT)."},
	"titan_cleaver": {"name": "Obsidian Titan Cleaver [3]", "type": "equip", "slot": "weapon", "wtype": "axe", "wlv": 4, "atk": 248, "matk": 0, "str": 9, "vit": 5, "slots": 3, "price": 8200, "icon": "res://assets/icons/sword.png", "desc": "Volcanic boss-forged greataxe (+9 STR, +5 VIT)."},
	"frostfire_staff": {"name": "Glacier Rune Staff [2]", "type": "equip", "slot": "weapon", "wtype": "staff", "wlv": 3, "atk": 48, "matk": 148, "int": 6, "dex": 3, "slots": 2, "price": 3800, "icon": "res://assets/icons/staff.png", "desc": "Crystalline glacier staff (+148 MATK, +6 INT, +3 DEX)."},
	"astral_scepter": {"name": "Astral Sovereign Scepter [3]", "type": "equip", "slot": "weapon", "wtype": "staff", "wlv": 4, "atk": 60, "matk": 215, "int": 10, "dex": 5, "slots": 3, "price": 7800, "icon": "res://assets/icons/staff.png", "desc": "Endgame arcane scepter (+215 MATK, +10 INT, +5 DEX)."},
	"windrunner_bow": {"name": "Galewind Recurve [2]", "type": "equip", "slot": "weapon", "wtype": "bow", "wlv": 3, "atk": 156, "matk": 0, "agi": 4, "dex": 5, "slots": 2, "price": 3600, "icon": "res://assets/icons/bow.png", "desc": "Swift wind-blessed recurve bow (+4 AGI, +5 DEX)."},
	"phoenix_longbow": {"name": "Cinderhawk Longbow [3]", "type": "equip", "slot": "weapon", "wtype": "bow", "wlv": 4, "atk": 214, "matk": 0, "agi": 6, "dex": 8, "slots": 3, "price": 7400, "icon": "res://assets/icons/bow.png", "desc": "Volcanic flame-strung longbow (+6 AGI, +8 DEX)."},

	# Armor / Shield / Headgear
	"cotton_shirt": {"name": "Adventurer Tunic [1]", "type": "equip", "slot": "armor", "def": 10, "slots": 1, "price": 220, "icon": "res://assets/icons/armor.png", "desc": "Light cloth tunic."},
	"chain_mail": {"name": "Chain Mail [1]", "type": "equip", "slot": "armor", "def": 28, "slots": 1, "price": 1400, "icon": "res://assets/icons/armor.png", "desc": "Sturdy Aethelgard steel links (+28 Hard DEF)."},
	"aegis_plate": {"name": "Valenhold Plate [2]", "type": "equip", "slot": "armor", "def": 52, "vit": 4, "slots": 2, "price": 4500, "icon": "res://assets/icons/armor.png", "desc": "Heavy royal knight plate (+52 Hard DEF, +4 VIT)."},
	"shadow_cloak": {"name": "Nightweaver Coat [1]", "type": "equip", "slot": "armor", "def": 34, "agi": 5, "luk": 4, "slots": 1, "price": 3800, "icon": "res://assets/icons/armor.png", "desc": "Agile assassin mantle (+34 Hard DEF, +5 AGI, +4 LUK)."},
	"buckler": {"name": "Royal Buckler [1]", "type": "equip", "slot": "shield", "def": 16, "slots": 1, "price": 900, "icon": "res://assets/icons/armor.png", "desc": "Reliable round shield."},
	"dragon_buckler": {"name": "Obsidian Aegis [1]", "type": "equip", "slot": "shield", "def": 34, "all_stats": 2, "slots": 1, "price": 4800, "icon": "res://assets/icons/armor.png", "desc": "Volcanic fortress shield (+34 Hard DEF, +2 All Stats)."},
	"winged_circlet": {"name": "Valkyrie Circlet [1]", "type": "equip", "slot": "headgear", "def": 8, "all_stats": 1, "slots": 1, "price": 1500, "icon": "res://assets/icons/armor.png", "desc": "Iconic winged headgear (+1 All Stats)."},
	"frost_crown": {"name": "Glacier Diadem [1]", "type": "equip", "slot": "headgear", "def": 16, "int": 4, "dex": 3, "slots": 1, "price": 4200, "icon": "res://assets/icons/armor.png", "desc": "Crystalline winter crown (+16 DEF, +4 INT, +3 DEX)."},

	# Monster Soul Cards (Multiplicative Build Crafters)
	"card_poring": {"name": "Rosy Slime Card", "type": "card", "target_slot": "armor", "luk": 3, "flee": 5, "price": 600, "icon": "res://assets/icons/card.png", "desc": "[Armor] LUK +3, FLEE +5."},
	"card_drops": {"name": "Ember Slime Card", "type": "card", "target_slot": "weapon", "dex": 3, "hit": 10, "price": 700, "icon": "res://assets/icons/card.png", "desc": "[Weapon] DEX +3, HIT +10."},
	"card_wolf": {"name": "Timber Wolf Card", "type": "card", "target_slot": "weapon", "atk": 18, "crit": 4, "price": 1100, "icon": "res://assets/icons/card.png", "desc": "[Weapon] ATK +18, CRIT +4."},
	"card_willow": {"name": "Briar Weaver Card", "type": "card", "target_slot": "headgear", "max_sp": 80, "int": 2, "price": 1100, "icon": "res://assets/icons/card.png", "desc": "[Headgear] Max SP +80, INT +2."},
	"card_skel_worker": {"name": "Crypt Knight Card", "type": "card", "target_slot": "weapon", "size_bonus": {"Medium": 0.20}, "atk": 10, "price": 1800, "icon": "res://assets/icons/card.png", "desc": "[Weapon] +20% DMG vs Medium, ATK +10."},
	"card_gargoyle": {"name": "Shadow Stalker Card", "type": "card", "target_slot": "weapon", "race_bonus": {"Undead": 0.25}, "price": 2000, "icon": "res://assets/icons/card.png", "desc": "[Weapon] +25% DMG vs Undead."},
	"card_dark_lord": {"name": "Dread Archlich Card", "type": "card", "target_slot": "armor", "all_stats": 4, "elem_bonus": {"Undead": 0.25, "Shadow": 0.25}, "price": 9999, "icon": "res://assets/icons/card.png", "desc": "[Armor] Boss Relic: +4 All Stats, +25% vs Undead/Shadow!"},
	"card_dune_viper": {"name": "Dune Viper Card", "type": "card", "target_slot": "weapon", "atk": 22, "elem_bonus": {"Earth": 0.20}, "price": 2200, "icon": "res://assets/icons/card.png", "desc": "[Weapon] ATK +22, +20% DMG vs Earth."},
	"card_direwolf": {"name": "Winter Direwolf Card", "type": "card", "target_slot": "weapon", "atk": 28, "crit": 8, "price": 3400, "icon": "res://assets/icons/card.png", "desc": "[Weapon] ATK +28, CRIT +8."},
	"card_glacier_boss": {"name": "Glacier Sovereign Card", "type": "card", "target_slot": "headgear", "all_stats": 5, "max_sp": 180, "elem_bonus": {"Fire": 0.30}, "price": 12000, "icon": "res://assets/icons/card.png", "desc": "[Headgear] Boss Relic: +5 All Stats, +180 SP, +30% vs Fire!"},
	"card_inferno_boss": {"name": "Inferno Overlord Card", "type": "card", "target_slot": "weapon", "all_stats": 6, "atk": 45, "elem_bonus": {"Water": 0.30, "Demon": 0.30}, "price": 15000, "icon": "res://assets/icons/card.png", "desc": "[Weapon] Boss Relic: +6 All Stats, +45 ATK, +30% vs Demon!"},
}

const MONSTERS := {
	"poring": {
		"name": "Rosy Slime", "lv": 1, "hp": 65, "atk": 9, "def": 2, "mdef": 5, "flee": 12,
		"element": "Water", "size": "Medium", "race": "Plant", "ai": "passive", "speed": 2.4,
		"base_exp": 24, "job_exp": 18, "zeny": [14, 28],
		"sprite": "res://assets/sprites/monsters/poring.png", "normal": "res://assets/sprites/monsters/poring_normal.png",
		"scale": 1.15, "drops": [["red_potion", 0.45], ["card_poring", 0.08]]
	},
	"drops": {
		"name": "Ember Slime", "lv": 3, "hp": 95, "atk": 13, "def": 3, "mdef": 5, "flee": 15,
		"element": "Fire", "size": "Medium", "race": "Plant", "ai": "passive", "speed": 2.6,
		"base_exp": 38, "job_exp": 28, "zeny": [22, 40],
		"sprite": "res://assets/sprites/monsters/drops.png", "normal": "res://assets/sprites/monsters/drops_normal.png",
		"scale": 1.18, "drops": [["red_potion", 0.4], ["card_drops", 0.08]]
	},
	"lunatic": {
		"name": "Frost Fox", "lv": 4, "hp": 110, "atk": 15, "def": 4, "mdef": 8, "flee": 20,
		"element": "Neutral", "size": "Small", "race": "Brute", "ai": "passive", "speed": 3.4,
		"base_exp": 46, "job_exp": 34, "zeny": [26, 48],
		"sprite": "res://assets/sprites/monsters/lunatic.png", "normal": "res://assets/sprites/monsters/lunatic_normal.png",
		"scale": 1.15, "drops": [["red_potion", 0.35], ["blue_potion", 0.2]]
	},
	"hornet": {
		"name": "Hornet", "lv": 8, "hp": 185, "atk": 24, "def": 8, "mdef": 10, "flee": 30,
		"element": "Wind", "size": "Small", "race": "Insect", "ai": "assist", "speed": 4.0,
		"base_exp": 84, "job_exp": 62, "zeny": [45, 80],
		"sprite": "res://assets/sprites/monsters/hornet.png", "normal": "res://assets/sprites/monsters/hornet_normal.png",
		"scale": 1.15, "drops": [["blue_potion", 0.3], ["oridecon", 0.12]]
	},
	"wolf": {
		"name": "Timber Wolf", "lv": 15, "hp": 420, "atk": 44, "def": 14, "mdef": 10, "flee": 38,
		"element": "Earth", "size": "Medium", "race": "Brute", "ai": "assist", "speed": 4.4,
		"base_exp": 190, "job_exp": 145, "zeny": [95, 165],
		"sprite": "res://assets/sprites/monsters/wolf.png", "normal": "res://assets/sprites/monsters/wolf_normal.png",
		"scale": 1.4, "drops": [["red_potion", 0.4], ["oridecon", 0.16], ["card_wolf", 0.08]]
	},
	"willow": {
		"name": "Briar Weaver", "lv": 18, "hp": 520, "atk": 48, "def": 16, "mdef": 22, "flee": 34,
		"element": "Fire", "size": "Medium", "race": "Plant", "ai": "aggressive", "speed": 3.0,
		"base_exp": 240, "job_exp": 195, "zeny": [120, 210],
		"sprite": "res://assets/sprites/monsters/willow.png", "normal": "res://assets/sprites/monsters/willow_normal.png",
		"scale": 1.55, "drops": [["blue_potion", 0.45], ["elunium", 0.18], ["card_willow", 0.08]]
	},
	"spore": {
		"name": "Moss Hopper", "lv": 13, "hp": 340, "atk": 36, "def": 10, "mdef": 12, "flee": 30,
		"element": "Water", "size": "Medium", "race": "Plant", "ai": "passive", "speed": 3.1,
		"base_exp": 150, "job_exp": 115, "zeny": [75, 130],
		"sprite": "res://assets/sprites/monsters/spore.png", "normal": "res://assets/sprites/monsters/spore_normal.png",
		"scale": 1.28, "drops": [["red_potion", 0.4], ["blue_potion", 0.35]]
	},
	"skeleton": {
		"name": "Crypt Skeleton", "lv": 26, "hp": 840, "atk": 68, "def": 22, "mdef": 15, "flee": 46,
		"element": "Undead", "size": "Medium", "race": "Undead", "ai": "aggressive", "speed": 3.8,
		"base_exp": 420, "job_exp": 320, "zeny": [180, 310],
		"sprite": "res://assets/sprites/monsters/skeleton.png", "normal": "res://assets/sprites/monsters/skeleton_normal.png",
		"scale": 1.48, "drops": [["oridecon", 0.25], ["card_skel_worker", 0.10]]
	},
	"gargoyle": {
		"name": "Stone Gargoyle", "lv": 32, "hp": 1180, "atk": 84, "def": 28, "mdef": 26, "flee": 54,
		"element": "Wind", "size": "Medium", "race": "Demon", "ai": "aggressive", "speed": 4.3,
		"base_exp": 580, "job_exp": 440, "zeny": [260, 420],
		"sprite": "res://assets/sprites/monsters/gargoyle.png", "normal": "res://assets/sprites/monsters/gargoyle_normal.png",
		"scale": 1.58, "drops": [["elunium", 0.28], ["card_gargoyle", 0.10]]
	},
	"dark_lord_mvp": {
		"name": "Dread Archlich [BOSS]", "lv": 45, "hp": 5800, "atk": 132, "def": 32, "mdef": 30, "flee": 56,
		"element": "Undead", "size": "Large", "race": "Demon", "ai": "mvp", "speed": 3.6,
		"base_exp": 3600, "job_exp": 2800, "zeny": [2200, 3800],
		"sprite": "res://assets/sprites/monsters/dark_lord_mvp.png", "normal": "res://assets/sprites/monsters/dark_lord_mvp_normal.png",
		"scale": 3.0, "is_mvp": true,
		"drops": [["oridecon", 1.0], ["elunium", 1.0], ["claymore", 0.45], ["card_dark_lord", 0.35]]
	},
	# Sunscorch Wastes Monsters (Lv 20-36)
	"dune_viper": {
		"name": "Dune Viper", "lv": 22, "hp": 680, "atk": 56, "def": 16, "mdef": 14, "flee": 44,
		"element": "Earth", "size": "Small", "race": "Brute", "ai": "aggressive", "speed": 4.2,
		"base_exp": 310, "job_exp": 240, "zeny": [140, 240],
		"scale": 1.3, "drops": [["red_potion", 0.4], ["oridecon", 0.18], ["card_dune_viper", 0.09]]
	},
	"sun_wasp": {
		"name": "Sunscale Wasp", "lv": 25, "hp": 760, "atk": 64, "def": 18, "mdef": 18, "flee": 50,
		"element": "Fire", "size": "Small", "race": "Insect", "ai": "assist", "speed": 4.6,
		"base_exp": 380, "job_exp": 295, "zeny": [170, 290],
		"scale": 1.35, "drops": [["blue_potion", 0.4], ["shadow_katar", 0.12]]
	},
	"sand_stalker": {
		"name": "Sand Stalker", "lv": 29, "hp": 1020, "atk": 76, "def": 24, "mdef": 18, "flee": 48,
		"element": "Earth", "size": "Medium", "race": "Insect", "ai": "aggressive", "speed": 4.0,
		"base_exp": 490, "job_exp": 370, "zeny": [220, 360],
		"scale": 1.45, "drops": [["elunium", 0.25], ["iron_battleaxe", 0.14]]
	},
	"pharaoh_guard": {
		"name": "Pharaoh Guard", "lv": 34, "hp": 1450, "atk": 94, "def": 32, "mdef": 24, "flee": 52,
		"element": "Undead", "size": "Medium", "race": "Undead", "ai": "aggressive", "speed": 3.7,
		"base_exp": 680, "job_exp": 520, "zeny": [310, 480],
		"scale": 1.55, "drops": [["oridecon", 0.35], ["sunblade", 0.16]]
	},
	# Frostpeak Glaciers Monsters (Lv 32-55)
	"glacier_slime": {
		"name": "Glacier Slime", "lv": 34, "hp": 1280, "atk": 88, "def": 26, "mdef": 34, "flee": 46,
		"element": "Water", "size": "Medium", "race": "Formless", "ai": "passive", "speed": 3.0,
		"base_exp": 640, "job_exp": 490, "zeny": [290, 460],
		"scale": 1.45, "drops": [["blue_potion", 0.6], ["frost_crown", 0.10]]
	},
	"direwolf": {
		"name": "Winter Direwolf", "lv": 39, "hp": 1820, "atk": 112, "def": 34, "mdef": 24, "flee": 58,
		"element": "Water", "size": "Large", "race": "Brute", "ai": "assist", "speed": 4.8,
		"base_exp": 890, "job_exp": 680, "zeny": [410, 620],
		"scale": 1.65, "drops": [["oridecon", 0.35], ["windrunner_bow", 0.14], ["card_direwolf", 0.10]]
	},
	"frost_stalker": {
		"name": "Frostbite Stalker", "lv": 44, "hp": 2250, "atk": 126, "def": 38, "mdef": 32, "flee": 64,
		"element": "Water", "size": "Medium", "race": "Undead", "ai": "aggressive", "speed": 4.5,
		"base_exp": 1120, "job_exp": 860, "zeny": [520, 790],
		"scale": 1.58, "drops": [["elunium", 0.40], ["frostfire_staff", 0.14], ["shadow_cloak", 0.12]]
	},
	"glacier_boss": {
		"name": "Glacier Sovereign [BOSS]", "lv": 55, "hp": 9200, "atk": 168, "def": 42, "mdef": 46, "flee": 66,
		"element": "Water", "size": "Large", "race": "Demon", "ai": "mvp", "speed": 3.8,
		"base_exp": 6200, "job_exp": 4800, "zeny": [3800, 5600],
		"scale": 3.1, "is_mvp": true,
		"drops": [["oridecon", 1.0], ["elunium", 1.0], ["astral_scepter", 0.45], ["frost_crown", 0.40], ["card_glacier_boss", 0.35]]
	},
	# Obsidian Caldera Monsters (Lv 45-65)
	"magma_slime": {
		"name": "Magma Slime", "lv": 47, "hp": 2550, "atk": 138, "def": 40, "mdef": 36, "flee": 54,
		"element": "Fire", "size": "Medium", "race": "Formless", "ai": "aggressive", "speed": 3.2,
		"base_exp": 1350, "job_exp": 1020, "zeny": [640, 940],
		"scale": 1.55, "drops": [["oridecon", 0.45], ["bloodreaver_axe", 0.14]]
	},
	"cinder_fang": {
		"name": "Cinder Fang", "lv": 51, "hp": 2950, "atk": 154, "def": 44, "mdef": 38, "flee": 66,
		"element": "Fire", "size": "Medium", "race": "Brute", "ai": "aggressive", "speed": 4.7,
		"base_exp": 1620, "job_exp": 1240, "zeny": [760, 1120],
		"scale": 1.5, "drops": [["elunium", 0.45], ["phoenix_longbow", 0.14], ["eclipse_blades", 0.12]]
	},
	"ashen_reaver": {
		"name": "Ashen Reaver", "lv": 56, "hp": 3600, "atk": 172, "def": 52, "mdef": 40, "flee": 62,
		"element": "Fire", "size": "Large", "race": "Demon", "ai": "aggressive", "speed": 4.1,
		"base_exp": 2100, "job_exp": 1580, "zeny": [960, 1450],
		"scale": 1.7, "drops": [["oridecon", 0.55], ["aegis_plate", 0.16], ["dragon_buckler", 0.16]]
	},
	"inferno_boss": {
		"name": "Inferno Overlord [BOSS]", "lv": 65, "hp": 14500, "atk": 215, "def": 54, "mdef": 48, "flee": 70,
		"element": "Fire", "size": "Large", "race": "Demon", "ai": "mvp", "speed": 4.0,
		"base_exp": 11000, "job_exp": 8500, "zeny": [6500, 9800],
		"scale": 3.3, "is_mvp": true,
		"drops": [["oridecon", 1.0], ["elunium", 1.0], ["titan_cleaver", 0.45], ["seraph_greatsword", 0.45], ["card_inferno_boss", 0.35]]
	},
}

const ZONES := {
	"town":    {"name": "Marina Bay — Singapore", "bgm": "bgm_town", "subtitle": "Safe Haven — Merlion Waterfront", "safe": true, "atlas_spawn": Vector3(0, 0, 7.5)},
	"manila":  {"name": "Intramuros — Manila Plaza", "bgm": "bgm_town", "subtitle": "Philippine Heritage (Lv 15–32)", "safe": false, "atlas_spawn": Vector3(0, 0, 14)},
	"meadow":  {"name": "Aurelia Plains", "bgm": "bgm_meadow", "subtitle": "South Frontier (Lv 1–12)", "safe": false, "atlas_spawn": Vector3(0, 0, -18)},
	"woods":   {"name": "Elderglen Forest", "bgm": "bgm_woods", "subtitle": "Ancient Canopy (Lv 12–28)", "safe": false, "atlas_spawn": Vector3(-18, 0, 0)},
	"desert":  {"name": "Sunscorch Wastes", "bgm": "bgm_meadow", "subtitle": "Golden Dunes (Lv 20–36)", "safe": false, "atlas_spawn": Vector3(18, 0, 0)},
	"crypt":   {"name": "Ashen Catacombs", "bgm": "bgm_crypt", "subtitle": "Boss Sanctum (Lv 26–50)", "safe": false, "atlas_spawn": Vector3(0, 0, 18)},
	"glacier": {"name": "Frostpeak Glaciers", "bgm": "bgm_woods", "subtitle": "Frozen Highlands (Lv 32–55)", "safe": false, "atlas_spawn": Vector3(-18, 0, 0)},
	"volcano": {"name": "Obsidian Caldera", "bgm": "bgm_crypt", "subtitle": "Volcanic Abyss (Lv 45–65)", "safe": false, "atlas_spawn": Vector3(0, 0, 18)},
}

const LANDMARKS := {
	"marina_bay": {"zone": "town", "name": "Marina Bay · Merlion Lookout", "position": Vector3(-7.4, 0, -3.5)},
	"intramuros": {"zone": "manila", "name": "Intramuros · Lantern Walk", "position": Vector3(0, 0, 5)},
	"sunspoke_crossing": {"zone": "meadow", "name": "Sunspoke Crossing", "position": Vector3(-8, 0, 4)},
	"mothlight_glade": {"zone": "woods", "name": "Mothlight Glade", "position": Vector3(0, 0, 2)},
	"glassreed_oasis": {"zone": "desert", "name": "Glassreed Oasis", "position": Vector3(-1, 0, 4.5)},
	"cinderwake_altar": {"zone": "crypt", "name": "Cinderwake Altar", "position": Vector3(0, 0, -10)},
	"rimeheart_circle": {"zone": "glacier", "name": "Rimeheart Circle", "position": Vector3(0, 0, -10)},
	"emberglass_seal": {"zone": "volcano", "name": "Emberglass Seal", "position": Vector3(0, 0, -10)},
}


const QUESTS := {
	"aurelia_road": {
		"title": "Trouble on the Aurelia Road",
		"giver": "kafra",
		"giver_zone": "town",
		"offer": "Our supply runners won't use the Aurelia road. Rosy Slimes are spilling onto the trail and swallowing anything the carts shake loose.\n\nHead to Aurelia Plains, clear out three Rosy Slimes, then report back to me.",
		"ongoing": "Follow the trail into Aurelia Plains and look for the pink slimes. Clear three of them and come back to the harbor.",
		"turn_in": "Back in one piece, I see. The runners can get their carts through now. You've earned your pay.",
		"completed": "The supply carts are rolling again. You have the harbor's thanks, Wayfarer. If you follow the shipment to Manila, look for the Intramuros Guide.",
		"objectives": [
			{"event": "kill", "target": "poring", "zone": "meadow", "count": 3, "text": "Defeat Rosy Slimes in Aurelia Plains"},
			{"event": "talk", "target": "kafra", "zone": "town", "count": 1, "text": "Report to the Bayfront Steward in Marina Bay"},
		],
		"reward": {"crowns": 200, "base_exp": 60, "job_exp": 45},
	},
	"intramuros_lanterns": {
		"title": "The Last Lantern Oil",
		"giver": "kafra",
		"giver_zone": "manila",
		"requires": "aurelia_road",
		"offer": "The Bayfront Steward's carts made it to Intramuros, but something scorched the cargo. Find the Plaza Lamplighter on the east side of the plaza. They'll know what we can still salvage.",
		"ongoing": "The cargo came in along the east side of the plaza. Check with the Lamplighter and bring word back to me.",
		"turn_in": "There's only one intact tin of oil. The night watch needs it to light the gate. The clinic needs it to keep treating patients after dark. Where should the oil go?",
		"objectives": [
			{"event": "talk", "target": "plaza_lamplighter", "zone": "manila", "count": 1, "text": "Speak with the Plaza Lamplighter"},
			{"event": "kill", "target": "drops", "zone": "manila", "count": 1, "text": "Defeat the Ember Slime in Intramuros"},
			{"event": "talk", "target": "kafra", "zone": "manila", "count": 1, "text": "Report to the Intramuros Guide"},
		],
		"choices": {
			"watch": {
				"label": "Light the gate",
				"outcome": "Sent the oil to the night watch",
				"dialogue": "The gate will stay lit tonight, and the watch can guide late arrivals safely inside. The captain sent this payment with their thanks.",
				"reward": {"crowns": 360, "base_exp": 80, "job_exp": 60},
			},
			"clinic": {
				"label": "Keep the clinic open",
				"outcome": "Sent the oil to the clinic",
				"dialogue": "The healers can keep seeing patients after dark. They set aside a few remedies for your next trip.",
				"reward": {"base_exp": 80, "job_exp": 60, "items": {"red_potion": 3, "blue_potion": 2}},
			},
		},
	},
}


static func get_element_multiplier(atk_elem: String, def_elem: String) -> float:
	if ELEMENT_TABLE.has(atk_elem) and ELEMENT_TABLE[atk_elem].has(def_elem):
		return float(ELEMENT_TABLE[atk_elem][def_elem])
	return 1.0


static func get_size_multiplier(weapon_type: String, target_size: String) -> float:
	if WEAPON_SIZE_MOD.has(weapon_type) and WEAPON_SIZE_MOD[weapon_type].has(target_size):
		return float(WEAPON_SIZE_MOD[weapon_type][target_size])
	return 1.0


static func calc_cast_time(base_cast: float, total_dex: int) -> float:
	# Pre-Renewal RO: 150 DEX = instant cast
	if base_cast <= 0.0:
		return 0.0
	return maxf(0.05, base_cast * maxf(0.0, 1.0 - float(total_dex) / 150.0))


static func base_exp_for_level(lv: int) -> int:
	return int(80.0 * pow(float(lv), 1.85))


static func job_exp_for_level(lv: int) -> int:
	return int(55.0 * pow(float(lv), 1.75))
