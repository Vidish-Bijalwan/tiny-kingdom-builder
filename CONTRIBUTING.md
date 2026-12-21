# Contributing to Bladebound: Floating Castle

Thanks for your interest! This project is **open to contributions** — code,
art, sound, quests, testing, docs and bug reports all help.

Bladebound is an original-IP, third-person action RPG built in **Godot 4**.
It is inspired by floating-castle / VRMMO-style fiction, but everything in the
game is original or openly licensed. Please keep it that way (see Asset rules).

## Quick start

1. Install **Godot 4.x** (4.3+ works; the maintainer develops on 4.8).
2. Fork and clone the repo:
   ```bash
   git clone https://github.com/Vidish-Bijalwan/tiny-kingdom-builder.git
   cd tiny-kingdom-builder
   ```
3. Open `bladebound-floating-castle/project.godot` in Godot and press **F5**.
   The first open imports textures, fonts and audio — give it a minute.
4. Play: dive intro → character creator → town. Controls are in the README
   and on the in-game help screen (**F1**).

The repo root also contains **Tiny Kingdom Builder** (a small low-poly kingdom
builder) — open the root `project.godot` for that one.

## Branch model

Keep it simple and manageable:

- **`main`** — stable, playable. What players pull. Only reviewed, tested work lands here.
- **`dev`** — integration branch for work in progress.
- **Feature branches** — only for large workstreams (e.g. `feature/floor-3`,
  `feature/chunk-streaming`). Do **not** create a branch for every small fix —
  small fixes go straight to `dev` via a pull request, or are batched.
- Pull requests target `dev` (or `main` for hotfixes). One PR = one coherent
  change, with screenshots for anything visual.

## Code structure

- `bladebound-floating-castle/scripts/` — game code (GDScript). Systems are
  being split into modules (player, combat, world/chunks, UI/HUD, quests,
  economy, audio, save, network) with clear interfaces — new code should go
  in the matching system file, not grow `main.gd` further.
- `bladebound-floating-castle/assets/` — models, textures, audio, fonts.
- `bladebound-floating-castle/docs/` — design and system docs (mechanics map,
  improvement list, optimisation notes).
- `bladebound-floating-castle/tests/` — headless test scenes/scripts.

Conventions: typed GDScript where practical, no per-frame allocations in hot
loops, distance/budget-based ticking for world systems, and honest comments
when something is a placeholder.

## Testing

CI (once the owner adds `.github/workflows/ci.yml` — see
`bladebound-floating-castle/docs/CI_WORKFLOW.md`) runs headless import, a
parse check of every script, and the blocking test scenes on every PR.
Run the identical
checks locally before opening a PR:

```bash
GODOT=/path/to/Godot_v4.3-stable_linux.x86_64 bash tools/run_tests.sh
```

See `bladebound-floating-castle/docs/TESTING.md` for what runs, which
scenes are non-blocking/excluded and why, and how to add a test.

Before opening a PR:

- Run the checks above and make sure there are **zero script errors**.
- Run the relevant tests in `tests/` for the system you touched.
- Playtest your change in-game and attach before/after screenshots for visual work.
- Note performance impact (draw calls / frame time) for world or rendering changes.
  Target hardware is modest: an i3 laptop with Intel UHD graphics, 1280×720,
  Compatibility renderer.

## Asset rules (important)

- **Original IP only.** No ripped assets, characters, names, music or lore from
  any existing game, anime or film. Recreate a style as an original if inspired.
- **Licences:** CC0 preferred; CC-BY allowed with credit in `ASSETS.md` /
  the relevant `CREDITS` file. No NC, ND, paid-only or unclear-licence assets.
- Fonts must be OFL or equivalent. Audio must be CC0/CC-BY with credits.
- Every new asset PR must state: source, author, licence, and what it improves.

## Good first contributions

- Bug reports with clear reproduction steps (see issue templates)
- Quest writing, village lore, NPC dialogue
- Playtesting on different hardware + performance reports
- UI polish, accessibility options, localisation strings
- New CC0 props/vegetation that fit the art style
- Docs: controls, systems explainers, screenshots

## Pull request process

1. Open an issue first for large changes so we can agree on scope.
2. Keep PRs focused; describe what changed, how you tested it, and include
   screenshots for visual changes.
3. A maintainer reviews for correctness, performance, licence compliance and
   visual quality. Address feedback, then it merges to `dev` and later `main`.

By contributing you agree your code contributions are licensed under the MIT
licence in [LICENSE](LICENSE), and that any assets you add are original or
openly licensed as described above.
