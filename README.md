# Tiny Kingdom Builder

A low-poly kingdom building game in Godot 4 — every mesh, sound and system
built in code, no downloaded assets. See [DESIGN.md](DESIGN.md) for the
full game design and roadmap.

## Run it (Ubuntu, Snap Godot)

```bash
cd ~/snap/godot-4/common
git clone https://github.com/Vidish-Bijalwan/tiny-kingdom-builder.git
```

Then Godot → **Import** → `tiny-kingdom-builder/project.godot` →
**Import & Edit** → **F5**.

Updates after that are just:

```bash
cd ~/snap/godot-4/common/tiny-kingdom-builder && git pull
```

## Controls

| Input | Action |
|---|---|
| 1–5 / build bar | Select building |
| Mouse hover + click | Preview (green/red) and place |
| Right-click / Esc | Cancel |
| B | Demolish mode (50% wood refund) |
| WASD / Arrows | Pan camera |
| Q / E | Rotate camera |
| Mouse wheel | Zoom |

Grow to 40 population: houses for people + taxes, lumber/quarry/farm for
resources, towers for defence. Watch your food — hungry villagers leave.

## Assets

Building/tree/cloud models: KayKit Medieval Hexagon Pack by Kay Lousberg (CC0). See ASSETS.md for the full open-source resource list and licence.
