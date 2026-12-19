# Bladebound — Improvement List (160 items, 19 Dec 2026)

Priority key: P0 = this swarm round, P1 = next, P2 = later. Every item must be verified by screenshot/test before it counts as done. No fake counts: a "change" = one implemented, tested improvement.

STATUS 19 Dec 2026 swarm round: implemented+tested across lanes 1-5 and
wired into main.gd — world visuals (A mostly), UI/map/fonts (C mostly),
quests/economy/weather/save/achievements (D mostly), combat/audio
(B/E mostly), performance harness + draw-call fixes (F partial).
Remaining/partial: armour sets, accessories, fishing minigame, Floor 2
full content, dungeon, controller, multiplayer sync depth, dedicated
server. See lane reports in commit history; honest count in delivery
report, not 1000.

STATUS swarm round 2 (19 Dec 2026, integrated + QA'd): map bake
(21,227→83 draws open, minimap 2,082→33), world batching + layer/
z-fight fixes, shop screen (E at counters), crafting/alchemy +
blacksmith anvil upgrades, 25-node skill tree (K), idle-XP fix
(NPC kills no longer credit the player; 15 s tag/assist window),
pause-mouse fix (Esc frees cursor, panels close with Esc), crosshair
ring removed (soft lock + arc/ring aim remain), ancient parchment/
wood/bronze UI kit HUD (player frame, hotbar tray, minimap compass
frame, quest tracker, party frames, boss bar), real-world scale
(player 2.52 m→1.80 m, doors/trees/props/horse/animals normalised),
terrain heightfield (river/lake/roads/bridges/3 caves, slope/swim,
chunk LOD streaming, height-sampled scatter/NPCs/loot/projectiles).
Honest gaps: chat panel restyled via kit panels but not rebuilt as
the tabbed kit chat; compass is kit-panel + label, not the ribbon
widget; cave interiors use material darkness (no lightmap); chunk
build is GDScript-bound and time-sliced.

STATUS round 4 (19-20 Dec 2026, integrated): HUD medallion/party
frames, quest book, tabbed chat, hotbar sword skills (batch14 kit);
terrain surface physics + footsteps/hoofsteps/landing/footprints/dust
and per-chunk ground detail with LOD rebuild; world calendar + clock
HUD above chat + seasonal/floor weather re-roll; floor themes, edge
guard rails + fall death, Labyrinth Tower landmark beside the boss
gate; dive intro (command/tunnel/senses/language/welcome/appearance,
Esc skips) before the creator with height scale applied; Quaternius
nature/undergrowth + mushrooms mixed into the forest at reduced old
density, SimpleGrass textured grass partial swap (6,600 tufts total),
twisted-tree landmark. Flowing Sky vendored but NOT wired (would fight
day/night ProceduralSky). Full map + honest gaps: docs/MECHANICS-MAP.md.
Remaining/partial: tower interior/climb, Floor 2 full content,
appearance recolour/localisation, voice capture, controller, dungeon,
dedicated server/full MMO, UHD 60 FPS guarantee.

STATUS lane N3 (20 Dec 2026, accessibility/UI/audio polish, NOT yet
wired into main.gd — coordinator step, ~6 lines in
scripts/accessibility.gd header): NEW scripts/accessibility.gd
(settings data + sanitize + ConfigFile persistence, subtitle/caption
overlay with queue/dedupe/priority, camera-shake slider data +
reduce-motion/flash caps, text/subtitle scale, colourblind modes);
ui_kit rarity shape+pips icons on item slots/tooltips + settings
legend (colour never alone), settings rows for text scale / camera
shake / subtitle size+plate / high-contrast / colour-vision palette /
rarity icons with correct defaults (was midpoint), make_theme
text_scale; audio_director caption cues for barks/bell/thunder/quest
jingles (distance-qualified) + volumes_dict/apply_volumes. Item 87
implemented as a layer, live only after main.gd binds it (bind_audio /
bind_settings_screen / scaled_shake); item 72 settings UI complete,
apply/persist for non-audio rows rides the same binding; item 123
sliders+data done, ducking already existed. Still open: controller
(86), key-rebind capture (72 partial), resolution/fullscreen apply.

STATUS night integration (20 Dec 2026, lanes N1+N2+N3 wired into
main.gd + QA'd): N1 perf — town-plaza 939 draws / 1.39M prims,
forest 692 draws / 335K prims (1280x720 perf_harness, llvmpipe;
round 2 was town 1,664 / forest 1,600 — both spots now under the
1,000-draw budget; frame ms on llvmpipe is not a UHD FPS claim).
N2 content live: 12 side quests + 3 rotating bounties in the quest
table with [E] quest-giver accept/talk/turn-in at giver spots
(active turn-in/talk outranks accepting another quest from the same
giver), kill/collect/visit/talk objective hooks (shop buys and
harvests count as collects), daily bounty-board refresh on calendar
day rollover, 3 mini-bosses spawned (Karg, Varo, Sahra — melee-only
until _villain_ability arms exist for their ids), 8 lore plaques via
the existing [E]-Read plaque system, Amber Wilds fauna restocked on
Floor 2 entry. N3 accessibility live: settings screen seeded with
live a11y + audio values and bound (toggles/sliders persist to
user://accessibility.cfg, Reset Defaults resets a11y), subtitle/
caption overlay bound to audio cues (bell/barks/thunder/jingles),
villain + quest dialogue subtitled, camera shake scaled by slider,
hurt-flash alpha capped. QA: clean --import (0 script errors),
content_pack_test 66/66, accessibility_test 55/55,
night_integration_test 27/27 boots main and exercises the
wiring end-to-end (tests/ excluded from push). Honest gaps: mini-boss abilities,
bounty board has no physical board prop (chat + quest log [J]),
subtitle plate overlaps the bottom hint line, boot map-bake is slow
on llvmpipe (many ~3-14 s sprite bakes; real GPU unmeasured).

## A. World visuals — ground, forest, sky (P0)
1. Replace flat green ground with textured grass (albedo + roughness variation, tiled seamlessly)
2. Ground colour variation patches (dry grass, moss, dirt) via vertex/noise blending
3. Dirt paths between settlements with worn edges, not flat strips
4. Cobblestone plaza/streets in Emberfall and Aurelion with real texture
5. Replace cone "candy" trees with real CC0 tree models (multiple species)
6. Tree variation: scale, rotation, trunk/leaf colour tint per instance
7. Dense forest clusters with undergrowth, not evenly scattered singles
8. Forest floor: ferns, bushes, fallen logs, mushrooms, rocks
9. Instanced grass blades/tufts near player (MultiMesh, distance-faded)
10. Flower meadows (batch8 reference) in patches with colour clusters
11. Rocks/cliffs with textured material and moss tint, varied shapes
12. River water: animated shader, transparency, foam edges, reflections fake
13. Lake shore: sand/dirt bank blend, reeds, lily pads
14. Waterfall at floating islands with particle mist
15. Sky: gradient + sun disc + layered clouds (billboard puffs, no ground clipping)
16. Volumetric-feel fog: distance haze matched to sky colour per time of day
17. Lighting: soft shadows with tuned bias, no shadow acne/peter-panning
18. Ambient occlusion feel: contact darkening under buildings/trees (decals/gradient)
19. Tonemapping/exposure per time of day, no blown-out noon, readable night
20. Moon: crater texture, halo, moonlight direction matches moon position
21. Stars with size/brightness variation, Milky Way band
22. Sunrise/sunset colour grading, god-ray fake at low sun
23. Buildings: textured plaster/stone/wood/roof materials, not flat colours
24. Roof shingle texture + ridge caps + chimneys with smoke particles
25. Windows: warm emissive at night, frames, shutters, flower boxes
26. Doors with handles/hinges, opening animation + creak
27. Market stalls: cloth canopies with stripes, goods (fruit, bread, potions)
28. Props pass: barrels, crates, carts, hay, fences, lanterns, signs everywhere logical
29. Palace: stone texture, banners waving, stained glass, braziers with fire
30. Temple ruins: vines, broken columns, moss, god-light shafts
31. World-tree: glowing leaves particles, roots, light rays
32. Floating islands: rock underside texture, waterfalls, chains/anchors
33. Distant mountains silhouette ring with snow, atmospheric perspective
34. See-through fixes: backface culling audit, no hollow interiors visible, roof fade only inside
35. Collision audit visuals: invisible walls removed, fences/gates solid
36. LOD + distance culling so density does not kill FPS on i3/8GB
37. Texture resolution pass: 1K for hero surfaces, mipmaps on everything
38. Anisotropy on ground/paths so textures stay sharp at grazing angles

## B. Characters, animation, combat (P0/P1)
39. Character material pass: cloth/metal/leather roughness difference
40. Hair/cape secondary motion polish, no clipping in any state
41. Weapon trails with gradient fade, timed to swing arc
42. Hit-stop, camera shake scaled by hit weight, directional knockback
43. Enemy hit reactions: flinch, stagger, armour spark on blocked hits
44. Death animations + dissolve/loot burst, no T-pose ever
45. Boss intro camera sweep + name/title card
46. Boss phase changes visual (aura, weapon glow, arena effects)
47. Combo counter + style rank in HUD
48. Dodge roll with i-frames + dust trail (separate from dash slash)
49. Block/parry timing window with parry flash + sound
50. Enemy AI: patrol, aggro range, leash, pack tactics, flee at low HP
51. Ranged enemies: telegraphed shots, dodgeable projectiles
52. Villain unique arenas/props at their locations
53. NPC villagers: routines (walk, chat, work), speech bubbles, names
54. NPC adventurers: party invites, follow/assist behaviour
55. Animal animation polish: graze, flee, wolf pack hunt, bird flocking
56. Horse: mane/tail motion, saddle, hoof dust, neigh, mount camera
57. Swimming/wading in river/lake with splash + slow movement
58. Climbing ladders/roofs at marked spots
59. Fall damage + landing roll
60. Status effects visuals: burn, freeze, poison, stun icons + particles

## C. UI/UX (P0)
61. Serif display font for titles/map (biggest map gap), clean sans for body
62. HUD frame ornament: corner brackets, thin gold rules, consistent panels
63. Minimap: rotating smoothly, zoom levels, marker filters
64. Map: paper grain + hatching pass, muted palette, curved region lettering
65. Quest tracker: multiple quests, distance, turn-in marker
66. Quest log screen (J) with story text and rewards
67. Inventory: drag/drop, sort, rarity colours, item tooltips with stats [N3: rarity shape+pips icons on slots/tooltips; drag/drop still open]
68. Equipment screen: paper-doll, stat comparison on hover
69. Shop UI: buy/sell, gold, stock that refreshes
70. Crafting/alchemy UI: recipes, ingredients, success animation
71. Skill tree screen: unlock nodes with skill points per level
72. Settings menu: resolution, quality presets, volume sliders, key rebind [N3: full row set + correct defaults + persistence data; rebind capture + resolution apply still coordinator]
73. Pause menu with resume/save/quit, world freezes correctly
74. Save/load slots with character, floor, level, playtime, screenshot thumb
75. Death screen: respawn options, XP/gold penalty shown honestly
76. Level-up screen: stat choices, skill point spend
77. Dialogue UI: portrait, name, typewriter text, choices
78. Tutorial prompts: contextual, dismissible, never overlapping
79. Damage numbers: crit bigger/gold, player damage red at screen edge
80. Boss bar: phase pips, enrage tint
81. Party frames: HP/MP, buffs, distance, out-of-range fade
82. Chat: channels (local/party/system), timestamps, scroll, emotes
83. Nameplates: guild/title line, level colour by threat
84. Loading screen: tips, artwork, progress bar honest
85. Main menu: animated background scene, continue/new/settings/quit
86. Controller support: full gamepad mapping + prompts switch
87. Accessibility: UI scale slider, colourblind-safe markers, subtitles for barks [N3: implemented in accessibility.gd + ui_kit rows + audio caption cues; needs main.gd binding to be live]
88. FPS/quality auto-tuner: measures frame time, steps density down/up

## D. Systems, content, progression (P1)
89. Main quest chain: Emberfall → villages → palace → boss gate → Floor 2
90. Side quests per village tied to their lore (wheat, pine, mill)
91. Bounty board: rotating villain/animal hunts with rewards
92. Economy: gold sinks (shop, inn, repair), prices balanced
93. Inn: rest to heal/save, day/night skip
94. Blacksmith: upgrade weapons/armour with materials from animals/enemies
95. Enchanting: rune slots on weapons (teal/red/crystal themes)
96. Armour sets with set bonuses, visible on character
97. Accessory slots: ring, amulet, boots, gloves with stats
98. Consumables: food buffs, elixirs, bombs, traps
99. Gathering: herbs, ore nodes, wood with tool animations
100. Fishing at lake/river with minigame
101. Cooking at campfires, recipes from ingredients
102. Day/night NPC schedules, shops close at night, lamps light
103. Weather: rain, fog, wind, storm with lightning; affects visibility/sound
104. Seasons tint per biome/floor
105. Floor 2 full content: own town, quests, boss, palette, music
106. Floor 3 stub: gate, preview area, unique biome
107. Dungeon interior: torch-lit rooms, traps, treasure, mini-boss
108. Treasure chests: locked, key drops, mimic chance
109. Hidden collectibles: lore stones, vista points, completion %
110. Achievements screen with unlock toasts
111. Reputation per village, discounts/titles at thresholds
112. Guild/clan name + banner colour for multiplayer identity
113. PvP duel flag in arena at Aurelion (multiplayer)
114. Trading between players (multiplayer) with confirm window
115. Persistent world state per save: chests opened, quests, villagers met

## E. Audio (P0/P1)
116. Music: town/village/palace/boss/night layers crossfading
117. Ambient: birds day, crickets night, wind in forest, river near water
118. Footsteps per surface: grass, stone, wood, water splash
119. UI sounds: hover, click, open/close, error, quest accept/complete
120. Combat layers: swing whoosh by weapon weight, armour clank, crit sting
121. Villain voice barks (synth-free: recorded/CC0 grunts) + intro sting
122. Weather audio: rain, thunder distance delay, wind gusts
123. Mixer: master/music/SFX/ambient sliders, ducking in menus [N3: volumes_dict/apply_volumes persistence data added]
124. Spatial audio: distance falloff + pan for enemies, water, bells
125. Church/clock bell at noon/midnight in Emberfall

## F. Performance & technical (P0)
126. Frame budget target: 60 FPS at 1280x720 on i3/UHD, measured not guessed
127. MultiMesh for trees/grass/rocks/flowers; one draw call per type per chunk
128. Chunk streaming hysteresis: no pop-in, fade/scale-in for props
129. Occlusion: buildings/terrain cull interiors and far chunks
130. Shadow cascade/distance tuned, static shadows baked-feel for buildings
131. Texture atlas for props/UI icons, compressed formats
132. Object pooling: projectiles, particles, damage numbers, loot
133. Particle budgets per effect, quality-scaled counts
134. Script hot-path audit: no per-frame allocations, cached node refs
135. Physics layers audit: only needed collisions, shapes simplified
136. Save file versioning + corruption backup
137. Crash/error log screen with copyable report
138. Automated screenshot regression: fixed camera spots, diff vs reference
139. Automated playthrough bot: full loop, FPS log, error count = 0 gate
140. Build/export presets: Windows/Linux one-click, icon, version string

## G. Multiplayer / MMORPG path (P1/P2)
141. Host/join polish: server browser LAN, password, player list
142. Sync: health, abilities, loot ownership, enemy state authority
143. Party system: invite, shared XP/quest credit, party chat
144. Emotes wheel + sitting/dancing animations
145. Player housing plot in Emberfall (later)
146. Dedicated server headless build + config (later)
147. Accounts/auth design doc (later, no fake claims)
148. Anti-cheat basics: server-validated damage/speed (later)

## H. Polish & feel (P0/P1)
149. Intro dive sequence: headset UI, character creation in-world
150. First-spawn cinematic pan of Emberfall + objective tutorial
151. Arrival banners with village crest icons
152. Photo mode: free camera, hide UI, filters
153. Screenshot key with watermark-free capture to user folder
154. Idle animations variety, look-at NPCs/points of interest
155. Rain/wind cloth motion on banners/capes
156. Fireflies at night in forest, pollen in meadows day
157. Shooting stars + rare aurora night event
158. Festival day event in Emberfall: stalls, fireworks, mini-games
159. Credits screen listing every CC0/CC-BY source honestly
160. README/controls in-game help screen (H) with every key
