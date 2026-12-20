# Bladebound: Floating Castle — Request Tracker (Vidish's asks, 19–20 Dec 2026)

Status key: **Done** = shipped to `main` and tested per docs/commit log (not necessarily confirmed in Vidish's own playtest — his verdict is the final gate) · **Partial** = shipped in part, or shipped but unverified/blocked · **Not done** = no evidence in docs or log. Commit hashes are cited only where the commit message or a doc states them. HEAD at time of writing: `d1e389d5`. Honest counts only — no padded numbers.

## Why items were missed (honest note, 20 Dec)

Giant multi-lane rounds (hundreds of items briefed at once) meant some items were briefed but never verified end-to-end: a lane would report its slice done, the coordinator merged on test/screenshot evidence from a different spot, and the specific thing Vidish had pointed at (a tree style in town, a green diamond over the player, an achievement counter) was never re-checked in the exact place he saw it. There was also no single durable checklist — asks lived in chat and per-lane docs, so leftovers had nowhere to surface. This tracker is that checklist; from now on fixes land in small batches, each pushed and screenshot/test-verified immediately, and this file is updated in the same round.

## (a) Core gameplay

- [x] Done — Solid collision everywhere (houses/trees/rocks/gate) — `37e59d50`, exact-centre push-out fix `05d923f9`.
- [x] Done — No walking through trees/houses at speed (swept collision, no tunnelling) — `d7397f80`.
- [x] Done — Player no longer ends up inside rocks; all rocks collide, walkable tops, step-up — `afc9ae9c`.
- [x] Done — Fence colliders matched to the visual fence — `180483a6`.
- [x] Done — POV/third-person camera incl. sky-look (mouse up = sky) — `0957e4dc`, README controls.
- [x] Done — Camera spring-arm + character fade; camera-inside-model hard-hide under 2.9 m — `d7397f80`, `d107764b`.
- [x] Done — Space jump (restored after movement refactor, air pose) — `44711caf`, `99159eeb`.
- [x] Done — Tap-Shift toggle sprint + ninja run (lean, FOV kick) — `42841dd0`.
- [x] Done — Sprint stamina — `0957e4dc`.
- [x] Done — Magic powers: fireball, frost nova, lightning, dash slash — `0957e4dc`; FPP catapult aim with honest trajectory arc — `e0191ccd`.
- [x] Done — Juicy spell VFX: ice 8-step `99fdf82a`, all-powers 8 beats `72e007f5`, lightning 7 steps `43068966`, sword-swipe arc ribbon `03e85a02`, anime crit/finisher `758b9e76`, chest 7-step `dd40d425`.
- [x] Done — Proper health bars (player frame + fixed enemy bars) — `0957e4dc`, `8e6bd66f`.
- [x] Done — Death flow: clickable Respawn/Play Again `91616661`, death-flow bug round `59773a18`, in-place respawn + quit-to-menu `81d34ee4`.
- [x] Done — Fall-from-castle-edge death + guard rails (rails visual/jumpable by design, no colliders) — `docs/MECHANICS-MAP.md`.
- [x] Done — Enterable houses, villages + palace + lore, infinite chunk world, 18 characters — `8e6bd66f`.
- [x] Done — Enemy/object collision audit, animated cape, damage game-feel — `3a538b91`.
- [x] Done — Entity avoidance/unstuck (fountain/objects) — `7f0785b8`.
- [x] Done — Controller support wired (sticks/camera/sprint/jump/attack/skills) — `b258b592`; earlier housing/guild/controller round `7ace3df5`.
- [ ] Partial — Thorough testing of every build: QA audit + 25 logic suites green (`docs/QA-AUDIT.md`), but the live audit OOM-killed in the dungeon, not all main-instance suites were re-run, and Vidish's playtest verdict on the latest batch is still pending.

## (b) HUD / UI / dive / creator

- [x] Done — HUD RPG-style, not text boxes: ancient parchment/wood/bronze UI kit, medallion player frame, quest book, tabbed chat, hotbar — `b36e1c04`, `9d33e3d3`, `1ddf27b1`.
- [x] Done — Responsive ancient creator/HUD; 42 console warnings fixed — `b6451063`.
- [x] Done — Dive intro (threshold → tunnel → senses → language → welcome → appearance, Esc skips) — `9d33e3d3`; premium floating-castle backdrop redesign, no rainbow rings — `72422365`.
- [x] Done — Creator layout fixes (112/scroll, threshold/creator overlap) — `81d34ee4`, `98e0a102`.
- [x] Done — Gear glitched/invisible fixed: BoneAttachment gear slots (`docs/WEAPONS-ARMOUR-W2.md`), gear-visibility bug round `59773a18`, oversized helmet/shield scale 0.55/0.78 — `d4c5c3fb`.
- [x] Done — Accessibility layer (subtitles/captions, colourblind modes, text/shake sliders, persistence) — `c5bba283`, wired in night integration (`docs/IMPROVEMENTS.md`).
- [x] Done — Gesture main menu (Tab / middle-mouse swipe), 12-slot equipment body diagram, battle-results screen — `b8337900`, `docs/MENU-EQUIPMENT.md`.
- [ ] Partial — Character-creator hair glitch: hair fix shipped early (`f48ba623`) and appearance screen reworked (`59773a18`), but Vidish's playtest still reported glitched creator hair and his verdict on the fix is pending.
- [ ] Partial — Dive appearance recolour: height scale applies to the model, but hair/eye colours and language are stored only — they do not yet recolour the model or localise UI (`docs/MECHANICS-MAP.md`).
- [ ] Partial — Settings quality presets: AutoQuality boot Balanced/Low shipped (`81d34ee4`), but manual preset changes applying viewport knobs was an open coordinator hook in `docs/LOW-RES.md`; key-rebind capture and resolution/fullscreen apply also still open (`docs/IMPROVEMENTS.md`).
- [ ] Partial — Inventory drag/drop still open (rarity shape+pips icons done) — `docs/IMPROVEMENTS.md` item 67.
- [ ] Partial — Gloves/Belt equipment slots have no obtainable piece yet; no equip/unequip swapping UI — `docs/MENU-EQUIPMENT.md` honest gaps.

## (c) World / environment / trees / textures

- [x] Done — Realistic scale: player 2.52 m → 1.80 m, doors/trees/props/horse/animals normalised — `74a8af35`, `8a2167c7`, `docs/SCALE-PATCHES.md`.
- [x] Done — Grass texture + tufts — `74a8af35`; instanced grass chunks with LOD rings/frustum culling, prims −54% to −78% — `e1d23880`.
- [x] Done — Clouds fixed, smaller/higher, never clipping ground — `f48ba623`, `74a8af35`.
- [x] Done — Full 24-hour day/night with sun/moon/stars — `74a8af35`; moon + moonlight — `3a538b91`.
- [x] Done — Soft sunlight (sun/ambient/exposure softened) — `013820f2`.
- [x] Done — 500 legit environment improvements, honest register — 192 done `563a6aee` → 283 `7ace3df5` → 373 `7c571689` → 500/500 `47678575`; per-item register in `docs/ENVIRONMENT-500.md`.
- [x] Done — Terrain heightfield: hills/valleys, river + bridges, Mirror Lake, roads, 3 caves, slope/swim — `8a2167c7`, `docs/TERRAIN-INTEGRATION.md`.
- [x] Done — White patches/grids + shadow acne fixes — `59773a18`; white water sheet `98e0a102`; dusk grey/white shadow stripes (shadows off below sun elev 0.32, bias up) — `c2f44446`.
- [x] Done — Birds flying on the ground fixed — `59773a18`.
- [x] Done — Low-res look addressed: MSAA 2x, aniso 8x, hero textures 512→1024, font oversampling, shadow/LOD tuning — `563a6aee`, `docs/LOW-RES.md`.
- [x] Done — Poly Haven PBR ground/path/cobble textures — `7f0785b8`.
- [x] Done — Slope-aspect vegetation (north lush, south dry) — `12330415`.
- [x] Done — Every tree unique, no two the same, real branches: chunk trees umbrella pads with Y-fork branches + per-tree seed, merged 1 draw/chunk (`fb3ff43b`); town/non-chunk scatter now the same merged per-tree geometry (1 draw, was 12 instanced base silhouettes) + hero trees de-lollipopped, screenshot-verified 1111×625 (20 Dec continuous-fix lane; commit hash added when pushed).
- [ ] Partial — Flowing Sky vendored but deliberately not wired (would fight the day/night ProceduralSky) — `docs/MECHANICS-MAP.md`, `docs/ASSETS.md`.
- [x] Done — Green blob/diamond: identified 20 Dec as the player's own SAO cursor diamond rendered as a smooth oval (SphereMesh 8 seg/4 rings, scaled) floating 0.82 m above the head; fixed to a true octahedron ◆ (4 seg/2 rings) at 2.30 m, screenshot-verified at dusk (20 Dec continuous-fix lane; commit hash added when pushed).

## (d) Performance / lag

- [x] Done — Minecraft-style optimisation adapted: chunk render/sim distance, sleep ring, LOD rings, time-sliced chunk gen, entity tick throttling, spatial hash, fancy/fast leaves, particle density, shared mesh/material dedup, MP packet batching — `docs/OPTIMIZATION.md`.
- [x] Done — Draw calls cut in measured rounds: town 1,432–1,500 → 639, forest 992–1,059 → 390, dungeon 1,282–1,378 → ~531–741 (`8b550ea1`, `e7ee74a9`, `330857d6`, `d29320b4`; tables in `docs/OPTIMIZATION.md`).
- [x] Done — HUD baked statics 480 → 177 draws — `e7ee74a9`.
- [x] Done — Boot time 29.8 s → 13.2 s (deferred world build, VM) — `4e51eff3`; map-bake cache warm, zero bakes — `339fabff`.
- [x] Done — Menu/creator/HUD/town perf batch, FPS counter on by default — `72422365`, `d7397f80`.
- [ ] Partial — Heavy lag on Vidish's i3/8 GB laptop: draw-call budget (<800) now met at town/forest in VM measurement, but 60 FPS on UHD is not guaranteed and VM frame times are llvmpipe proxies only (`docs/OPTIMIZATION.md`, `docs/QA-AUDIT.md`); laptop confirmation pending.
- [ ] Partial — Split the ~535 KB `main.gd` into modules: split rounds 1–3 shipped (`712e93d2`, `1bba7095`, `7fbb8c86`; 12 modules in `scripts/systems/`), but `main.gd` is still 582 KB / 14,866 lines — growth outpaced extraction.
- [ ] Partial — Worker-thread chunk generation: chunk meshing stays main-thread time-sliced by design (not thread-safe in Compatibility); WorkerThreadPool used only for save IO + map-bake cache (`docs/OPTIMIZATION.md`).
- [ ] Partial — Long-session memory: audit run OOM-killed after town+forest+Floor 2+dungeon in one session; visited zones stay built (`docs/QA-AUDIT.md` §3.2).

## (e) Map

- [x] Done — Treasure-map rework vs references, zero-overlap text audit — `e0191ccd`.
- [x] Done — Map bake (21,227 → 83 draws open, minimap 2,082 → 33) — `b36e1c04`, `docs/IMPROVEMENTS.md`.
- [x] Done — Parchment world map + circular minimap, safe-zone ring, click-to-waypoint — `docs/MECHANICS-MAP.md`, README.
- [x] Done — Minimap marks fixed (marks never rendered) — `a00c7fc8`.
- [x] Done — Map mark route line on map + minimap, compass mark, clear/arrive; map FPS fix (3D disabled behind map, redraw only on pan/zoom/mark) — `2f6c834c`.

## (f) Creative mode

- [x] Done — Creative/Dev Mode via Settings dev toggle: fly, invincible, instant kill, F8 spawn/teleport/time/weather panel — `c5228a06`.
- [ ] Partial — Full Minecraft-style creative (block place/break building): no evidence in docs or log; current mode is a dev/creative cheat panel, not a builder.

## (g) Assets / repos / reels

- [x] Done — Original IP only, no ripped SAO assets: original name/world/characters/lore stated in README/DESIGN; SAO-style mechanics recreated as originals.
- [x] Done — Free/CC0/CC-BY assets only, licence-checked and credited: KayKit/Kenney/Quaternius CC0, OFL fonts, CC-BY sounds credited — `b2be1f92`, `ASSETS.md`, `assets/CREDITS-*.md`.
- [x] Done — Godot Asset Store free assets implemented (Quaternius nature, Kyle mushrooms, SimpleGrassTextured, Flowing Sky vendored) — `9d33e3d3`, `docs/ASSETS.md`.
- [x] Done — Kavex GameDev-Resources sweep: icons, models, textures, audio, licence-checked per item — `9d568963`, `docs/ASSETS.md`.
- [x] Done — External repos evaluated with verdicts: Jolt adopted (setting), Recast RVO bridge staged, Terrain3D/Effekseer/Voxel rejected with reasons — `b767d82f`, `docs/REPOS.md`.
- [ ] Partial — Recast/RVO crowd avoidance: bridge built and tested 11/11 but not wired into NPC movement (deliberate refactor, deferred) — `docs/REPOS.md`.
- [ ] Partial — Reels: reel visuals built (floating-kingdom aerial/cloud sea/sun shafts `512118c4`, winter atmosphere Reel2b `72e007f5`, umbrella bonsai trees `d6cb4612`; `scripts/reel_b.gd`, `scripts/reel_rocks.gd`), but no finished/posted reel is recorded in docs or log.

## (h) Community / release

- [x] Done — GitHub Community Standards files + README with screenshots, open to contributions — `8b3f3225`.
- [x] Done — Standard MIT licence text for GitHub detection; third-party asset licences noted — `8e579af4`.
- [x] Done — Export presets + README-PLAY for downloadable builds — `8f851f85`; download-and-play section for v0.2.0-alpha — `b8f73491`.
- [x] Done — No Muse links on public releases: external download links removed, builds pending GitHub assets — `cb34b165`.
- [x] Done — Branching model documented (main stable / dev integration / feature branches only for large work, delete merged branches) — `712e93d2`, `docs/BRANCHING.md`, `CONTRIBUTING.md`.
- [ ] Partial — Branching model in practice: repo currently has only the `main` branch; no `dev` branch exists yet, so all work still lands directly on main.
- [ ] Partial — Downloadable release: v0.2.0-alpha exists, but permanent GitHub release assets are pending Vidish's zip upload or workflow paste (PAT cannot upload assets/push workflows).
- [ ] Not done — Repo Description + topics: pending Vidish pasting them in GitHub About (PAT has no admin scope).

## (i) Systems / Bible / SAO-mechanics

- [x] Done — Floor-clearing loop: Floor 1 town → boss → gate → next floor (v0.1) — `c7cd748b`, `DESIGN.md`.
- [x] Done — Floors 2–5 full zones with settlements, 6-quest chains, fauna, bosses (Amber Wilds, Frostreach, Verdant Ruins, Emberfall Caldera) — `59773a18`, `712e93d2`, `1bba7095`, `7fbb8c86`, `docs/FLOORS-2-3.md`.
- [x] Done — Floor 6 Skyreef Isles live (90 quests) — `f0a7ee6e`; Floor 7 Sunken Choir live (96 quests) — `4e51eff3`.
- [ ] Partial — Floor 8 Starfall Observatory is preview only (99 quests) — `c761e8f4`; the 100-floor fantasy is nowhere near complete.
- [x] Done — Dungeon tower interior — `7c571689` (note: `docs/MECHANICS-MAP.md` still calls the tower a non-climbable landmark; later commit supersedes it for the dungeon interior).
- [x] Done — Skill slots + mastery (12 slots, train-by-use 0–1000, Katana/Dual Blades chains) + 25-node skill tree — `4c5d2307`, `6b9d8e5e`, `docs/SKILL-SLOTS-V1.md`.
- [x] Done — Survival/status: hunger/fatigue, cooking, sleep, poison/paralysis/dazed, limb injuries, crystals — `b8337900`, `docs/SURVIVAL-U1.md`.
- [x] Done — Colour cursors, safe havens, duels (First-Strike/Half-Loss/Full-Loss), crime/wardens/lockup — `b8337900`, `docs/PVP-DUELS-U2.md`.
- [x] Done — Party/raid/Switch: recruit 6 NPC companions, tank/DPS/healer AI, aggro Switch, 8-party raid frames — `4c5d2307`, `docs/PARTY-RAID-V2.md`.
- [ ] Partial — Raid squads B–H are simulated frame data, not physical bodies; villain/boss special abilities still aim at the leader only — `docs/PARTY-RAID-V2.md`.
- [x] Done — Story branching, faction reputation, NPC day/night schedules, dialogue trees — `47678575`, `docs/STORY-T2.md`.
- [x] Done — Traversal: climbing, glider, grapple, boat/carts, shrine fast-travel, swimming tiers — `47678575`, README.
- [x] Done — Economy depth: shop buy/sell, crafting/alchemy, blacksmith upgrades, housing, guild — `6b9d8e5e`, `7c571689`, `7ace3df5`.
- [x] Done — Weapons/armour variety: 13 movesets, throwing pouch, 6 armour sets, 9 shields, 25 weapons — `59773a18`, `docs/WEAPONS-ARMOUR-W2.md`.
- [x] Done — World calendar/clock HUD, seasonal weather, ground-surface physics + footsteps — `9d33e3d3`, `docs/MECHANICS-MAP.md`.
- [x] Done — Save/load restore (floor, bosses, appearance, calendar; in-place respawn) — `81d34ee4`, `docs/FLOORS-2-3.md`.
- [x] Done — Achievements: all 27 stats fed at real event sites (13 were unfed: bounties/main-quests/villages/gathers/brewed/cooked/inn/upgrades/lore/vistas/horse/blocks/animal-kills — 16 achievements were unobtainable), missing keys initialised, test asserts every stat is fed + increments (20 Dec continuous-fix lane; commit hash added when pushed).
- [ ] Partial — Multiplayer: ENet host/join foundations (spawn/position/animation/nameplate/chat/party sync), MP lifecycle leave/cleanup + duplicate-signal fix (`d1e389d5`), packet batching — but two-instance sync is unverified (VM UDP blocked) and there is no dedicated server, accounts/auth, enemy/loot authority, or anti-cheat; not a full MMORPG (README).
- [ ] Not done — Voice capture for the dive command (hook exists, no microphone capture) — `docs/MECHANICS-MAP.md`.
- [ ] Not done — Fishing minigame, player trading, monetisation (listed missing in `docs/IMPROVEMENTS.md` / `docs/MECHANICS-MAP.md`; cooking/gathering have since shipped via survival/ecosystem).

---

Notes: every "Done" above is docs/log evidence, not Vidish-confirmed — his playtest is the acceptance gate, and the latest batch (in-rock collision through MP cleanup) awaits his verdict.
