# Bladebound: Floating Castle

An original-IP, third-person action RPG in **Godot 4** — dive into a floating
castle world, climb its floors, master sword skills, explore villages with
their own stories, and face the boss that guards the way up.

> **Status: actively developed, playable work-in-progress.** Built in the open,
> updated in batched, tested rounds. Honest scope: this is a playable
> single-player RPG with early LAN multiplayer foundations — **not** a full
> MMORPG yet. Servers, accounts and persistence come after the game itself is
> great. **Contributions are welcome** — see [CONTRIBUTING.md](CONTRIBUTING.md).

![Town and HUD](docs/images/town-hud.jpg)

| Quest log | Forest |
| --- | --- |
| ![Quest log](docs/images/quest-log.jpg) | ![Forest](docs/images/forest.jpg) |
| **Sunset** | **Treasure map** |
| ![Sunset](docs/images/sunset.jpg) | ![Treasure map](docs/images/treasure-map.jpg) |
| **Floor 2 — Amber Wilds** | |
| ![Floor 2 Amber Wilds](docs/images/floor2-amber-wilds.jpg) | |

## Download & play (no Godot needed)

Alpha test builds: **[v0.2.0-alpha release](https://github.com/Vidish-Bijalwan/tiny-kingdom-builder/releases/tag/v0.2.0-alpha)** — Windows and Linux x86_64 zips, unzip and run `Bladebound.exe` / `./Bladebound.x86_64`. Controls and known bugs are in `README-PLAY.txt` inside each zip.

## How to run (from source)

1. Install **Godot 4.x** (maintainer uses 4.8; 4.3+ should work).
2. Clone and pull the latest `main`:
   ```bash
   git clone https://github.com/Vidish-Bijalwan/tiny-kingdom-builder.git
   cd tiny-kingdom-builder
   git pull
   ```
3. In Godot, open `bladebound-floating-castle/project.godot`, press **F5**.
   First open imports assets — give it a minute.
4. If `git pull` is blocked by Godot-generated `.import` files, close Godot and:
   ```bash
   git stash push -m godot-local -- bladebound-floating-castle/assets bladebound-floating-castle/project.godot
   git pull
   ```
   (Do not pop that stash — those files are tracked in the repo now.)

Target hardware is modest: i3 laptop, Intel UHD, 8 GB RAM, 1280×720,
Compatibility renderer. Quality presets and render/simulation distance
settings are in-game (**F3** performance overlay, **Esc** settings).

The repo root also contains **Tiny Kingdom Builder**, a small low-poly
kingdom builder (open the root `project.godot`).

## Controls (summary)

| Input | Action |
| --- | --- |
| WASD / mouse | Move / look (mouse up = sky, down = ground) |
| Shift | Sprint (hold, or tap to toggle) |
| Space | Jump |
| LMB | Attack |
| Hold RMB | First-person sword-skill aim: 1/2/3/F select, hold LMB pull down to charge, release to launch |
| Ctrl / C | Block |
| Alt | Dodge roll |
| E | Interact (doors, NPCs, shops, anvil, cauldron, portals) |
| I / K / J / M | Inventory / Skills / Quest log / Treasure map |
| 4 / 5 | Drink HP / MP potion |
| H | Horse mount |
| F1 / F3 / Esc | Help / FPS + auto-quality / Pause & settings |

## What's in the game today

**World**
- Floating-castle floors with a Labyrinth Tower and floor boss gating the way
  up; Floor 1 (Verdant), Floor 2 (Amber Wilds) and Floor 3 (Frostreach) in
  progress, each with its own climate, geography and theme.
- Real heightfield terrain: mountains, cliffs, valleys, rivers, a lake,
  waterfalls, caves with chests/ore/torches, roads and bridges. Towns sit on
  flat pads by design — walk out of town for elevation.
- Named villages with stories — Emberfall, Wheatmere, Pinehollow, Millbrook —
  and Aurelion, the capital with its palace and Gilded Throne lore.
- Day/night cycle with sun, moon and stars, weather (rain, storms), seasons,
  an in-world calendar and clock HUD.
- Ground detail: sand/dirt/mud/gravel/snow surfaces, path ruts, footprints,
  surface footstep sounds and dust, slope sliding.
- Unique trees: per-tree seeded variation (species, lean, canopy, colour, age)
  so no two trees look identical.

**Characters & combat**
- Dive intro (senses check, reflection/creator), 18 selectable characters,
  hair/eye/style/height customisation, 19 weapons plus shields, helmets,
  pauldrons and capes.
- Sword skills with pre-motion glow, system assist and post-motion delay;
  normal attacks, block/parry, dodge i-frames, combo ranks, status effects,
  orange damage flecks (no blood), phantom-ache debuff.
- 15 named villains, floor bosses with multiple HP bars, animals you can pet
  or hunt, loot/XP/potions/alchemy, Battle Results screen.

**Systems**
- Quests: main chain across villages to the boss and next floor, side quests,
  bounty board, parchment quest log and treasure map with waypoints.
- Shop / inn / blacksmith / crafting screens, skill tree (25 nodes) and
  skill slots trained by use (0–1000), weapon appraisal
  (Sharpness/Quickness/Accuracy/Heaviness/Durability), durability and
  immortal objects, heal/teleport/portal crystals.
- Hunger and fatigue, cooking, safe zones, colour cursors, duels, PK rules,
  guilds, friends list, jail, town guards, drowning, broken-limb status.
- Save/load, achievements, lore collectibles, music/ambience/footsteps/UI
  audio with a mixer.
- Multiplayer foundations: ENet host/join by IP (UDP 7777), nameplates,
  party frames, chat, NPC adventurers. Two-instance sync is still being
  verified — treat MP as experimental.

**UI**
- Ancient parchment/bronze HUD: portrait medallion, HP/MP/stamina bars,
  compass, minimap, quest tracker, chat with channel tabs, carved hotbar,
  boss bar, pause/settings/help/death screens. Cinzel / IM Fell / Alegreya
  fonts (OFL).

## Progress update — December 2026

Built from scratch in December 2026 in rapid, tested rounds: core RPG loop,
open-world chunk streaming, villages and palace, treasure map, FPP
catapult-style sword-skill aiming, shop/crafting/skill-tree screens, terrain
heightfield, ancient UI kit, HUD redesign, SAO-style mechanics mapping
(`bladebound-floating-castle/docs/MECHANICS-MAP.md`), a 160-item improvement
list, environment pass (water/sky/vegetation), low-resolution texture fix,
unique trees, and Floors 2–3.

**Known issues being fixed right now** (playtest-reported, priority):
- Character death/respawn flow bugs
- Some weapons/shield/helmet/cape assets glitched or invisible
- White patches/grids and clipping/flicker while moving (z-fighting audit)
- Lag — Minecraft-style optimisation in progress: chunk streaming (only nearby
  chunks loaded/active), merged chunk geometry, frustum/occlusion/entity
  culling, texture atlas, separate render vs simulation distance, entity
  activation throttling, spatial hashing, async chunk generation
- Codebase structure: splitting the large main script into modules and a
  proper `main` / `dev` / feature-branch model (see CONTRIBUTING.md)

## Roadmap

- Finish bug/optimisation round; smooth play on i3/UHD
- Complete Floors 2–3 content, more quests and villains
- Armour sets, accessories, fishing, controller support
- Deeper multiplayer (party/raid, guilds) — servers later, playable first
- More floors, each a new climate and theme

## Contributing

Open to contributions of all sizes — bug reports, quests/lore, art, audio,
code, testing, docs. Start with [CONTRIBUTING.md](CONTRIBUTING.md), the
[Code of Conduct](CODE_OF_CONDUCT.md), and the issue templates. Good first
areas: playtesting + performance reports, quest writing, CC0 props, UI polish,
accessibility, localisation.

## Credits & licences

- Code and original content: MIT — see [LICENSE](LICENSE).
- Third-party assets keep their own licences (mostly CC0, some CC-BY, OFL
  fonts). Details in [ASSETS.md](ASSETS.md) and the `CREDITS` files in the
  asset folders. KayKit character/animation assets, Quaternius models and
  other free packs are credited there.
- Bladebound is an original work. It is not affiliated with any existing
  game, anime or franchise, and contains no ripped assets.
