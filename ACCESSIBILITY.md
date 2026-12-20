# Accessibility

Bladebound: Floating Castle aims to be playable by as many people as possible.
This file describes the current state honestly, known limitations, and how to
report barriers.

## Current support

- **Remappable-friendly layout:** movement on WASD + arrows, mouse look,
  most actions also reachable from menus (inventory, skills, quest log, map).
- **Readable UI:** scalable HUD panels, high-contrast quest/chat text options,
  labelled HP/MP/stamina bars with numbers, not colour alone.
- **Colour cues with redundancy:** enemy/ally markers and rarity colours are
  paired with icons, names and shapes, not colour only.
- **Ethics/personal-space setting:** an in-game ethics toggle (on by default)
  censors profanity in chat/emotes and enables a personal-space shield.
- **Performance options:** quality presets, render/simulation distance,
  particle density and fast/fancy leaves settings so the game runs on modest
  hardware (target: i3 + Intel UHD, 1280×720).
- **No forced appearance:** character creation lets you choose hair, eyes,
  style and height; you are never forced to mirror your real appearance.

## Known limitations

- No full controller support yet (planned).
- No screen-reader support; the game is a 3D visual experience.
- Subtitles/captions for ambient audio cues are partial.
- Some text sizes are fixed; full UI scaling is in progress.
- Motion options (camera shake/FOV sliders) are limited.

## Reporting barriers

If something blocks you from playing, please open an issue using the
**Accessibility barrier** option in the bug report template, or contact the
maintainer via GitHub. Tell us what you were trying to do, what got in the
way, and what would help. Accessibility fixes are welcome contributions —
see [CONTRIBUTING.md](CONTRIBUTING.md).
