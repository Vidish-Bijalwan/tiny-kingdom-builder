# Bladebound — Mechanics Map (round 4, integrated)

What actually exists in the live game after round-4 integration, where it
lives, and how it is wired. Only implemented systems are listed as live;
the last section is the honest missing/partial list. All names, text and
rituals are original to Bladebound.

## Mapping table

| System | Status | Implementation | Wiring in `scripts/main.gd` |
|---|---|---|---|
| HUD medallion / player frame | Live | `ui_kit.gd` `make_player_frame` / `make_medallion` (spiked bronze medallion, angled name plate, HP arc, stat bars) | `_build_hud`, `_layout_hud` (top-left, 280×112), `_update_bars` |
| Party frames | Live (prototype MP + NPC adventurers) | `ui_kit.gd` `make_party_frames` | `_build_chat` seeds frames, `_update_party` rebuilds on change; below player frame |
| Quest book / quest log | Live | `ui_kit.gd` `make_quest_log_screen` (book pages), `quests.gd` quest data/tracker | `J` → `_toggle_quest_log`; tracker top-right under minimap |
| Chat | Live | `ui_kit.gd` `make_chat_panel` (channel tabs, lines, input, idle fade) | `_build_chat`, `_push_chat`, `_open_chat`/`_close_chat` (Enter/Esc), MP broadcast `_rpc_chat`; bottom-left 340×118 |
| Hotbar sword skills | Live | `ui_kit.gd` `make_hotbar` tray, 54 px slots, cooldown/selection/count | `_build_hud`, `_update_hotbar`; 1 Ember Blade, 2 Glacial Arc, 3 Storm Edge, F Dash Slash, 4/5 potions; hold RMB FPP aim + pull LMB charge |
| Ground / surface physics | Live | `terrain.gd` heightfield, slope speed/block, swim depth, surface classification; `surface_fx.gd` speed factors (sand/mud/water/snow/gravel…), slope slide, stride footsteps, hoofsteps, landing, footprints, dust | `speed *= surface_fx.speed_factor_at(...)`, `slope_slide(...)` added to velocity, `surface_fx.update_movement(..., mounted)` per frame; chunk ground detail `Terrain.build_ground_detail` built per chunk and rebuilt on LOD change |
| Calendar / clock / weather | Live | `world_calendar.gd` 12×30-day year, original months/seasons, clock HUD (dial, date, season, weather, temperature); `weather.gd` states/rain/fog/storm | Calendar advances beside `_update_day_night` (600 s day, synced to `time_of_day`); clock HUD above chat (`y_offset 134`); at weather's existing re-roll point the next state is rolled from season+floor weights (`roll_weather` → `weather.force`); calendar + dive appearance saved/loaded |
| Floors / rails / tower | Live (Floor 1 full, higher floors repeatable zones) | `floor_themes.gd` theme data (Floor 1 Verdant Town live, Floor 2 Amber Wilds preview palette), guard rails, Labyrinth Tower builder, `fall_state` | Rail ring at town-island edge (`WORLD_RADIUS`, road gaps, 0.85 m jumpable, no colliders so mounts never soft-lock) and around each floor zone; Labyrinth Tower beside the boss gate (offset east, colliders + lore plaque) and in each floor zone; fall below kill plane → existing death/respawn flow; floor transition text/chat use theme name/epithet/climate |
| Dive / appearance | Live | `dive_intro.gd` command → tunnel → senses → language → welcome → appearance (hair/eyes/height, model preview) | Shown once on first start before the creator (`game_state = "dive_intro"`); Esc skips to creator; `--skip-dive-intro` bypasses for test drivers; finished → creator with appearance dict stored in `appearance`, `height_scale` applied to the player model in `_build_player`; host/join on creator untouched |
| External assets | Live | `external_assets.gd`: Quaternius nature/undergrowth, Kyle Fuji mushrooms, SimpleGrassTextured grass, twisted-tree hero landmark (see `docs/ASSETS.md` for licences) | Mixed into town forest at reduced old density (kit forest 0.45 + Quaternius 0.38, undergrowth 420, mushrooms 90); grass partial swap 3,200 kit + 3,400 textured = 6,600 tufts (≤7,000); twisted tree at plaza approach with collider. Sky stays the day/night `ProceduralSkyMaterial` — Flowing Sky is vendored and available via `EXT.apply_flowing_sky` but deliberately **not wired**, because it would fight the existing sun/moon/stars cycle |
| Art cohesion | Live | `ui_kit.gd` ancient parchment/wood/bronze kit (procedural textures, Cinzel/IM Fell), `world_visuals.gd` textured materials/palettes, day-phase sun/sky grading in `_update_day_night` | All HUD/screens/creator/chat/hotbar/clock/dive use the kit; world materials from `world_visuals.gd` |
| Onboarding | Live | Objective chain in `main.gd` (`_onboard_stage`): talk to blacksmith → defeat 3 starter skeletons → main quest accepted; objective banner/tracker/compass share one source (`_update_objective`) | Starts on dive-in; chat system lines announce updates |
| Safe minimap | Live | Circular minimap + parchment full map (`map_canvas.gd`), safe-zone ring (`SAFE_CENTER`/`SAFE_RADIUS`) drawn on both, click minimap → full map, click map → waypoint | `_build_minimap`, `_update_minimap`, `_toggle_map`, `_update_safe_rings` |

| Skill slots / mastery | Live | `skill_slots.gd`: 12 slots unlock Lv1–20, 26 combat/passive/non-combat skills, train-by-use 0–1000 while equipped, milestones 100/300/600/1000, mastery chains (Katana, Dual Blades, …), identity modifiers at mastery 0 | `K` → `_toggle_skills` (slots panel, tab to skill tree); `_train_skill` hooks on melee/bow/dash/sprint/dodge/craft/brew/cook; weapon damage, speed, regen wired; save key `skill_slots`; see `docs/SKILL-SLOTS-V1.md` |

## Missing / partial (honest)

- **Flowing Sky not wired** (above): vendored + helper exists, live sky is
  ProceduralSky day/night. Wiring it needs a day/night rewrite.
- **Floor 2+ content is a repeatable zone, not a full floor**: palette/theme
  data, rails, tower, houses, gate, stronger enemies — no unique town,
  quests, boss design or music per floor. Floor 2 theme status is
  "preview" in `floor_themes.gd`.
- **Labyrinth Tower is a landmark, not climbable**: exterior, plaza, door
  dressing and colliders exist; no interior floors, stairs or boss-gate-at-
  top gameplay. Advancement still happens at the existing boss gate portal.
- **Guard rails are visual + fall detection, not solid**: no rail colliders
  (jumpable by design, mounts must not soft-lock, open world beyond the
  town ring is real terrain). Fall death only triggers below the kill
  plane, which open-world terrain normally prevents.
- **Dive appearance is partly cosmetic**: height scale changes the model;
  hair/eye colours and language are stored (and saved) but do not yet
  recolour the KayKit model or localise UI text. Voice command is a hook
  (`submit_voice_transcript`), no microphone capture.
- **Multiplayer is foundations only**: ENet host/join, position/animation/
  name sync, chat, party frames. No dedicated server, accounts, enemy/loot
  authority, anti-cheat, or verified two-instance sync on this VM.
- **No** controller support, fishing/cooking/gathering minigames, dungeon
  interior, player housing, trading/PvP, guilds, or monetisation.
- **Performance**: draw calls were reduced by baking/batching in earlier
  rounds but town/forest are still above a strict UHD budget; 60 FPS on
  i3/UHD is not guaranteed (VM frame times are llvmpipe proxies only).
