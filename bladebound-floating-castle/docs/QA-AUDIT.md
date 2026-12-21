# QA Audit — Round 7, Lane W3 (QA / balance / perf)

> **Correction (issue #8):** the ~25 logic suites and `qa_audit_test`
> harness described below were local to the audit lane and are **not in
> this repo**; that sweep cannot be reproduced from a fresh clone. The
> in-tree test scenes and what CI actually runs are listed in
> `docs/TESTING.md`. If the audit suites are committed later, wire them
> into `tools/run_tests.sh` in the same PR.

Date: 20 Dec 2026. Scope: full playthrough regression, balance DPS/TTK,
draw calls at town / forest / dungeon, fix defects found. Not pushed
(coordinator merges lanes W1 floors / W2 weapons-armour / W3 QA).

Method: Godot 4.3 headless for pure-logic suites; xvfb + llvmpipe
(software rendering, 1280x720) for the live audit
`tests/qa_audit_test.tscn` (new this lane: one boot, creator → dive →
balance probes → town/forest perf+shots → floor boss → portal →
Floor 2 → back → dungeon enter/guards/perf/exit → potion).
Frame ms on llvmpipe are a relative proxy only, **not** i3/UHD laptop
FPS; draw calls / primitives / node counts transfer. Sibling lanes were
running Godot concurrently on the same 1.5-CPU box, so wall times are
inflated; counts are not.

## Verdict

- Playthrough regression: see §1 (live audit) + §2 (suite sweep).
- Balance: one real defect fixed (dungeon boss hit), two pre-existing
  defects found already fixed by Lane W2 in parallel (weapon-kind DPS
  dominance, melee crossbow) and verified here. Katana ceiling flagged.
- Perf: draw calls §3. Biggest startup cost is the map bake queue (§3.1),
  reported with options, not rewritten in this lane.
- Test hygiene: 3 stale assertions + 3 headless hangs fixed (§4).

## 1. Playthrough regression (live, tests/qa_audit_test.gd)

One-boot scripted playthrough against the real `main.tscn`:
creator roster/weapons → dive → live sword hit + crossbow projectile →
town plaza → forest chunks → floor boss kill → portal opens →
Floor 2 → return Floor 1 → dungeon [E] enter, guards, boss-gate spawn
path, exit → HP potion. Screenshots:
`~/workspace/your_files/bladebound-qa7-{town,forest,floor2,dungeon}.jpg`.

Full run (quiet box, 20 sampled frames/spot): **17/17 checks passed
up to dungeon entry** — roster 18, weapons 25, dive, melee spread,
crossbow projectile, live sword hit 20.0, town/forest perf, chunks
capped (50), floor boss → portal → Floor 2 → return Floor 1, dungeon
L1 entered, 4 guards spawned. The process was then **OOM-killed
(exit 137) during the dungeon perf sample** — see §3.2 memory note.
A `--dungeon-only` lean rerun was also OOM-killed during map bake
while three sibling-lane Godot instances shared the box; dungeon
draw calls are therefore reported as not measured in this lane, with
the exact rerun command in §6. Screenshots town/forest/floor2 were
captured and eyeballed: town plaza noon is bright and readable;
forest spot camera sits inside a canopy (perf spot, not a player
view); floor2 shot is covered by the VICTORY battle-results panel
(modal, Enter to continue — by design). Minor HUD defect spotted in
town/forest shots: bottom-right pouch/armoury ticker text is clipped
at the right screen edge and overlaps the hotbar.

## 2. Suite sweep (headless, 25 logic suites)

Ran every pure-logic suite headless (`--headless`, 90 s cap each).
First pass: 19 clean, 3 stale-assertion failures, 3 headless hangs.
After §4 fixes, all six re-ran green. Pass counts (final):

| Suite | Result |
|---|---|
| accessibility | 55 passed (was 54+1 stale) |
| audio_depth | 84 |
| content_pack | 66 |
| crafting | 32 |
| economy_depth | 70 |
| ecosystem | 73 |
| elements_fx | failures=0 |
| env_calendar_dive | 73 (was 72+1 stale) |
| env_round2 / 3 / 4 | 39 / 84 / 108 |
| external_assets | 52 |
| housing_social | 72 |
| map_only | MAP_ONLY_DONE (was headless hang) |
| menu_equipment | 40 |
| scale | 21 |
| shop | 47 (was 46+1 stale) |
| skill_slots / skill_tree | 46 / 28 |
| story | 137 |
| surface_fx | failures=0 |
| terrain | failures=0 (was headless hang) |
| ui_kit | 28 |
| unique_trees | 24 |
| water_fx | failures=0 (was headless hang) |

Main-instance suites (combat_ai, dungeon, driver, party_raid, pvp,
survival, traversal, …) were not all re-run end-to-end: each boots the
full world + map bake and takes minutes under lane contention. Spot
evidence instead: `floors_test` headless reached 54 PASS / 0 FAIL in
120 s (still running, killed by cap — slow, not hung);
`weapons_armour_test` 114 passed / 0 failed, then aborted on exit
headless (`corrupted double-linked list`, dummy mesh-storage errors) —
headless-only teardown crash, needs an xvfb confirmation run by W2/
coordinator before merge. The §1 audit covers the same main-scene
paths (dive, combat, portal, dungeon) in one boot.

Known noise: several fx/ui suites print `save_png on null` SCRIPT
ERRORs headless (dummy rendering has no image) but exit 0. Harmless;
guard pattern is in §4 if anyone wants a clean log.

## 3. Perf — draw calls town / forest / dungeon

Noon (time_of_day 0.5, shadows on), 1280x720, 8 warmup + 20 sampled
frames per spot, `Performance.RENDER_TOTAL_*` monitors.

| Spot | Draw calls avg/max | Primitives avg | Frame ms (llvmpipe) | Nodes | Meshes | MultiMesh inst. | Lights | Chunks |
|---|---|---|---|---|---|---|---|---|
| Town plaza (0,0,24) | **1542 / 1570** | 1,603,928 | 1337 | 5,789 | 2,870 | 38,200 | 51 | 57 |
| Forest (300,0,300) | **1003 / 1015** | 639,482 | 623 | 6,192 | 3,212 | 39,103 | 51 | 50 |
| Dungeon L1 | not measured (OOM, §3.2) | — | — | — | — | — | — | — |

An earlier town sample with fewer chunks loaded measured 1104 draw
calls / 1.48M primitives (29 chunks), so town cost scales with how
much streamed world is resident: **~1100-1550 draw calls and
1.5-1.6M primitives at the plaza is the headline perf number.** For
the i3/UHD laptop target that is heavy: draw calls are CPU-bound in
GL Compatibility, and 51 live lights (mostly omni) multiply shading
cost in the forward renderer. WVBatcher already merges static
instances (1925 → 274 cell groups in the boot log); remaining cost is
meshes that are dynamic, unbatched, or per-enemy/per-NPC. Suggested
next perf lane, in order: (1) cap/pool omni lights by distance
(town lamps, glow sprites) — 51 is the single easiest win;
(2) visibility_range on town props/NPC nameplates; (3) audit which
of the ~2900 MeshInstance3D escape the batcher and why.

### 3.1 Startup: map bake queue dominates first minutes (llvmpipe)

`scripts/map_canvas.gd` bakes 17 textures (world 4096x3121, mini
2048x1560, disc, rings, 13 sprites) through a SubViewport, two
`frame_post_draw` waits per job, starting as soon as the minimap
exists — i.e. during creator/first play. Measured here: world 74 s,
world_mini 45 s, disc (300x300!) 37 s wall under 3-way lane
contention; ~15-30 s/job uncontended earlier. The disc number proves
jobs are frame-bound: each waits on full-scene llvmpipe frames, not on
its own pixels. On the i3/UHD laptop this is seconds, not minutes, but
it still competes with first-play frames and every test boot pays it.
Options (not implemented in W3 — map is another lane's surface):
defer world/mini bake until first map open or post-dive idle; cache
baked textures under `user://` keyed by a version hash; drop world tex
to 2048 (default zoom downsamples 3.5x anyway). Any one of these cuts
boot-to-playable and test-boot time materially.

### 3.2 Other perf notes

- Chunk count stayed capped (≤70) after forest teleport; 7x7 streaming
  holds.
- **Memory:** the full audit run was OOM-killed (exit 137) in the
  dungeon after visiting town + forest + Floor 2 + dungeon in one
  session (nodes 6,192, MultiMesh instances ~39k, game RSS ~2.5 GB
  before the kill on a 6 GB-capped VM shared with sibling lanes).
  Zones/chunks accumulate across teleports; a long real session on
  the 8 GB laptop has more headroom but the trend is worth a
  coordinator look (chunk eviction is capped at 70, but town/floor
  zones and dungeon levels stay built once visited).
- Enemy bars: 8 quads/enemy, hidden beyond 42 m / when full+unaggroed —
  fine.
- No per-frame allocations spotted in the sampled paths beyond the
  known `_counts`-style dictionary churn in HUD updates (not profiled
  here; process_ms in perf_harness is the tool for that).

## 4. Defects found & fixed

1. **Dungeon boss one-shot spike (balance, fixed in `scripts/main.gd`).**
   `_spawn_dungeon_boss` used stat_mult 2.6, and `_spawn_enemy` couples
   HP+damage to that one mult: 884 HP **and 59.8 dmg/hit = 54% of a
   L1 knight's 110 HP** (two hits = death; floor boss hits for 23).
   Fix: keep the HP wall, `boss.damage *= 0.62` → ~37.1 on floor 1,
   still the hardest single hit in the game. Regression check in
   `qa_audit_test.gd` (single hit ≤ 40% L1 HP via the real spawn path).
2. **Stale test: settings sliders 9 → 10** (`accessibility_test.gd`).
   Interface-sounds volume slider was added; test still asserted 9.
3. **Stale test: floor 2 `preview` → `live`** (`env_calendar_dive_test.gd`).
   Amber Wilds promoted in round 7 (Lane W1); assertion updated.
4. **Stale test: general-store rows 9 → 13** (`shop_test.gd`).
   Survival stock (antidote/splint/bedroll/repair_kit) joined the
   original 9; assertion + comment updated.
5. **Headless hangs in screenshot helpers** (`map_only_test.gd`,
   `terrain_test.gd`, `water_fx_test.gd`): unconditional
   `await RenderingServer.frame_post_draw` never fires under dummy
   rendering, and `get_image()` is null — each suite hung to the
   90 s cap. Fixed with a `DisplayServer.get_name() == "headless"`
   guard + null-image check; all three now finish headless and still
   screenshot under xvfb.

Found already fixed by Lane W2 in parallel (verified, §5): weapon-kind
damage was flat while swing time varied (dagger 104 DPS vs axe 48 DPS
at L1, 2.17x strict dominance), and the crossbow swung melee instead
of firing. W2's movesets (`scripts/weapons_armour.gd`) fix both.

## 5. Balance — DPS / TTK

Formulas (main.gd): melee base `16 + 4*level`, times moveset `dmg`,
mean combo multiplier, crit-expected `1 + (0.12 + kind_crit) * 0.6`
(crit x1.6). Player HP knight 110 + 18/level; mana regen 9/s;
stamina regen 16/s. Enemy attack cycle ≈1.61 s (1.15 cd + 0.46 windup)
if every swing lands; hurt_cooldown 0.5 s caps incoming rate.

### Weapon kinds at L1 (live W2 moveset data, qa_audit BALANCE lines)

| Kind | Swing | Dmg x | Crit + | DPS L1 | TTK minion | TTK boss |
|---|---|---|---|---|---|---|
| rapier | 0.26 | 0.88 | 0.10 | 92.0 | 0.48 s | 3.7 s |
| katana | 0.30 | 1.06 | 0.06 | 91.3 | 0.48 s | 3.7 s |
| dual | 0.27 | 0.85 | 0.07 | 81.8 | 0.54 s | 4.2 s |
| dagger | 0.23 | 0.72 | 0.12 | 80.0 | 0.55 s | 4.3 s |
| scythe | 0.48 | 1.22 | 0.08 | 70.2 | 0.63 s | 4.8 s |
| greatsword | 0.52 | 1.38 | 0 | 69.2 | 0.64 s | 4.9 s |
| axe | 0.50 | 1.30 | 0 | 67.8 | 0.65 s | 5.0 s |
| glaive | 0.44 | 1.12 | 0.03 | 65.7 | 0.67 s | 5.2 s |
| mace | 0.46 | 1.18 | 0 | 65.1 | 0.68 s | 5.2 s |
| spear | 0.42 | 1.08 | 0.02 | 65.0 | 0.68 s | 5.2 s |
| sword | 0.38 | 1.00 | 0 | 64.9 | 0.68 s | 5.2 s |
| bow (ranged) | 0.45 | 1.15 | 0.05 | 62.0 | 0.71 s | 5.5 s |
| crossbow (ranged) | 0.72 | 1.55 | 0.03 | 52.4 | 0.84 s | 6.5 s |

Melee spread is now ~1.40x (katana ceiling / sword floor) vs 2.17x
pre-W2. **Watch item:** katana 91 DPS is +40% over sword (65) for only
arc/reach trades; it is an unlockable style (One-Handed 200), so this
reads as progression reward, but if katana becomes a starter pick it
strictly dominates. Rapier (92, not in the 19-weapon registry) same
note. Crossbow 52 DPS is the floor — correct trade for 46 m range.
Live checks: sword hit dealt exactly 20 (or 32 crit) into a spawned
minion; crossbow spawned a projectile.

### Enemies

| Enemy | HP | Dmg/hit | XP | TTK sword L1 (65 DPS) | Hits to kill L1 knight (110 HP) |
|---|---|---|---|---|---|
| Minion F1 | 44 | 8.5 | 13 | 0.68 s (3 swings: 20/20/29) | 12.9 |
| Minion F2 (x1.55) | 68 | 13.2 | 20 | 1.05 s | 8.3 |
| Minion F3 (x2.10) | 92 | 17.9 | 27 | 1.42 s | 6.1 |
| Floor boss F1 | 340 | 23.0 | 130 | 5.2 s | 4.8 |
| Floor boss F2 (x1.6) | 544 | 36.8 | 208 | 8.4 s | 3.0 |
| Floor boss F3 (x2.2) | 748 | 50.6 | 286 | 11.5 s | 2.2 |
| Dungeon guards L1/L2/L3 | 51/64/79 | 9.8/12.3/15.3 | — | 0.8-1.2 s | 11.2/8.9/7.2 |
| Dungeon boss (fixed) | 884 | **37.1** (was 59.8) | 338 | 13.6 s | 3.0 (was 1.8) |
| Villains (15, fixed) | 420-980 | 18-33 | 220-380 | 6.5-15.1 s | 3.3-6.1 |

Notes:
- Floor scaling (+55% minion / +60% boss per floor) outpaces player
  damage (+4/level on a 20 base = +20% at L2, decaying %) and HP
  (+18/level). By F3 the boss two-shots a L1-HP pool; a player who
  actually levels (XP curve 30/43/62/89… ≈2-7 minions per early level)
  arrives with ~180-270 HP, so this is pressure, not a wall. No change.
- Villains don't scale with floor/level: by L10 (sword ~182 DPS) the
  weakest villain TTK is ~2.3 s. They are Floor-1 content; fine.
- Spells L1: fireball 50 (20 MP, 1.2 s cd) one-shots a 44-HP minion
  and still one-shots F2 minions at L5 (70 vs 68); mana-neutral cast
  interval is 2.2 s, so it's a 5-cast burst from full mana, not
  sustained. Lightning 69 (35 MP, 6 s), frost 30 AoE+slow (30 MP, 5 s).
  Power fantasy is mana-gated; no change.
- Stamina: sword spends 8/0.38 s = 21/s vs 16/s regen — continuous
  swinging drains the 100 pool in ~20 s. Heavy kinds spend more per
  swing but less per second. Working as intended.
- Boss TTK 5.2 s of pure DPS at L1 is short for a floor boss; in
  practice the player is L3-4 by then (DPS ~90, TTK ~3.8 s) and the
  danger is the 23-dmg hits + adds, not the HP wall. Flagged, not
  changed: raising boss HP is a design call for the coordinator.

## 6. Files changed (W3)

- `scripts/main.gd` — dungeon boss damage softening (defect 1).
- `tests/qa_audit_test.gd` / `.tscn` — new live audit harness.
- `tests/accessibility_test.gd`, `tests/env_calendar_dive_test.gd`,
  `tests/shop_test.gd` — stale assertions (defects 2-4).
- `tests/map_only_test.gd`, `tests/terrain_test.gd`,
  `tests/water_fx_test.gd` — headless screenshot guards (defect 5).
- `docs/QA-AUDIT.md` — this report.
- Screenshots: `~/workspace/your_files/bladebound-qa7-*.jpg`.

Not pushed, per lane brief. Coordinator: merge after W1/W2, then on a
quiet box re-run for the missing dungeon numbers + exit checks:
`xvfb-run -a godot --path . --resolution 1280x720
res://tests/qa_audit_test.tscn -- --dungeon-only` (expect dungeon
draw calls, boss dmg 37.1, RESULT line), plus `weapons_armour_test`
under xvfb to confirm its headless-only exit abort.
