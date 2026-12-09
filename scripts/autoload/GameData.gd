extends Node

# Pre-Renewal Ragnarok-inspired Game Data & Combat Formulas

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
	"sword":  {"Small": 0.75, "Medium": 1.0, "Large": 0.75},
	"twohand":{"Small": 0.75, "Medium": 0.75, "Large": 1.0},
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
}

const ITEMS := {
	"red_potion": {"name": "Red Potion", "type": "consumable", "heal_hp": 85, "price": 45, "icon": "res://assets/icons/red_potion.png", "desc": "Restores 85 HP."},
	"blue_potion": {"name": "Blue Potion", "type": "consumable", "heal_sp": 65, "price": 120, "icon": "res://assets/icons/blue_potion.png", "desc": "Restores 65 SP."},
	"oridecon": {"name": "Oridecon", "type": "ore", "price": 450, "icon": "res://assets/icons/ore.png", "desc": "Refines Weapons (+1 to +10) at the Blacksmith."},
	"elunium": {"name": "Elunium", "type": "ore", "price": 400, "icon": "res://assets/icons/ore.png", "desc": "Refines Armor/Shield/Headgear at the Blacksmith."},

	# Weapons
	"main_gauche": {"name": "Main Gauche [2]", "type": "equip", "slot": "weapon", "wtype": "dagger", "wlv": 1, "atk": 38, "matk": 0, "slots": 2, "price": 320, "icon": "res://assets/icons/sword.png", "desc": "Crisp novice dagger with 2 card slots."},
	"bastard_sword": {"name": "Bastard Sword [2]", "type": "equip", "slot": "weapon", "wtype": "sword", "wlv": 2, "atk": 92, "matk": 0, "slots": 2, "price": 1200, "icon": "res://assets/icons/sword.png", "desc": "Balanced knight's broadsword."},
	"claymore": {"name": "Valkyrie Claymore [3]", "type": "equip", "slot": "weapon", "wtype": "twohand", "wlv": 3, "atk": 152, "matk": 0, "slots": 3, "price": 3400, "icon": "res://assets/icons/sword.png", "desc": "High-tier greatsword built for bosses."},
	"arc_wand": {"name": "Arc Wand [2]", "type": "equip", "slot": "weapon", "wtype": "staff", "wlv": 3, "atk": 34, "matk": 95, "int": 3, "slots": 2, "price": 1600, "icon": "res://assets/icons/staff.png", "desc": "Arcane crystal staff (+95 MATK, +3 INT)."},
	"hunter_bow": {"name": "Hunter Bow [2]", "type": "equip", "slot": "weapon", "wtype": "bow", "wlv": 3, "atk": 118, "matk": 0, "dex": 3, "slots": 2, "price": 1800, "icon": "res://assets/icons/bow.png", "desc": "Precision longbow (+3 DEX)."},

	# Armor / Shield / Headgear
	"cotton_shirt": {"name": "Adventurer Tunic [1]", "type": "equip", "slot": "armor", "def": 10, "slots": 1, "price": 220, "icon": "res://assets/icons/armor.png", "desc": "Light cloth tunic."},
	"chain_mail": {"name": "Chain Mail [1]", "type": "equip", "slot": "armor", "def": 28, "slots": 1, "price": 1400, "icon": "res://assets/icons/armor.png", "desc": "Sturdy Midgard steel links (+28 Hard DEF)."},
	"buckler": {"name": "Royal Buckler [1]", "type": "equip", "slot": "shield", "def": 16, "slots": 1, "price": 900, "icon": "res://assets/icons/armor.png", "desc": "Reliable round shield."},
	"winged_circlet": {"name": "Valkyrie Circlet [1]", "type": "equip", "slot": "headgear", "def": 8, "all_stats": 1, "slots": 1, "price": 1500, "icon": "res://assets/icons/armor.png", "desc": "Iconic winged headgear (+1 All Stats)."},

	# Monster Cards (Classic RO Multiplicative Build Crafters!)
	"card_poring": {"name": "Poring Card", "type": "card", "target_slot": "armor", "luk": 3, "flee": 5, "price": 600, "icon": "res://assets/icons/card.png", "desc": "[Armor] LUK +3, FLEE +5."},
	"card_drops": {"name": "Drops Card", "type": "card", "target_slot": "weapon", "dex": 3, "hit": 10, "price": 700, "icon": "res://assets/icons/card.png", "desc": "[Weapon] DEX +3, HIT +10."},
	"card_wolf": {"name": "Wolf Card", "type": "card", "target_slot": "weapon", "atk": 18, "crit": 4, "price": 1100, "icon": "res://assets/icons/card.png", "desc": "[Weapon] ATK +18, CRIT +4."},
	"card_willow": {"name": "Willow Card", "type": "card", "target_slot": "headgear", "max_sp": 80, "int": 2, "price": 1100, "icon": "res://assets/icons/card.png", "desc": "[Headgear] Max SP +80, INT +2."},
	"card_skel_worker": {"name": "Skel Worker Card", "type": "card", "target_slot": "weapon", "size_bonus": {"Medium": 0.20}, "atk": 10, "price": 1800, "icon": "res://assets/icons/card.png", "desc": "[Weapon] +20% DMG vs Medium, ATK +10."},
	"card_gargoyle": {"name": "Gargoyle Card", "type": "card", "target_slot": "weapon", "race_bonus": {"Undead": 0.25}, "price": 2000, "icon": "res://assets/icons/card.png", "desc": "[Weapon] +25% DMG vs Undead."},
	"card_dark_lord": {"name": "Dark Lord MVP Card", "type": "card", "target_slot": "armor", "all_stats": 4, "elem_bonus": {"Undead": 0.25, "Shadow": 0.25}, "price": 9999, "icon": "res://assets/icons/card.png", "desc": "[Armor] MVP Relic: +4 All Stats, +25% vs Undead/Shadow!"},
}

const MONSTERS := {
	"poring": {
		"name": "Poring", "lv": 1, "hp": 65, "atk": 9, "def": 2, "mdef": 5, "flee": 12,
		"element": "Water", "size": "Medium", "race": "Plant", "ai": "passive", "speed": 2.4,
		"base_exp": 24, "job_exp": 18, "zeny": [14, 28],
		"sprite": "res://assets/sprites/monsters/poring.png", "normal": "res://assets/sprites/monsters/poring_normal.png",
		"scale": 1.15, "drops": [["red_potion", 0.45], ["card_poring", 0.08]]
	},
	"drops": {
		"name": "Drops", "lv": 3, "hp": 95, "atk": 13, "def": 3, "mdef": 5, "flee": 15,
		"element": "Fire", "size": "Medium", "race": "Plant", "ai": "passive", "speed": 2.6,
		"base_exp": 38, "job_exp": 28, "zeny": [22, 40],
		"sprite": "res://assets/sprites/monsters/drops.png", "normal": "res://assets/sprites/monsters/drops_normal.png",
		"scale": 1.18, "drops": [["red_potion", 0.4], ["card_drops", 0.08]]
	},
	"lunatic": {
		"name": "Lunatic", "lv": 4, "hp": 110, "atk": 15, "def": 4, "mdef": 8, "flee": 20,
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
		"name": "Elder Willow", "lv": 18, "hp": 520, "atk": 48, "def": 16, "mdef": 22, "flee": 34,
		"element": "Fire", "size": "Medium", "race": "Plant", "ai": "aggressive", "speed": 3.0,
		"base_exp": 240, "job_exp": 195, "zeny": [120, 210],
		"sprite": "res://assets/sprites/monsters/willow.png", "normal": "res://assets/sprites/monsters/willow_normal.png",
		"scale": 1.55, "drops": [["blue_potion", 0.45], ["elunium", 0.18], ["card_willow", 0.08]]
	},
	"spore": {
		"name": "Spore", "lv": 13, "hp": 340, "atk": 36, "def": 10, "mdef": 12, "flee": 30,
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
		"name": "Dark Lord [MVP]", "lv": 45, "hp": 5800, "atk": 132, "def": 32, "mdef": 30, "flee": 56,
		"element": "Undead", "size": "Large", "race": "Demon", "ai": "mvp", "speed": 3.6,
		"base_exp": 3600, "job_exp": 2800, "zeny": [2200, 3800],
		"sprite": "res://assets/sprites/monsters/dark_lord_mvp.png", "normal": "res://assets/sprites/monsters/dark_lord_mvp_normal.png",
		"scale": 3.0, "is_mvp": true,
		"drops": [["oridecon", 1.0], ["elunium", 1.0], ["claymore", 0.45], ["card_dark_lord", 0.35]]
	},
}

const ZONES := {
	"town":   {"name": "Prontera Plaza", "bgm": "bgm_town", "subtitle": "Safe Haven — Midgard Capital", "safe": true},
	"meadow": {"name": "Sunlit Meadow", "bgm": "bgm_meadow", "subtitle": "South Field (Lv 1–12)", "safe": false},
	"woods":  {"name": "Whispering Woods", "bgm": "bgm_woods", "subtitle": "Ancient Forest (Lv 12–28)", "safe": false},
	"crypt":  {"name": "Sunken Crypt", "bgm": "bgm_crypt", "subtitle": "MVP Dungeon (Lv 26–50)", "safe": false},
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
