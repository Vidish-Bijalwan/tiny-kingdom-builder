# External repos evaluated (20 Dec 2026)

Scope: the five named candidates only — Jolt Physics, Terrain3D,
Effekseer, Voxel Tools, Recast Navigation. The other five categories
from the source list were not named to this lane and are **not**
invented here. Constraints: Godot 4.3 on this VM, user on Godot 4.8
(i3, Compatibility renderer), no bloat, no huge downloads, licence
checked before anything enters the repo.

## The fact that decides most of this

Bladebound currently uses **no physics bodies and no navmesh at all**
(verified by grep over `scripts/`): collision is analytic
`{pos, radius}` circles resolved in `main.gd`, ground is the analytic
heightfield in `scripts/terrain.gd` (3,815 lines: `height()`,
`ground_height()`, chunk LOD meshes, roads/rivers/caves, scatter,
hillshade map), enemies/villagers move by direct position integration
in `_process` with `PerfRef` throttling, flank slots and a separation
push. Any engine-physics/terrain/voxel adoption is therefore a
rewrite of working systems, not a drop-in — it has to win by a lot.

## Verdicts

| Repo | Licence | Size / form | Verdict |
|---|---|---|---|
| Jolt Physics | MIT | Built into Godot 4.4+; zero download | **ADOPT (setting)** — inert today, correct default for any future physics body |
| Terrain3D | MIT | C++ GDExtension, version-matched binaries | **REJECT** — our analytic heightfield is the game's source of truth |
| Effekseer | MIT (demo assets partly CC-BY) | GDExtension ~161 MB all-platforms unpacked (~2.8 MB Win DLL); editor separate | **REJECT for now** — duplicates working CPUParticles VFX; version-matching risk |
| Voxel Tools | MIT | Custom engine build, or less-tested GDExtension (4.4.1+) | **REJECT** — destructible caves don't justify replacing terrain+collision+save |
| Recast Navigation | zlib (Recast/Detour); RVO2 in-engine | Already inside Godot (`NavigationServer3D`) | **ADOPT (staged)** — tested RVO bridge added; NPC wiring is a deliberate refactor |

## 1. Jolt Physics — ADOPT (setting only)

- MIT. Since Godot 4.4 Jolt ships **inside the engine** as an
  alternative 3D physics backend (`physics/3d/physics_engine =
  "Jolt Physics"`, then Save & Restart); the old `godot-jolt`
  GDExtension is in maintenance mode. User is on 4.8, so no addon,
  no download, nothing to vendor.
- Done: `[physics] 3d/physics_engine="Jolt Physics"` in
  `project.godot`, with a comment. On this 4.3 VM the name is unknown
  and Godot falls back to GodotPhysics — harmless, and doubly inert
  because the game has zero `RigidBody3D`/`CharacterBody3D`/
  `StaticBody3D` nodes today.
- Honest limit: this changes **nothing** in current gameplay. It only
  means the first future physics body (ragdoll, physics props,
  destructibles) runs on the faster, stabler backend by default.
  Jolt's known gaps (some joint soft-limits unsupported, margin
  behaviour) don't bite a game with no bodies.
- Do **not** install the `godot-jolt` extension: on 4.4+ it collides
  with the built-in module and is maintenance-only.

## 2. Terrain3D — REJECT

- MIT, C++ GDExtension (TokisanGames), clipmap terrain, up to
  65.5×65.5 km regions, 32 textures, 10 LODs, foliage instancing,
  sculpt/paint editor. Genuinely the best Godot terrain addon — and
  still the wrong move here:
  - **Version lockstep**: binaries are matched to Godot minor
    versions (1.0.x for 4.4–4.7, 1.1.0 for 4.5–4.8+). We straddle
    4.3 (VM tests) and 4.8 (user) — no single Terrain3D build
    serves both, so VM verification of the real game would break.
  - **Compatibility renderer** support only arrived with 1.0 on
    Godot 4.4; the user runs Compatibility on an i3. Our heightfield
    is already tuned for that (49 chunk draws, ~21k tris).
  - **Our terrain is gameplay logic, not just a mesh**:
    `Terrain.height/ground_height/slope/surface/swim_depth` drive
    player, horse, NPCs, loot, projectiles, camera, map hillshade,
    settlement pads at y=0, road cuts, river/lake levels and cave
    floors. Terrain3D would replace the mesh but every one of those
    queries would need re-deriving from its data — a multi-day
    rewrite risking towns/roads/caves for prettier LODs.
  - Editor-sculpted regions (`.res` files) fight our procedural,
    seed-based, code-reviewed world; nothing here is hand-sculpted.
- Revisit only if: hand-sculpted terrain becomes a design goal, or
  the VM moves to the same Godot minor as the user. Even then, trial
  it in a branch against `docs/TERRAIN-INTEGRATION.md` numbers.

## 3. Effekseer — REJECT for now

- MIT (Effekseer + EffekseerForGodot4 plugin); bundled demo assets
  include CC-BY material — would need checking before any reuse.
- Real cost: the Godot plugin unpacks to ~161 MB with all platforms
  (Windows DLL alone ~2.8 MB, so trimming is mandatory), plus a
  separate desktop editor to author `.efkefc` effects. Reported
  version-matching trap: plugin 1.80.7 declares
  `compatibility_minimum=4.2` but failed to load on Godot 4.5.1 and
  only worked on 4.7.2 — exactly the 4.3-VM/4.8-user split we have.
- We already have a working, Compatibility-safe VFX stack in code:
  `combat_fx.gd` (867 lines, CPUParticles3D hit/block/heal/dodge/
  auras), `elements_fx.gd`, `spell_juice.gd`, `surface_fx.gd`,
  `water_fx.gd`. Effekseer would duplicate it and move effect
  authoring out of code review into binary effect files.
- Revisit only for a specific effect CPUParticles can't do (complex
  ribbon/trail sword skills), as a trimmed single-platform addon,
  after confirming the exact plugin build loads on 4.8.

## 4. Voxel Tools — REJECT

- MIT (Zylann/godot_voxel), C++. Two forms, both bad fits:
  **module** = custom Godot build + custom export templates (user
  would stop running stock 4.8; VM would need the same custom
  build), **GDExtension** = newer, less tested, needs Godot 4.4.1+,
  no FastNoise2.
- Destructible caves are the pitch, but our caves are authored mesh
  tunnels inside analytic hills with known floors/markers
  (`Terrain.build_caves()`), and destruction is not a designed
  mechanic (no mining/digging loop, no save format for voxel edits,
  no enemy pathing through player-dug tunnels). Adopting voxels
  means replacing terrain, collision, chunk streaming and saves to
  enable a mechanic the design doesn't ask for.
- If destructible terrain ever becomes a headline feature, prototype
  it as a separate scene/game first — never as a swap under the
  live world.

## 5. Recast Navigation — ADOPT, staged (bridge tested, wiring deferred)

- Nothing to download: Godot's `NavigationServer3D` already contains
  Recast/Detour navmesh pathfinding (zlib) and RVO2 crowd avoidance.
  The standalone Recast repo would only matter for a custom engine
  build, which we reject everywhere above.
- What we actually need is **avoidance**, not pathfinding: enemies
  already get flank slots/strafe/separation from `enemy_ai.gd` +
  `main.gd`, villagers walk schedule anchors on flat town pads, and
  there is no navmesh to pathfind on (baking one over analytic
  terrain + towns is its own project).
- Done: `scripts/systems/crowd_avoidance.gd` — a small RVO bridge
  (register/submit/safe_velocity/unregister keyed by the existing
  enemy/villager Dictionaries, no navmesh required), with
  `tests/crowd_avoidance_test.tscn`: **11/11 pass** on Godot 4.3,
  head-on pair never overlapped (min separation 1.53 m). API names
  that changed between 4.3 and 4.8
  (`agent_set_avoidance_callback`/`agent_set_callback`,
  `agent_set_time_horizon_agents`/`agent_set_time_horizon`) are
  called dynamically so the script parses on both.
- Why not wired into NPCs in this batch: RVO answers asynchronously
  once per **physics** frame, while `_update_enemies`/
  `_update_villager` run in `_process` with `PerfRef` throttling
  (10 Hz/4 Hz/asleep) and integrate positions synchronously.
  Bolting RVO on without moving that movement to physics cadence
  would give stale velocities and fight the existing separation
  push. That's a deliberate refactor with playtest risk, not a
  safe small win.
- Known RVO limit, seen in the test: two actors in perfectly
  symmetric head-on approach slow/stop rather than sidestep —
  in-game, flank slots and separation break the symmetry; keep
  them, RVO replaces only the O(n²) separation loop.
- Integration recipe when scheduled: register on spawn, unregister
  on death/despawn (wild-enemy cleanup at 135 m included), submit
  desired velocity per physics frame for actors inside
  `sim_distance` only (avoidance cost scales with registered
  agents), apply `safe_velocity`, keep the `Terrain.ground_height`
  snap and `{pos, radius}` collider resolution as-is.

## What changed in this batch

- `project.godot`: Jolt Physics engine setting (inert on 4.3,
  active on user's 4.8).
- `scripts/systems/crowd_avoidance.gd` + `tests/crowd_avoidance_test.*`
  (new, unused by `main.gd` yet — zero gameplay risk).
- This file. No addons vendored, no downloads, no `main.gd` edits.
