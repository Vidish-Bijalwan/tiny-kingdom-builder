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

- **1–5** select building, **click** a hex to build, **B** demolish mode
- **Pan:** WASD / arrow keys / screen edge / middle-mouse drag (Shift = fast)
- **Rotate:** Q/E or right-mouse drag (also tilts); right-click cancels selection
- **Zoom:** mouse wheel, zooms toward the cursor; camera pitch eases with zoom
- **F** focus the keep, **Home** reset camera, **Esc** cancel

## Assets

Building/tree/cloud models: KayKit Medieval Hexagon Pack by Kay Lousberg (CC0). See ASSETS.md for the full open-source resource list and licence.
