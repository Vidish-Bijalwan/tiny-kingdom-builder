# Free asset sources — everything (all verified free for commercial use)

## 3D models / environments
- KayKit (kaylousberg.itch.io) — CC0. Medieval Hexagon (in use), Dungeon,
  Character packs (Adventurers/Skeletons), City Builder, Furniture.
- Kenney (kenney.nl/assets) — CC0. Fantasy Town, Castle, Nature, Dungeon,
  characters, UI, audio. The single best all-round free library.
- Quaternius (quaternius.com) — CC0 free packs: Medieval Village, RPG
  characters with animations, monsters, nature, weapons.
- Poly Haven (polyhaven.com) — CC0 HDRIs, textures, some models.
- ambientCG (ambientcg.com) — CC0 PBR textures/materials.

## Characters & animations
- Mixamo (mixamo.com) — free rigged characters + animations (Adobe account).
- KayKit Character Pack / Quaternius Animated Characters — CC0, game-ready.
- Godot Asset Library — free Godot-ready packs inside the editor.

## Sound effects & music
- Kenney Audio (kenney.nl) — CC0: RPG Audio (in use now), Impact Sounds,
  Interface Sounds, Music Jingles, Voiceover.
- Freesound (freesound.org) — filter licence to CC0 only.
- OpenGameArt (opengameart.org) — check each item's licence (CC0/CC-BY).
- Pixabay Music/SFX (pixabay.com) — free, no attribution.
- Incompetech / Kevin MacLeod — CC-BY music (credit required).

## UI, icons, fonts
- Kenney UI Pack + Game Icons — CC0.
- game-icons.net — CC-BY icons (credit).
- Google Fonts (fonts.google.com) — OFL: Cinzel (fantasy titles),
  Alegreya, IM Fell for RPG feel.
- itch.io free asset section — filter "free", always check licence per pack.

## Rules
1. CC0 first; CC-BY only with credit in CREDITS; never NC/ND for shipping.
2. Keep licence file beside assets. One art style per game.
3. Copy only what we use into the repo.

## Collected 2026-12-19 (downloaded into assets/, all CC0)
- Characters: KayKit Adventurers (Kay Lousberg, CC0) — Knight.glb +
  Rogue_Hooded.glb, rigged, 76 animations each (Idle, Running, attacks,
  Death, Jump...). Source: github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0
  Licence file: assets/characters/LICENSE-KayKit-Adventurers.txt
- Enemies: KayKit Skeletons (CC0) — Skeleton_Warrior.glb +
  Skeleton_Minion.glb, rigged, 95 animations each.
  Source: github.com/KayKit-Game-Assets/KayKit-Character-Pack-Skeletons-1.0
  Licence file: assets/enemies/LICENSE-KayKit-Skeletons.txt
- Weapons: KayKit Adventurers (CC0) sword_1handed, sword_2handed,
  axe_1handed, shield_round (+ textures) in assets/weapons/.
- Props/nature: KayKit Medieval Hexagon (CC0) well, wood/stone fences,
  walls + gate, tree clusters A/B, hills, mountain, barrel, crates, tent
  in assets/props/ (same licence as assets/kaykit/LICENSE-KayKit.txt).
- SFX: Kenney Impact Sounds (CC0, via github.com/Boyquotes mirror) grass
  footsteps x5, metal/punch/soft impacts in assets/audio/sfx/;
  Kenney Music Jingles (CC0) level-up + victory jingles;
  "3 Melee sounds" by remaxim/qubodup (CC0, opengameart.org) sword_swing,
  melee_swing, enemy_attack wav.
- Music: "Story Time" by Augmentality (CC0, opengameart.org) and
  "Shrine" by yd (CC0, opengameart.org) in assets/audio/music/.
  Credit appreciated but not required for any of the above.

## Magic VFX (added 19 Dec 2026)
- Kenney Particle Pack by Kenney (CC0 1.0) — https://kenney.nl/assets/particle-pack
  via Godot packaging https://github.com/Calinou/kenney-particle-pack
  Files in `assets/vfx/`: flame_01/03, magic_01/03, spark_05, circle_05,
  light_01, flare_01, smoke_04, star_01 + licence file. Used as billboard
  particle/sprite textures for fireball, frost nova, lightning, dash trail.
- Spell effects themselves are procedural (CPUParticles3D + emissive
  materials + OmniLight3D flashes) built in scripts/main.gd.
- Researched alternatives: OpenGameArt CC0 spell sprites (2D Spell Effects
  by Mikodrak, Fireball Effect by Cethiel, lightning by wreaderror) — 2D
  pixel sprites, not used; Kenney textures fit the 3D look better.
