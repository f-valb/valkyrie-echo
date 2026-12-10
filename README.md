# Valkyrie Echo

A standalone native **3D Fantasy Action-RPG** for macOS and desktop built in **Godot 4.7.2 (Forward+ Vulkan / Metal)** — featuring photo-matched Southeast Asian landmarks (**Marina Bay — Singapore** and **Intramuros — Manila Plaza** with 3D Jeepneys), 7 playable job classes, monster taming & battle pets, live clothes dyes, 8 connected 3D zones, and 3 World Bosses.

---

## Screenshots

### Marina Bay — Singapore (Landing Hub) & Grand Paladin
![Marina Bay Singapore and Grand Paladin](docs/screenshots/marina-bay-paladin.png)
*Photo-matched Marina Bay Sands (3 flared glass towers + cantilevered Sands SkyPark), ArtScience lotus museum, Singapore Flyer, Merlion pier, Helix Bridge, Esplanade domes, and Supertrees — featuring the Grand Paladin with animated angelic wings, floating halo, gilded pauldrons, royal cape, and sacred ground aura.*

### Intramuros — Manila Plaza, 3D Jeepneys & Tamed Companion Pet
![Intramuros Manila Plaza and 3D Jeepneys](docs/screenshots/intramuros-manila-jeepneys.png)
*Photo-matched Manila Cathedral (3 Romanesque archways, saint statues, rose window, rooftop cross, and bell tower), Fort Santiago stone bastions, Bahay na Bato colonial houses, fiesta banderitas, 4 detailed 3D Philippine Jeepneys, and a live tamed Frost Fox companion pet.*

### Exploration & World Boss Biomes
| Frostpeak Glaciers (Lv 32–55) | Obsidian Caldera (Lv 45–65) |
| --- | --- |
| ![Frostpeak Glaciers](docs/screenshots/frostpeak-glaciers.png) | ![Obsidian Caldera](docs/screenshots/obsidian-caldera.png) |

![Sunscorch Wastes](docs/screenshots/sunscorch-wastes.png)
*Sunscorch Wastes (Lv 20–36) — golden desert dunes, oasis, and sandstone ruins.*

---

## Key Features

- **8 Connected 3D Zones:**
  - **Marina Bay — Singapore** *(Safe Landing Hub)*
  - **Intramuros — Manila Plaza** *(Philippine Heritage, Lv 15–32)*
  - **Aurelia Plains** *(Starter Meadow, Lv 1–12)*
  - **Elderglen Forest** *(Ancient Woods, Lv 10–22)*
  - **Sunscorch Wastes** *(Desert Ruins, Lv 20–36)*
  - **Ashen Catacombs** *(Gothic Dungeon + **Dread Archlich [BOSS]**, Lv 22–40)*
  - **Frostpeak Glaciers** *(Alpine Snow + **Glacier Sovereign [BOSS]**, Lv 32–55)*
  - **Obsidian Caldera** *(Volcanic Lava + **Inferno Overlord [BOSS]**, Lv 45–65)*
- **7 Playable Job Classes with Distinct 3D Silhouettes:**
  - **Paladin:** Grand taller frame, animated golden-ivory angelic wings, spinning floating halo, gilded pauldrons, royal cape, and sacred aura (*Holy Smite, Sanctuary Light, Divine Aegis, Grand Judgement*).
  - **Swordsman:** Iron vanguard with kite shield & plume (*Bash, Magnum Break, Endure, Provoke*).
  - **Berserker:** Curved ivory war-horns, spiked pauldrons & molten aura (*Skull Cleave, Whirlwind Cleave, War Cry, Earthshaker*).
  - **Assassin:** Twin crossed glowing violet katars & shadow scarf (*Venom Fang, Shadow Flurry, Smoke Veil, Crimson Tempest*).
  - **Mage:** Orbiting glowing cyan arcane crystal orb (*Fire Bolt, Cold Bolt, Lightning Bolt, Storm Gust*).
  - **Archer:** Leather arrow quiver with fletched arrows (*Double Strafe, Arrow Shower, Improve Concentration*).
  - **Novice:** Adventurer backpack & bedroll (*First Aid*).
- **Live Clothes Color Customization (`Alt+Q` / `Equip`):** Choose from 10 curated dye presets or any custom color via the live color picker — updates armor, cape, and class trim in real time.
- **Monster Taming & Companion Pets (`T` / `Alt+P`):** Weaken any non-boss monster and press `T` to throw a **Taming Collar** or **Golden Taming Orb**. Tamed pets follow you across every zone in 3D, attack your combat targets automatically, grant passive `+ATK`, and level up Bond (*Cordial → Loyal → Devoted*) with **Savory Pet Treats**.
- **Modern Forward+ 3D Pipeline:** ACES Filmic tonemapping, 2K Poly Haven panoramic HDRI skyboxes, SDFGI global illumination, SSR, SSAO/SSIL, volumetric fog, dynamic day/night cycle, toggleable rainstorm (`F8`), 3D weapon slash ribbons, ground-projected combat decals, hit-stop, and floating damage numbers.
- **Full RPG Progression & GM Console (`F12`):** Stat allocation (`STR/AGI/VIT/INT/DEX/LUK`), skill trees, 17+ weapons, armors, soul cards, blacksmith refinement (`+1` to `+10`), Bayfront Steward storage & warps, and built-in GM commands (`@maxlevel`, `@allskills`, `@job <class>`, `@warp <zone>`, `@tame <monster_id>`, `@help`).

---

## Controls

| Input | Action |
| --- | --- |
| **Left-Click** | Move / Attack monster / Talk to NPC / Pick up loot |
| **WASD** / **Arrow Keys** | Move relative to the camera; cancels click-to-move |
| **Space** / **Shift** | Evade roll in the movement or facing direction, with brief invulnerability |
| **Right-Drag** or **`Q` / `E`** | Orbit 3D third-person camera |
| **Mouse Wheel** | Zoom camera in / out |
| **`1`–`6`** | Trigger hotbar skills or potions |
| **`T`** | Tame nearby monster (uses Taming Collar or Golden Taming Orb) |
| **`C` / `Insert`** | Sit / Stand (2× HP & SP regeneration) |
| **`Alt+A` / `Alt+Q` / `Alt+E` / `Alt+S` / `Alt+P`** | Toggle Stats, Equipment & Clothes Color, Inventory, Skills, Pets |
| **`F8`** | Toggle rainstorm weather |
| **`F12`** or **`/`** | Open GM Cheat Console / enter `@` commands |

Use **Camera shake** above the hotbar to turn combat camera shake off. The setting is saved separately from your character.

---

## Running & Building

1. Install **Godot 4.7.2-stable** (Forward+ / Vulkan or Metal).
2. Clone this repository and open `project.godot` in Godot, or run from the CLI:
   ```bash
   godot4 --rendering-driver vulkan --rendering-method forward_plus --path .
   ```
3. Export a standalone universal macOS build:
   ```bash
   godot4 --headless --path . --export-release "macOS" builds/macos/ValkyrieEcho-macOS.zip
   ```

The title screen offers **Continue** when a usable local save is available. **New Game** starts
fresh and asks for confirmation before replacing an existing save. The game autosaves every
30 seconds, on zone transitions, and when you close the game window. Continue returns you
to the last zone's entry point.

Run the save and movement regression tests with isolated user-data directories:

```bash
XDG_DATA_HOME="$(mktemp -d)" godot4 --headless --path . tests/save_manager_test.tscn
XDG_DATA_HOME="$(mktemp -d)" godot4 --headless --path . tests/player_movement_test.tscn
```

---

## Project Structure

```text
├── project.godot
├── scenes/Main.tscn
├── scripts/
│   ├── Main.gd                     # Zone loading, pet syncing, CLI verification flags
│   ├── autoload/
│   │   ├── GameData.gd             # Zones, classes, skills, weapons, items, monsters & bosses
│   │   ├── GameState.gd            # Player stats, equipment, pets, outfit colors & GM cheats
│   │   ├── SaveManager.gd          # Versioned local saves and autosave
│   │   └── AudioManager.gd         # Procedural BGM & combat SFX
│   ├── entities/
│   │   ├── RiggedCharacter3D.gd    # Rigged 3D models, distinct class gear & outfit tinting
│   │   ├── PlayerController.gd     # Movement, combat, skills & monster taming
│   │   ├── MonsterEntity.gd        # Monster/boss AI & combat
│   │   ├── PetEntity.gd            # Live 3D tamed companion pet AI
│   │   └── NPCEntity.gd            # Town & landmark NPCs
│   ├── world/
│   │   ├── ZoneBuilder.gd          # All 8 3D maps (incl. Marina Bay & Intramuros)
│   │   ├── AtmosphereController.gd # 2K HDRI skies, day/night cycle & weather
│   │   └── IsometricCamera.gd      # 3D orbit camera with smooth zoom & DoF
│   ├── ui/MainHUD.gd               # HUD, Pets panel, Clothes Color picker, Shops & Cheats
│   └── vfx/                        # 3D slash ribbons, decals & floating damage numbers
├── shaders/                        # Terrain blend, water, swaying grass, portals & magic circles
└── docs/screenshots/               # Gameplay screenshots
```
