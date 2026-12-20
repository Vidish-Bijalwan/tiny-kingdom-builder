# Bladebound: Floating Castle

Original floating-castle action RPG in Godot 4, inspired by the *fantasy* of
floor-clearing dungeon anime — original name, world, characters and lore
(no copyrighted IP, no ripped assets).

## Play
Open `project.godot` in Godot 4 and press F5. Create your climber
(18 characters, 19 weapons, shields, helmets, cape, pauldrons), then dive in.

## Controls
- **Mouse look** (always on): move mouse up = look at the sky, down = ground.
  Arrow keys / Q also turn the camera. Wheel zooms.
- WASD move · **Shift** hold to sprint, tap to toggle ninja sprint (stamina)
- Left-click sword combo
- **FPP catapult aim (proper aimed mode): hold RMB** to switch to
  first-person. Mouse aims direction + launch angle. **1/2/3/F** select
  the power (Fireball / Frost Nova / Lightning / Dash Slash), then
  **hold LMB and pull the mouse down/back to charge** — the dotted arc,
  landing ring and AoE ring preview the real trajectory — and
  **release LMB to launch**. Release RMB (or Esc) to return to
  third-person. While aiming you strafe slowly; movement locks while
  charging. Fireball/Frost fly the arc, Lightning strikes the ring,
  Dash distance scales with power.
- Quick-tap **1** Fireball · **2** Frost Nova · **3** Lightning ·
  **F** Dash Slash still casts instantly outside FPP for fast combat
  (soft lock-on; the crosshair ring was removed — aim by the arc/ring).
- **4** HP potion · **5** MP potion · **Ctrl/C** block (tap just before
  impact to **parry**) · **Alt** dodge roll (i-frames)
- **J** quest log · **Esc** pause/settings · **F1** help · **F3** FPS +
  auto-quality · **F5** save · **F9** load
- **E** interact: doors, gates, lore plaques, pet animals, portals, **shop counters** (General Store / Blacksmith / Tavern interiors — buy/sell, night closing), **alchemy set** (crafting recipes + free cauldron gift), **anvil** by the blacksmith (weapon/armour upgrades)
- **M** or click minimap: parchment world map (drag pan, wheel zoom,
  click = waypoint, right-click clears) · **I** inventory · **K** skills — 12 skill slots (combat/passive/non-combat, train by use 0–1000, mastery chains unlock Katana/Dual Blades), tab to skill tree (25 nodes, 1 point/level, free respec)
- **H** whistle/mount horse (walk/trot/gallop gaits, horse energy, Space hop) · **Enter** chat · **Esc** pause / close panel (mouse is freed in menus, recaptured on close)
- **Traversal**: hold **W** into glowing-handhold cliffs to climb (stamina; Shift fast, Space leap off, mantle at the top) · **V** or hold Space while falling = glider (W dive, S flare, A/D bank, updraft columns lift + refill stamina) · **X** grapple to glowing anchor rings · **E** board the Lakeside rowboat / horse carts (W/S throttle, A/D steer, Space brake) · **E** at shrines attunes them (unlock + heal + XP), then fast-travel between attuned shrines for gold by distance · swimming has wading/swimming/deep tiers, **Ctrl/C** dives with a breath meter, Space surfaces or leaps out
- **U** challenge a nearby adventurer to a duel (First-Strike / Half-Loss / Full-Loss, 3-2-1 count) · **L** cursor & law panel. ◆ cursor over every head: green law-abiding, yellow duel/caution, orange criminal, red killer. Safe havens (towns/villages) ward all HP loss; striking green in the wilds stains your cursor — wardens arrest criminals into the Emberfall Lockup, or pay the fine / wait it out to restore green
- **Party/raid**: **E** near a town adventurer recruits them (leader + max 6 companions; tank/DPS/healer AI — follow formation, attack, heal, taunt) · **R** Switch (companion dashes in and takes the monster's aggro) · Shift+**R** party order · **F2** party/raid frames panel · **F4** form/disband raid (8 parties A–H) — see `docs/PARTY-RAID-V2.md`
- **Survival** (compact FOOD/REST meters + status chips under the player
  frame): hunger and fatigue drain as you play (faster sprinting, fighting
  and at night). **6** eat best food · **N** elixir · **7** cure (antidote
  for poison, splint for limbs) · **8** healing crystal (full HP, cures,
  mends limbs) · **9** teleport crystal (back to Emberfall, escapes the
  dungeon) · **0** field-repair most-worn gear/bedroll · **Z** bedroll
  sleep in the wild · **P** survival/status panel. **E** at a campfire
  cooks (stew/roast/soup/pie/skewer/bread), **E** at the Tavern bed sleeps
  at the inn (25g, Shift+E suite 60g). Poison/paralysis/dazed and buffs
  show as labelled chips; heavy hits and bad landings injure limbs
  (speed/damage/block penalties) until splinted, slept off, or crystal-mended
- Space jump · R respawn after death
- **Dive intro** on first start (threshold words → tunnel → senses →
  language → welcome → appearance); **Esc** skips to the creator.
  Appearance height scales your climber. Clock/calendar HUD sits above
  chat (date, season, weather); ground surfaces affect speed/footsteps
  (mud/sand/water drag, steep slopes slide)

## World
- Emberfall Town hub (plaza fountain, clock tower, portal pillars, enterable
  houses, alchemy set, NPC adventurers), then an effectively endless
  chunk-streamed open world (40 m chunks, 7x7 loaded around you) over real terrain: hills/valleys, a river with bridges, Mirror Lake (swimming slows you), dirt roads between settlements, and 3 enterable caves. Steep slopes slow/block you; settlements sit on flat pads.
- Villages with names, stories and lore plaques: **Wheatmere** (windmill
  farming village), **Pinehollow** (Hollow Pine forest village),
  **Millbrook** (river + waterwheel + arched bridge), and the capital
  **Aurelion** with a huge enterable palace and the Gilded Throne.
- Landmarks: Golden World-Tree, Verdant Temple ruins, Ruined Tower,
  Ruined City of Swords, floating islands, waterfalls, distant dragons.
- Labyrinth Tower stands beside the boss gate; guard rails ring the
  town-island edge (jumpable, road gaps) — falling from the castle
  edge is fatal
- Defeat the Floor Boss to open the gate, press E at the portal to climb to
  the next floor (repeatable, stronger enemies, distinct palettes).
- **Floor 2 — Amber Wilds** (full zone): savanna/canyon with Canyon Rest +
  Acacia Camp settlements, a 6-quest chain, hyenas/lions/gazelles, Sahra
  the Dust-Crowned on the gate road, and Ambermaw, the Canyon King as
  Floor Boss. **Floor 3 — Frostreach** (full zone): frozen lake, snow
  pines, aurora, Lookout + Cairnkeeper camps, a 6-quest chain, frost
  fauna and Sleetmother, Warden of Frostreach as Floor Boss.
  **Floor 4 — Verdant Ruins** (full zone): jungle-swallowed ruins with
  Fernshade Camp + Vinebridge Post, a 6-quest chain, ruin fauna, Orun
  the Vine Sentinel, and Vesskar, the Rootbound King as Floor Boss.
  Return portals step down one floor. See `docs/FLOORS-2-3.md`.
- 17 named villains/mini-bosses with intro banners, telegraphed unique
  abilities, loot tables and
  enrage; animals (deer, boar, wolf, fox, rabbit, sky finch) you can pet
  for XP or hunt for meat/hide; goblin packs in forest clearings.

## Multiplayer (prototype foundations)
From the creator screen: enter your name, **Host Game** (ENet, port 7777)
or **Join Game** with the host's IP. Synced today: player spawning,
position/rotation/animation, nameplates (name + level), chat broadcast,
party frames. LAN works directly; over the internet the host must
port-forward UDP 7777. This is **not** a full MMORPG yet — roadmap:
dedicated server hosting, accounts/auth, database persistence,
anti-cheat, scaling/sharding. Single-player is fully playable offline.

## Adding your own assets
Drop a `.glb` character into `assets/characters/` and add one entry to
`CHARACTER_REGISTRY` in `scripts/main.gd`. Animations should be named like
the KayKit set (Idle, Walking_A, Running_A/B, Jump_Idle, Jump_Land,
1H_Melee_Attack_*, Spellcast_Shoot/Raise, Hit_A, Death_A, Blocking) with
attachment nodes `handslot.r` / `handslot.l` / `head` for gear. Weapons,
shields and helmets have matching registries.

## Assets & licences
See `ASSETS.md`, `assets/CREDITS-new-assets.md`,
`assets/audio/sfx/CREDITS-ability-sfx.md` and
`assets/village-pack/LICENSE-NOTE.md`. Everything is CC0 except two
CC-BY 3.0 sounds (lightning zap/thunder), credited in the SFX credits file.


## Swarm round (19 Dec 2026)
Textured ground/paths/cobblestone, dense CC0 forest with undergrowth,
instanced grass, water/sky/fog tuning, serif fonts (Cinzel/IM Fell,
OFL), parchment map grain/hatching, pause/settings/help/quest-log/
death screens, main+side quests, bounty board data, economy/weather/
save/achievements systems, combat FX (trails, parry, dodge, combo
rank, status), layered music/ambience/footsteps/UI audio, FPS
auto-quality. Full 160-item list with status: `docs/IMPROVEMENTS.md`.
Credits: `assets/CREDITS-*.md`.
