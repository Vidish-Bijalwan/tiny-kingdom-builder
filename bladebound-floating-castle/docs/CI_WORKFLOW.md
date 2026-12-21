# CI workflow — one-step owner add (issue #8)

This PR ships the headless test runner (`tools/run_tests.sh`) and testing
docs, but **not** the GitHub Actions workflow file itself: the Muse
GitHub App integration token used to push this branch has no Workflows
permission, and GitHub rejects any push from it that creates or modifies
`.github/workflows/*` (403 "Resource not accessible by integration").

## Owner: one step to turn CI on

Create the file `.github/workflows/ci.yml` in this repository with exactly
the contents below (GitHub web UI: **Add file → Create new file**, name it
`.github/workflows/ci.yml`, paste, commit to `main`). That is the only
step — the workflow then runs on every pull request and on pushes to
`main`/`dev`, downloading pinned Godot 4.3-stable (SHA-256 verified) and
running `tools/run_tests.sh`, the same checks contributors run locally.
See `docs/TESTING.md` for what runs and what is excluded and why.

```yaml
name: CI

# Headless Godot checks for every PR and push to main/dev (issue #8).
# The actual checks live in tools/run_tests.sh so contributors can run
# the identical suite locally:  GODOT=/path/to/godot bash tools/run_tests.sh

on:
  pull_request:
  push:
    branches: [main, dev]

concurrency:
  group: ci-${{ github.ref }}
  cancel-in-progress: true

permissions:
  contents: read

env:
  # Pinned to the version the project is developed against (see
  # bladebound-floating-castle/CONTRIBUTING.md). Bump deliberately,
  # together with the checksum.
  GODOT_VERSION: 4.3-stable
  GODOT_ZIP: Godot_v4.3-stable_linux.x86_64.zip
  GODOT_SHA256: 7de56444b130b10af84d19c7e0cf63cf9e9937ee4ba94364c3b7dd114253ca21

jobs:
  headless-tests:
    name: Import, parse, headless tests
    runs-on: ubuntu-24.04
    timeout-minutes: 30
    steps:
      - uses: actions/checkout@v4

      - name: Download Godot ${{ env.GODOT_VERSION }} (pinned + checksum)
        run: |
          curl -fsSL -o /tmp/godot.zip \
            "https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}/${GODOT_ZIP}"
          echo "${GODOT_SHA256}  /tmp/godot.zip" | sha256sum --check -
          unzip -q /tmp/godot.zip -d /tmp/godot
          chmod +x /tmp/godot/Godot_v4.3-stable_linux.x86_64
          /tmp/godot/Godot_v4.3-stable_linux.x86_64 --version

      - name: Import, parse-check, run headless test scenes
        env:
          GODOT: /tmp/godot/Godot_v4.3-stable_linux.x86_64
        run: bash tools/run_tests.sh
```

Once the file is committed, this document can be deleted.
