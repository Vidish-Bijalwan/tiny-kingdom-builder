# Tiny Kingdom Builder — Game Design

A low-poly kingdom building game for Godot 4, built entirely in code
(no downloaded assets), tuned for i3 + 8 GB RAM + integrated graphics.

## Vision

You are the founder of a tiny kingdom. Place buildings on a green island,
grow your population, balance wood / stone / gold / food, and defend your
people when raiders come. Cozy building first, light defence second —
like a miniature city-builder you can finish a session of in 15 minutes.

## Core loop

- **Every 10 seconds:** place a building, watch villagers walk to it,
  see resources tick up.
- **Every minute:** decide what your kingdom lacks — more houses (people +
  taxes), more production (wood/stone/food), or more defence (towers).
- **Every session:** grow from a keep and two houses to a walled town,
  survive raid nights, unlock bigger buildings, chase a higher population.

## Resources

| Resource | Produced by | Spent on |
|---|---|---|
| Wood | Lumber Camp | Almost every building |
| Stone | Quarry | Towers, keep upgrades, walls |
| Gold | House taxes | Special buildings, upgrades |
| Food | Farm | Feeding population (shortage = people leave) |
| Population | Houses (capacity) | Win condition + taxes |

## Buildings (v0.1 live, rest roadmap)

| Building | Cost | Effect |
|---|---|---|
| House | 30 wood | +4 population capacity, +1 gold tax per tick, 2 villagers |
| Lumber Camp | 40 wood | +2 wood per tick |
| Quarry | 30 wood | +2 stone per tick |
| Farm | 25 wood | +3 food per tick |
| Tower | 50 wood, 30 stone | Defence vs raiders (combat in v0.3) |
| Keep | pre-placed | Heart of the kingdom; upgrade to Castle later |
| Market / Blacksmith / Walls / Barracks | roadmap | Gold, tools, defence, soldiers |

## Controls

- Mouse: hover to preview placement (green = valid, red = blocked), click to build
- Right-click / Esc: cancel placement
- WASD / Arrows: pan camera · Q/E: rotate · Mouse wheel: zoom
- Demolish button: remove a building for a 50% wood refund

## Art direction

- Low-poly flat colours, code-built meshes (boxes, prisms, cylinders, cones)
- Soft sky, one shadow-casting sun, fog, checker grass, cone trees
- Compatibility renderer, capped mesh detail — smooth on integrated graphics
- Synthesized sound effects, no audio files

## Roadmap

- **v0.1 (now):** grid placement, 5 buildings, resources, villagers, camera, HUD
- **v0.2:** roads, walls, market, keep upgrade, save/load, day/night cycle
- **v0.3:** raider waves at night, towers shoot, soldiers, health/destruction
- **v0.4:** quests/objectives, unlock tree, seasons, events (festival, drought)
- **v1.0:** main menu, multiple maps, polish, export Windows/Web/Android, itch.io

## Code structure

- `scripts/main.gd` — game state, resources, input, camera, placement, HUD
- `scripts/buildings.gd` — code-built low-poly mesh factory for every building
- Everything else (world, villagers, sound) is generated in code at runtime

## Workflow

One GitHub repo, no zip downloads: Muse pushes updates, Vidish runs
`git pull` in `~/snap/godot-4/common/tiny-kingdom-builder`, presses F5.
