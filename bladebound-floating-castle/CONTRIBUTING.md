# Contributing — Bladebound: Floating Castle

Godot 4.x (developed against 4.3 on the build VM, played on 4.8 —
write code that parses clean on both; no version-specific APIs without
a fallback). Branch model: `docs/BRANCHING.md`. Read this file before
your first commit.

## Codebase structure

```
bladebound-floating-castle/
├── project.godot          engine config (Compatibility renderer)
├── main.tscn              single scene; everything builds from code
├── CONTRIBUTING.md        this file
├── README.md              player-facing: controls, world, roadmap
├── docs/                  design + system docs (BRANCHING.md, OPTIMIZATION.md, …)
├── scripts/
│   ├── main.gd            game orchestrator: player, camera, HUD wiring,
│   │                      spawning, combat glue (~13.7k lines, shrinking —
│   │                      see "Module rules")
│   ├── systems/           extracted, self-contained modules (new home
│   │   ├── game_config.gd   for split-out code)
│   │   ├── content_data.gd  registries / villages / villains / animals
│   │   └── arc_math.gd      sword-skill arc maths (pure statics)
│   ├── perf_core.gd       BBPerf: streaming/perf primitives
│   ├── scale_config.gd    world-scale single source (1 unit = 1 m)
│   ├── terrain.gd         heightfield + chunk terrain
│   ├── world_visuals.gd   materials, scatter, static batcher
│   ├── ui_kit.gd          HUD/menu building blocks
│   └── …                  one file per system: quests, economy, weather,
│                          dungeon, traversal, story, survival, party_raid, …
├── assets/                models, audio, textures (+ LICENSE files, CREDITS)
├── tests/                 one *_test.gd + *_test.tscn per system
└── references/            design reference images (not shipped in game)
```

## Module rules

1. **One system per file, named for the system** (`snake_case.gd`,
   `class_name BB<Name>` where a global name helps). New split-out code
   goes in `scripts/systems/`; established top-level system files stay
   where they are (moving them churns every preload for no gain).
2. **`main.gd` is the orchestrator, not the warehouse.** It owns scene
   nodes, spawning and wiring. Data tables, pure maths and reusable
   helpers belong in modules. When you touch a self-contained chunk of
   `main.gd`, extract it in the same batch — behaviour unchanged,
   tests after the extraction.
3. **Clear interface, documented at the top of the file**: what it owns,
   what callers pass in, what it returns, threading limits. Pure/static
   where possible (see `arc_math.gd`); inject dependencies as
   parameters/Callables instead of reaching into `main.gd` state.
4. **Compatibility aliases when extracting.** `main.gd` keeps same-name
   const aliases (`const ANIMAL_DATA := BBContentRef.ANIMAL_DATA`) so
   existing call sites and tests keep working. New code references the
   module directly (`BBContentRef.ANIMAL_DATA`); do not add new aliases.
5. **Const data is shared.** Arrays/dicts in `content_data.gd` /
   `game_config.gd` are read-only by convention — `.duplicate()` before
   mutating an entry.
6. **No per-frame allocations in hot paths.** `_process` and anything it
   calls every frame: no array/dict literals rebuilt per call, no
   `a + b` array concatenation, no formatted-string cache keys, no
   label `.text` assignment without a change check. Hoist tables to
   consts, reuse buffers, compare fields. See `docs/OPTIMIZATION.md`.
7. **Honest content only.** Original or open-licence assets, licence
   file beside the asset, credit in `assets/CREDITS-new-assets.md`.
   No ripped franchise assets, no fake numbers in UI.

## Naming

- Files/functions/variables: `snake_case`. Classes: `PascalCase`
  (`BBPerf`, `BBConfig`). Constants: `SCREAMING_SNAKE`.
- Private-by-convention members start with `_`. Signal handlers:
  `_on_<source>_<event>`.
- Test files mirror the system: `tests/<system>_test.gd` + `.tscn`.

## Testing

Every change ships with its test scene green and zero script
errors/warnings. Parse check first (fast):

```bash
xvfb-run -a Godot_v4.3-stable_linux.x86_64 --path . --headless \
  --check-only --script res://scripts/main.gd
```

Then the relevant test scene(s), e.g.:

```bash
xvfb-run -a Godot_v4.3-stable_linux.x86_64 --path . --headless \
  res://tests/systems_structure_test.tscn
```

Tests print `PASS:`/`FAIL:` lines and a final
`RESULT: N passed, M failed` and exit non-zero on failure. Pure-logic
modules get pure-logic tests (no world boot); gameplay changes also get
a screenshot/playtest pass at 1280×720 before merge to `main`.
Note: `bb-push.py` currently excludes `tests/` and `references/` from
pushes — tests live in the working tree until that is revisited, so do
not rely on a pushed test existing on another machine.

## Push workflow (coordinator only)

Agents prepare + verify locally and report; the coordinator pushes one
batched commit per verified batch:

```bash
python3 ~/workspace/godot-starter-game/bb-push.py \
  Vidish-Bijalwan tiny-kingdom-builder main \
  "bladebound: <what changed>" \
  ~/workspace/godot-starter-game/bladebound-floating-castle \
  bladebound-floating-castle
```

It uploads only changed blobs, commits on top of current `main`, and
prints the new HEAD. Verify the printed HEAD before telling Vidish to
pull. Never push unverified work to `main` (see `docs/BRANCHING.md`).

## Pull flow — no zips

Vidish playtests from his own clone (`~/snap/godot-4/common/`). After a
push lands on `main`, send him exactly:

```bash
cd ~/snap/godot-4/common/<tiny-kingdom-builder clone> && git pull
```

plus one line on what changed and what to look at. If Godot rewrote
`.import` files or `project.godot` locally and the pull conflicts,
stash those generated files first
(`git stash push -- '*.import' project.godot`), pull, and let Godot
regenerate them on open. Say plainly **"pull now"** or
**"do not pull yet"** — never send a zip for an iteration.
