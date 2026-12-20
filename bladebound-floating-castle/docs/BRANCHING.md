# Branching model — Bladebound: Floating Castle

Repo: `Vidish-Bijalwan/tiny-kingdom-builder` (public). This game lives in
the `bladebound-floating-castle/` subfolder; Tiny Kingdom Builder is the
repo root game. One repo, two games — keep commits scoped to one game.

## The model (deliberately small)

```
main ─────●──────────────●──────────────●───  stable, always playable
           \            /              /
dev ────────●──●──●──●─●────●──●──●──●──────  integration
                 \      /
feature/<name> ───●──●─●   (rare, large workstreams only)
```

- **`main` — stable playable.** What Vidish pulls and playtests. Every
  commit on `main` must boot, pass the test scenes, and be playable.
  Never commit half-finished work here. If `main` breaks, fixing it is
  the only priority until it is green again.
- **`dev` — integration.** Day-to-day work lands here in batched,
  reviewed commits. `dev` may be briefly rough between batches, but it
  must still parse with zero script errors/warnings. When a batch is
  verified (tests + a playtest/screenshot pass), it merges to `main`.
- **`feature/<name>` — only for large workstreams** that cannot land in
  one batch: a new floor, a multiplayer rewrite, a save-format change.
  Branch from `dev`, merge back to `dev`, **delete the branch
  immediately after merge**. No branch without an owner and a merge
  plan; no long-lived branches drifting from `dev`.

## Rules

1. **Not a branch for every small thing.** Fixes, tuning, content rows,
   docs, one-system features: commit straight to `dev` in a batch.
   A branch is justified only when the work would break `dev` for
   more than one batch.
2. **Batched, reviewed commits.** Group one logical change per commit
   (one system / one fix / one content drop). A reviewer reads the diff
   before it merges to `main`: correctness, no secrets, no generated
   junk (`.godot/`, `*.import` churn unless the asset changed), tests
   updated. Commit messages say what and why, e.g.
   `bladebound: extract arc maths to scripts/systems/arc_math.gd`.
3. **Delete merged branches immediately.** A merged branch left behind
   is clutter that looks like unfinished work. One branch per
   workstream, deleted on merge — no exceptions.
4. **No force-push to `main` or `dev`.** History is the record of what
   Vidish playtested; rewrite only your own unmerged feature branch.
5. **`main` only moves forward through verified batches.** The merge
   to `main` is the release: after it, the exact pull command goes to
   Vidish (see CONTRIBUTING.md, "Pull flow — no zips").
6. **Hotfixes** for a broken `main`: fix on `dev`, verify, merge to
   `main` in the same batch. Do not branch for a hotfix.

## Who pushes

Agents do not push ad hoc. Work is prepared and verified locally, then
the coordinator pushes one batched commit with `bb-push.py`
(see CONTRIBUTING.md). Vidish pulls; nobody sends zip files.
