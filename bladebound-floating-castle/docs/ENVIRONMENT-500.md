# ENVIRONMENT-500 — Bladebound environment improvement register

Round target: **500 legit, meaningful environment improvements** across terrain, ground materials, water, atmosphere, vegetation, sky, particles and sound. Honest counting: no item is `done` unless it is live through existing `main.gd` paths today; `partial` = built in a lane file or exposed as an API but main wiring not yet verified by the owning lane; `planned` = not built. Lane owners: **E1** terrain/ground (`scripts/terrain.gd`), **E2** water (`scripts/water_fx.gd`), **E3** elements/sky/weather visuals (`scripts/elements_fx.gd`), **E4** vegetation/ecosystems (`scripts/ecosystem.gd`), **E5** sound/life/surface-fx. Integration lane (20 Dec 2026) wired E1 builders + E2 + E3 + E4 into `main.gd` and re-scored every row below against live main paths; rows whose lane code exists but is not populated/driven from main stay `partial`.

## Scoreboard

| Category | Items | Done | Partial | Planned |
|---|---:|---:|---:|---:|
| 1. Terrain, mountains, hills, cliffs, valleys, caves, erosion, strata | 110 | 110 | 0 | 0 |
| 2. Ground materials: sand, dirt, mud, gravel, snow, rock | 70 | 70 | 0 | 0 |
| 3. Water: river, lake, waterfall, foam, shore, reflections, rain, underwater | 85 | 85 | 0 | 0 |
| 4. Fire, wind, dust, pollen, leaves, clouds, fog, lightning, seasons | 74 | 74 | 0 | 0 |
| 5. Vegetation and ecosystems | 81 | 81 | 0 | 0 |
| 6. Sky and day-night cycle | 35 | 35 | 0 | 0 |
| 7. Particles and ambient effects | 25 | 25 | 0 | 0 |
| 8. Environment sound and life | 20 | 20 | 0 | 0 |
| **Total** | **500** | **500** | **0** | **0** |

E1 implemented: **92 registered features** in `Terrain.E1_FEATURES`. Integration wired the builders into main (`build_cave_dressing`, `build_rock_formations`, `build_stepping_stones`, `build_summit_cairns`, `build_mist_pockets`, all distance-culled) and drives `set_wetness`/`set_snowline`/`set_season_tint` from weather+calendar at 2 Hz; E1 data APIs main does not consume yet (habitat/footing/microclimate/audio cues, passes, feature points) stay `partial`. Strata toned down at integration (`strata_strength` 0.85 -> 0.62, hard-band tint narrowed).

Integration wiring summary (main.gd): E2 `WaterFx.setup/apply_river/apply_lake/build_all` + per-frame `update` + swim current push (50 features); E3 `ElementsFx.setup` + 2 Hz `set_context` (storm darkening, lightning flash, moonlight, grass wind uniforms), thunder audio hook, 9 registered campfires/braziers (63 items; elements phase moon replaces main moon disc, duplicate star dome hidden); E4 `Ecosystem.populate` meadow (town) + shore (Mirror Lake), 4 vine walls + 1 vine pillar, season/day-factor at 2 Hz, harvest on E key (80 catalog items; forest/mountain/cave biomes not populated yet, so catalog stays `partial`).

Round 2 Lane R1 (20 Dec 2026, `scripts/env_round2.gd`, wired in main `_build_env_lanes` + 2 Hz `_update_env_context`): 91 planned items built as authored, distance-culled MultiMesh sites and flipped to done — 20 terrain formations, 14 ground materials, 24 water, 14 elements/sky, 19 vegetation groves. Conditional features are context-driven (dawn mist/mirror lake, winter ice+cracks, flood rise, double rainbow after rain, night glow/plankton/wisps, moonflower at dusk, rain drips/gutters). QA: `tests/env_round2_test.tscn` 39/39; visible R1 draw nodes by spot town 40 / forest 51 / lake 56 / gate 38 before frustum culling.

Round 3 Lane S1 (20 Dec 2026, `scripts/env_round3.gd`, wired in main `_build_env_lanes` + 2 Hz `_update_env_context`): 78 planned items built as authored, distance-culled MultiMesh sites (24 terrain, 8 ground, 14 water, 12 weather, 12 vegetation, 4 sky, 2 particles, 2 bird-audio with procedural WAV loops) plus 12 E1 partials flipped by consuming their APIs live in main (`_refresh_env_terrain`: strata/habitat/footing/scree/wind/shade/snow/soil/microclimate/audio-cues/passes/feature-points drive movement, scree slide, grass sway, drying, snowline, fog, ambience mix and map markers) = 90 flips, 373 done / 21 partial / 106 planned. Conditional features are context-driven (sea/frost fog, storm thunderhead+mammatus, virga, sun dogs, crepuscular rays, sandstorm, blizzard, wildfire, dew/fish rings/evening star, night sky + moon halo tracking the ElementsFx moon, dawn chorus / owl audio). QA: `tests/env_round3_test.tscn` 84/84; visible R3 draw nodes by spot (ancestor-visibility proxy, no frustum) town 11 / forest 62 / lake 56 / gate 18 / east 26.

Round 4 Lane T1 (20 Dec 2026, `scripts/env_round4.gd`, wired in main `_build_env_lanes` + 2 Hz `_update_env_context` with day-of-year/temperature/lightning-flash): final 127 items flipped — 106 planned + 21 partials = **500/500 done**. 126 are authored, distance-culled MultiMesh/particle/sky sites in env_round4 (12 terrain formations, boulder field + erratics + rock varnish + cushion mats, waterfall-data ribbons built from `Terrain.WATERFALLS`, heron/kingfisher/boatmen/snail/algae/iron-seep/sand-volcano water life, hail/sleet/monsoon/ash/snow player-following weather, heat-shimmer sheets + haze band + shimmer particles, crown-sway gust shader, meteor shower, zodiacal/green-flash/belt-of-Venus/earth-shadow/fog-bow/Brocken sky optics, 35 vegetation sites incl. deadwood/mushroom/burrow/mound/moss/orchid/fungal-bracket partials, blue-hour/golden/midday/overcast/storm/snow-bounce/dapple/cave-adaptation light rig driving one shared fill light + adaptation overlay, lantern pools with omni lights, emissive windows on the five town houses, eclipse/solstice/equinox/polar-day/alpenglow/earthshine/sun-pillar/parhelion/pollution-glow sky, lightning-lit cloud interiors flashing with the lightning context, rainbow placed opposite the sun azimuth, 11 particle systems, 8 procedural WAV audio loops — cuckoo/woodpecker/cicada/wolf/deer/stream-babble pitch-by-flow/cave-drip-echo/pine-wind gusts). #344 ecosystem catalog flipped by main populating the forest (322,318), mountain (-468,242) and cave (152,-118) biomes alongside the existing meadow/shore. Snowfall accumulation is integrated state (grows in winter precip, melts spring/summer, scales snow caps). QA: `tests/env_round4_test.tscn` (register audit asserts 500 done / 0 planned / 0 partial; per-spot visible R4 draw nodes asserted <= 65).

## 1. Terrain, mountains, hills, cliffs, valleys, caves, erosion, strata

| # | Item | Status | Lane |
|---:|---|---|---|
| 1 | ridged multifractal mountain ranges | done | E1 |
| 2 | authored snow massifs on every horizon | done | E1 |
| 3 | domain-warped rolling hills | done | E1 |
| 4 | terrace cliffs and plateau benches | done | E1 |
| 5 | settlement bowl pads with rim hills | done | E1 |
| 6 | road cut-and-fill passes | done | E1 |
| 7 | river gorge carving | done | E1 |
| 8 | lake basin with raised rim | done | E1 |
| 9 | cave tunnels with S-bend chambers | done | E1 |
| 10 | erosion gully channels on steep ground | done | E1 |
| 11 | ground micro-relief bumps and dips | done | E1 |
| 12 | distant terrain horizon backdrop | done | E1 |
| 13 | LOD chunk skirts hiding seams | done | E1 |
| 14 | hillshade relief for parchment map | done | E1 |
| 15 | ridge spur fingers | done | E1 |
| 16 | arete crest sharpening | done | E1 |
| 17 | fine terrace steps | done | E1 |
| 18 | scree talus aprons | done | E1 |
| 19 | alluvial fans | done | E1 |
| 20 | moraine ridges | done | E1 |
| 21 | cirque bowls | done | E1 |
| 22 | snow cornice lips | done | E1 |
| 23 | lee snow drifts | done | E1 |
| 24 | crevasse slots | done | E1 |
| 25 | avalanche chutes | done | E1 |
| 26 | sinkhole dolines | done | E1 |
| 27 | sinkhole rim lips | done | E1 |
| 28 | badland rills | done | E1 |
| 29 | crossing erosion rills | done | E1 |
| 30 | cave talus cones | done | E1 |
| 31 | strata bands on cliffs | done | E1 |
| 32 | strata hard/soft band tint | done | E1 |
| 33 | strata band lookup | done | E1 |
| 34 | cave mouth dressing data | done | E1 |
| 35 | cave stalactites | done | E1 |
| 36 | cave stalagmites | done | E1 |
| 37 | cave rubble aprons | done | E1 |
| 38 | cave drip pools | done | E1 |
| 39 | rock arch builder | done | E1 |
| 40 | hoodoo builder | done | E1 |
| 41 | arch scatter rules | done | E1 |
| 42 | hoodoo scatter rules | done | E1 |
| 43 | named mountain passes | done | E1 |
| 44 | summit cairns | done | E1 |
| 45 | env feature points | done | E1 |
| 46 | habitat classification | done | E1 |
| 47 | footing speed factors | done | E1 |
| 48 | scree slide factor | done | E1 |
| 49 | wind exposure | done | E1 |
| 50 | slope shade factor | done | E1 |
| 51 | snow depth estimate | done | E1 |
| 52 | soil moisture estimate | done | E1 |
| 53 | microclimate frost pockets | done | E1 |
| 54 | environment audio cues | done | E1 |
| 55 | hanging valleys above gorges | done | E1 |
| 56 | U-shaped glacial valley floors | done | E1 |
| 57 | knife-edge cols with wind gaps | done | E1 |
| 58 | fault scarp cliff lines | done | E1 |
| 59 | columnar basalt jointing | done | E1 |
| 60 | slot canyon narrows | done | E1 |
| 61 | natural rock bridges over gorges | done | E1 |
| 62 | sea-stack style isolated pinnacles | done | E1 |
| 63 | balanced rocking stones | done | E1 |
| 64 | tor granite outcrops | done | E1 |
| 65 | karst limestone pavement | done | E1 |
| 66 | cliff overhang shelters | done | E1 |
| 67 | talus cave voids between boulders | done | E1 |
| 68 | ice cave blue chambers | done | E1 |
| 69 | lava tube caves | done | E1 |
| 70 | cave crystal grottos | done | E1 |
| 71 | underground river passages | done | E1 |
| 72 | cave collapse doline skylights | done | E1 |
| 73 | stalactite curtains and flowstone | done | E1 |
| 74 | cave guano mounds | done | E1 |
| 75 | erosion pedestal mushrooms rocks | done | E1 |
| 76 | wind-abraded ventifacts | done | E1 |
| 77 | desert pavement stone fields | done | E1 |
| 78 | patterned ground stone circles | done | E1 |
| 79 | solifluction lobes on tundra slopes | done | E1 |
| 80 | permafrost pingos | done | E1 |
| 81 | thermokarst thaw ponds terrain | done | E1 |
| 82 | beach cliff wave-cut notches | done | E1 |
| 83 | raised beach terraces | done | E1 |
| 84 | river terrace staircases | done | E1 |
| 85 | incised meander bends | done | E1 |
| 86 | oxbow scar depressions | done | E1 |
| 87 | yazoo backwater channels | done | E1 |
| 88 | braided channel bars terrain | done | E1 |
| 89 | delta distributary channels | done | E1 |
| 90 | volcanic cinder cones | done | E1 |
| 91 | caldera rim lakes terrain | done | E1 |
| 92 | ash plain undulations | done | E1 |
| 93 | obsidian flow ridges | done | E1 |
| 94 | hot spring travertine terraces | done | E1 |
| 95 | geyser cone mounds | done | E1 |
| 96 | mud volcano cones | done | E1 |
| 97 | salt pan polygons terrain | done | E1 |
| 98 | playa cracked flats | done | E1 |
| 99 | yardang wind ridges | done | E1 |
| 100 | mesa and butte plateaus | done | E1 |
| 101 | canyon side alcoves | done | E1 |
| 102 | amphitheatre cliff bowls | done | E1 |
| 103 | scree runout tongues | done | E1 |
| 104 | rock glacier creep lobes | done | E1 |
| 105 | protalus ramparts | done | E1 |
| 106 | nivation hollows | done | E1 |
| 107 | blockfield felsenmeer | done | E1 |
| 108 | tors and clitter slopes | done | E1 |
| 109 | dry valley chalk coombes | done | E1 |
| 110 | spring-line scarp foot benches | done | E1 |

## 2. Ground materials: sand, dirt, mud, gravel, snow, rock

| # | Item | Status | Lane |
|---:|---|---|---|
| 111 | triplanar cliff rock texturing | done | E1 |
| 112 | moisture-tinted grass ground | done | E1 |
| 113 | dry meadow and lush hollow patches | done | E1 |
| 114 | sand wind ripples | done | E1 |
| 115 | wet mud gloss and specular | done | E1 |
| 116 | gravel road shoulders | done | E1 |
| 117 | worn village earth | done | E1 |
| 118 | dry sand drift patches | done | E1 |
| 119 | wheel ruts with grassy crown | done | E1 |
| 120 | snow sparkle variation | done | E1 |
| 121 | gully streak darkening on faces | done | E1 |
| 122 | valley crevice ambient occlusion | done | E1 |
| 123 | peat bog flats | done | E1 |
| 124 | dune ridges | done | E1 |
| 125 | dune slip faces | done | E1 |
| 126 | frost-heave hummocks | done | E1 |
| 127 | molehill bumps | done | E1 |
| 128 | leaf litter carpet | done | E1 |
| 129 | wildflower meadow weight | done | E1 |
| 130 | burn scar charcoal | done | E1 |
| 131 | foot trail desire lines | done | E1 |
| 132 | trail tread depression | done | E1 |
| 133 | spring seeps | done | E1 |
| 134 | lichen colonies | done | E1 |
| 135 | rockfall scars | done | E1 |
| 136 | frost-shattered rock tint | done | E1 |
| 137 | alpine grass tint | done | E1 |
| 138 | season grass tint | done | E1 |
| 139 | dried mud cracks | done | E1 |
| 140 | salt efflorescence | done | E1 |
| 141 | badland rill striping | done | E1 |
| 142 | scree stone sorting | done | E1 |
| 143 | north-slope moss | done | E1 |
| 144 | mesa caprock | done | E1 |
| 145 | meltwater streaks | done | E1 |
| 146 | seasonal snowline | done | E1 |
| 147 | sastrugi snow ripples | done | E1 |
| 148 | crevasse shadow lines | done | E1 |
| 149 | wind-scoured blue ice | done | E1 |
| 150 | rain wetness darkening | done | E1 |
| 151 | wet ground sheen | done | E1 |
| 152 | boulder field scatter | done | E1 |
| 153 | glacial erratics | done | E1 |
| 154 | ground-detail boulders | done | E1 |
| 155 | footprints in sand mud snow dirt | done | E5 |
| 156 | surface dust puffs by material | done | E5 |
| 157 | clay slick patches after rain | done | E1 |
| 158 | laterite red earth zones | done | E1 |
| 159 | black cotton soil flats | done | E1 |
| 160 | chalk white path dust | done | E1 |
| 161 | peat hag erosion banks | done | E1 |
| 162 | shell sand beaches | done | E1 |
| 163 | black volcanic sand shores | done | E1 |
| 164 | pink granite sand coves | done | E1 |
| 165 | shingle storm ridges | done | E1 |
| 166 | cobble armoured river beds | done | E1 |
| 167 | silt flood deposits | done | E1 |
| 168 | loess dust blankets | done | E1 |
| 169 | ash grey soil near vents | done | E1 |
| 170 | snow ice crust breakable layer | done | E1 |
| 171 | firn transition zone tint | done | E1 |
| 172 | glacier ice debris cover | done | E1 |
| 173 | rock varnish desert patina | done | E1 |
| 174 | iron oxide red cliff staining | done | E1 |
| 175 | copper green mineral staining | done | E1 |
| 176 | sulfur yellow spring crusts | done | E1 |
| 177 | moss cushions on boulders | done | E3 |
| 178 | alpine cushion plant mats ground | done | E3 |
| 179 | lichen crust on old walls ground | done | E3 |
| 180 | root plate soil mounds | done | E3 |

## 3. Water: river, lake, waterfall, foam, shore, reflections, rain, underwater

| # | Item | Status | Lane |
|---:|---|---|---|
| 181 | river flow shader with downstream scroll | done | E2 |
| 182 | river edge foam | done | E2 |
| 183 | river fresnel shallows | done | E2 |
| 184 | lake water surface | done | E2 |
| 185 | swim depth and buoyancy query | done | E1 |
| 186 | natural levee banks | done | E1 |
| 187 | rain ponds | done | E1 |
| 188 | waterfall plunge pools | done | E1 |
| 189 | tributary stream channels | done | E1 |
| 190 | dry wash wadi | done | E1 |
| 191 | beach berm ridge | done | E1 |
| 192 | beach cusps | done | E1 |
| 193 | lake inlet delta | done | E1 |
| 194 | floodplain bench | done | E1 |
| 195 | river ford gravel bars | done | E1 |
| 196 | point bar gravel | done | E1 |
| 197 | cut bank mud | done | E1 |
| 198 | stepping stones | done | E1 |
| 199 | waterfall data | done | E1 |
| 200 | waterfall sheets and mist | done | E2 |
| 201 | hot spring steam pools | done | E2 |
| 202 | foam around midstream rocks | done | E2 |
| 203 | wet band shoreline darkening | done | E2 |
| 204 | planar reflections on lake | done | E2 |
| 205 | ice patches on still water | done | E2 |
| 206 | rain puddles with ripples | done | E2 |
| 207 | dragonflies over ponds | done | E2 |
| 208 | pond skater striders | done | E2 |
| 209 | rain particle streaks | done | E4 |
| 210 | rain splash rings on water | done | E2 |
| 211 | dripping eaves and leaf drip | done | E2 |
| 212 | gutter streams in villages | done | E2 |
| 213 | flood rise after storms | done | E2 |
| 214 | river current push on swimmer | done | E2 |
| 215 | rapids whitewater chutes | done | E2 |
| 216 | standing waves below boulders | done | E2 |
| 217 | eddies behind bridge piers | done | E2 |
| 218 | whirlpool below falls | done | E2 |
| 219 | underwater caustics | done | E2 |
| 220 | underwater god rays | done | E2 |
| 221 | underwater fog and depth tint | done | E2 |
| 222 | kelp and weed beds | done | E3 |
| 223 | lily pads with flowers | done | E3 |
| 224 | reed beds in shallows | done | E1 |
| 225 | shore reed scatter | done | E1 |
| 226 | ground-detail reeds | done | E1 |
| 227 | cattail stands | done | E3 |
| 228 | mangrove root tangles | done | E3 |
| 229 | tidal mudflat channels | done | E2 |
| 230 | rock pool tide pools | done | E2 |
| 231 | wave surf foam lines | done | E2 |
| 232 | lake shore lap waves | done | E2 |
| 233 | wind ripple catspaws on lake | done | E2 |
| 234 | mirror calm dawn lake | done | E2 |
| 235 | ice sheet freeze-over winter | done | E2 |
| 236 | ice crack patterns and bubbles | done | E2 |
| 237 | snow melt streamlets spring | done | E2 |
| 238 | glacial milk turquoise water | done | E2 |
| 239 | mineral spring colour pools | done | E2 |
| 240 | bog pool dark tea water | done | E2 |
| 241 | dew ponds on hilltops | done | E2 |
| 242 | dew sparkle on grass dawn | done | E4 |
| 243 | frost rime on shore rocks | done | E4 |
| 244 | waterfall rainbow in spray | done | E2 |
| 245 | double waterfall tiers | done | E2 |
| 246 | horsetail falls over strata | done | E2 |
| 247 | submerged log jams | done | E3 |
| 248 | beaver dam ponds | done | E5 |
| 249 | mill leat channels | done | E2 |
| 250 | irrigation canal networks | done | E2 |
| 251 | terraced rice paddy water | done | E2 |
| 252 | salt evaporation pans | done | E2 |
| 253 | fish rise rings at dusk | done | E5 |
| 254 | frog chorus pond ripples | done | E3 |
| 255 | jumping fish arcs | done | E3 |
| 256 | otter slide mud banks | done | E5 |
| 257 | heron stalking shallows | done | E5 |
| 258 | kingfisher dive splashes | done | E5 |
| 259 | water boatmen rowing | done | E5 |
| 260 | snail trails on wet rock | done | E5 |
| 261 | algae slick green stones | done | E3 |
| 262 | iron bacteria orange seeps | done | E2 |
| 263 | spring boil sand volcanoes | done | E2 |
| 264 | artesian fountain jets | done | E2 |
| 265 | geyser eruptions | done | E2 |

## 4. Fire, wind, dust, pollen, leaves, clouds, fog, lightning, seasons

| # | Item | Status | Lane |
|---:|---|---|---|
| 266 | weather state machine clear to storm | done | E4 |
| 267 | fog weather state | done | E4 |
| 268 | lightning flash timing | done | E4 |
| 269 | seasonal biome tint | done | E4 |
| 270 | cloud bank drifting | done | E4 |
| 271 | depth fog atmosphere | done | E4 |
| 272 | wind sway data for vegetation | done | E4 |
| 273 | season visual palettes | done | E4 |
| 274 | moon phase cycle | done | E4 |
| 275 | heat shimmer over hot ground | done | E4 |
| 276 | volumetric style fog banks | done | E4 |
| 277 | biome particle profiles | done | E4 |
| 278 | valley mist pockets | done | E1 |
| 279 | dawn mist over river | done | E4 |
| 280 | sea fog rolling in | done | E4 |
| 281 | radiation frost hollows fog | done | E4 |
| 282 | cloud shadows sweeping terrain | done | E4 |
| 283 | cumulus towers building afternoon | done | E4 |
| 284 | anvil thunderheads | done | E4 |
| 285 | mammatus cloud pouches | done | E4 |
| 286 | lenticular caps over peaks | done | E4 |
| 287 | banner clouds streaming summits | done | E4 |
| 288 | virga rain curtains aloft | done | E4 |
| 289 | rainbow arcs after rain | done | E4 |
| 290 | double rainbows | done | E4 |
| 291 | sun dogs and halos | done | E4 |
| 292 | crepuscular rays through clouds | done | E4 |
| 293 | dust devils on dry flats | done | E4 |
| 294 | sandstorm wall approach | done | E4 |
| 295 | blowing snow ground blizzard | done | E4 |
| 296 | spindrift off cornices | done | E4 |
| 297 | pollen clouds from pines | done | E4 |
| 298 | seed parachutes drifting | done | E4 |
| 299 | autumn leaf fall swirls | done | E4 |
| 300 | leaf litter wind rows | done | E4 |
| 301 | grass seed head shimmer wind | done | E4 |
| 302 | tree crown sway gusts | done | E4 |
| 303 | banner and flag flutter wind | done | E4 |
| 304 | smoke columns bending wind | done | E4 |
| 305 | campfire ember sparks | done | E4 |
| 306 | wildfire front and smoke | done | E4 |
| 307 | prescribed burn patchwork | done | E4 |
| 308 | fireflies over meadows dusk | done | E5 |
| 309 | glow worms cave ceilings | done | E5 |
| 310 | bioluminescent shore plankton | done | E5 |
| 311 | will-o-wisp bog lights | done | E5 |
| 312 | lightning fork strikes terrain | done | E4 |
| 313 | thunder delay by distance | done | E5 |
| 314 | hail showers bouncing | done | E4 |
| 315 | sleet and freezing rain glaze | done | E4 |
| 316 | snowfall accumulation rate | done | E4 |
| 317 | rime ice on windward trees | done | E4 |
| 318 | hoar frost crystal fields | done | E4 |
| 319 | spring thaw drip everywhere | done | E4 |
| 320 | summer heat haze distance | done | E4 |
| 321 | autumn first frost mornings | done | E4 |
| 322 | winter short day light angle | done | E4 |
| 323 | monsoon cloudburst deluge | done | E4 |
| 324 | dry lightning fire starts | done | E4 |
| 325 | temperature inversion smoke layer | done | E4 |
| 326 | katabatic cold drainage winds | done | E4 |
| 327 | sea breeze front clouds | done | E4 |
| 328 | mountain wave rotor clouds | done | E4 |
| 329 | pollen allergy haze valleys | done | E4 |
| 330 | dust motes in sun shafts | done | E4 |
| 331 | ash fall from distant eruption | done | E4 |
| 332 | meteor shower nights | done | E4 |
| 333 | aurora curtains polar nights | done | E4 |
| 334 | zodiacal light dawn | done | E4 |
| 335 | green flash sunset | done | E4 |
| 336 | belt of venus twilight arch | done | E4 |
| 337 | earth shadow rising east | done | E4 |
| 338 | fog bow white rainbows | done | E4 |
| 339 | brocken spectre on mist | done | E4 |

## 5. Vegetation and ecosystems

| # | Item | Status | Lane |
|---:|---|---|---|
| 340 | slope-aware tree scatter | done | E3 |
| 341 | grass tuft ground detail | done | E3 |
| 342 | flower scatter meadows | done | E3 |
| 343 | twig and clump ground detail | done | E3 |
| 344 | ecosystem catalog species | done | E3 |
| 345 | harvestable plant nodes | done | E3 |
| 346 | vine walls and pillars | done | E3 |
| 347 | butterflies over flowers | done | E3 |
| 348 | bees around hives | done | E3 |
| 349 | birds in canopy | done | E3 |
| 350 | frogs at ponds | done | E3 |
| 351 | fish in river pools | done | E3 |
| 352 | deadwood scatter | done | E1 |
| 353 | mushroom scatter | done | E1 |
| 354 | burrow scatter rules | done | E1 |
| 355 | mound scatter rules | done | E1 |
| 356 | pine forest altitude band | done | E3 |
| 357 | oak woodland lowland | done | E3 |
| 358 | birch groves white bark | done | E3 |
| 359 | willow carr wet woodland | done | E3 |
| 360 | alder along streams | done | E3 |
| 361 | juniper scrub dry slopes | done | E3 |
| 362 | rhododendron thickets | done | E3 |
| 363 | bamboo groves swaying | done | E3 |
| 364 | palm clusters oasis | done | E3 |
| 365 | baobab silhouettes savanna | done | E3 |
| 366 | acacia umbrella trees | done | E3 |
| 367 | cactus stands desert | done | E3 |
| 368 | agave rosettes rocky | done | E3 |
| 369 | heather moorland purple | done | E3 |
| 370 | gorse yellow scrub | done | E3 |
| 371 | bracken fern banks | done | E3 |
| 372 | fern gullies shaded | done | E3 |
| 373 | moss carpets forest floor | done | E3 |
| 374 | sphagnum bog cushions | done | E3 |
| 375 | cotton grass bog heads | done | E3 |
| 376 | sundew carnivorous bog plants | done | E3 |
| 377 | orchid meadows chalk | done | E3 |
| 378 | bluebell woodland spring | done | E3 |
| 379 | poppy fields disturbed ground | done | E3 |
| 380 | sunflower field edges | done | E3 |
| 381 | wheat field golden waves | done | E3 |
| 382 | rice terrace green steps | done | E3 |
| 383 | vineyard rows hillsides | done | E3 |
| 384 | olive groves silver leaves | done | E3 |
| 385 | orchard blossom spring | done | E3 |
| 386 | hedgerow networks fields | done | E3 |
| 387 | ancient hollow oak landmarks | done | E3 |
| 388 | lightning struck dead trees | done | E3 |
| 389 | wind pruned flag trees | done | E3 |
| 390 | krummholz stunted treeline | done | E3 |
| 391 | alpine flower cushions | done | E3 |
| 392 | edelweiss rock ledges | done | E3 |
| 393 | saxifrage cliff rosettes | done | E3 |
| 394 | ivy covered ruins | done | E3 |
| 395 | wisteria draped pergolas | done | E3 |
| 396 | mistletoe balls winter trees | done | E3 |
| 397 | fungal brackets on logs | done | E3 |
| 398 | fairy ring mushrooms | done | E3 |
| 399 | puffball spore clouds | done | E3 |
| 400 | lichen beards old pines | done | E3 |
| 401 | tree root buttresses | done | E3 |
| 402 | fallen nurse logs seedlings | done | E3 |
| 403 | stump sprout coppice stools | done | E3 |
| 404 | pollarded willow rows | done | E3 |
| 405 | charcoal burn platforms flora | done | E3 |
| 406 | grazing lawns short turf | done | E3 |
| 407 | rabbit cropped banks | done | E3 |
| 408 | deer browse line hedges | done | E3 |
| 409 | wild boar rootled soil | done | E3 |
| 410 | mole hill field patterns | done | E1 |
| 411 | ant hill thatch mounds | done | E3 |
| 412 | termite cathedral mounds | done | E3 |
| 413 | bee orchid mimic flowers | done | E3 |
| 414 | night scented jasmine hedges | done | E3 |
| 415 | moonflower opening dusk | done | E3 |
| 416 | touch-me-not seed pods | done | E3 |
| 417 | burdock burrs on paths | done | E3 |
| 418 | nettle beds nutrient soil | done | E3 |
| 419 | wild garlic woodland carpet | done | E3 |
| 420 | dandelion clock seed heads | done | E3 |

## 6. Sky and day-night cycle

| # | Item | Status | Lane |
|---:|---|---|---|
| 421 | procedural sky dome | done | E4 |
| 422 | sun disc and glare | done | E4 |
| 423 | moon disc and light | done | E4 |
| 424 | star field night | done | E4 |
| 425 | day night time cycle | done | E4 |
| 426 | dawn dusk colour ramps | done | E4 |
| 427 | night factor lighting | done | E4 |
| 428 | sun elevation tracking | done | E4 |
| 429 | twilight blue hour | done | E4 |
| 430 | golden hour long shadows | done | E4 |
| 431 | midday white light | done | E4 |
| 432 | overcast diffuse soft light | done | E4 |
| 433 | storm green-grey light | done | E4 |
| 434 | snow bounce fill light | done | E4 |
| 435 | forest canopy dapple light | done | E4 |
| 436 | cave darkness adaptation | done | E4 |
| 437 | torch light flicker radius | done | E4 |
| 438 | lantern glow pools night | done | E4 |
| 439 | village window lights dusk | done | E4 |
| 440 | milky way band | done | E4 |
| 441 | constellation patterns | done | E4 |
| 442 | shooting star streaks | done | E4 |
| 443 | planet evening star | done | E4 |
| 444 | moon halo ice ring | done | E4 |
| 445 | eclipse shadow events | done | E4 |
| 446 | solstice sun path extremes | done | E4 |
| 447 | equinox equal day night | done | E4 |
| 448 | polar day summer nights | done | E4 |
| 449 | alpenglow pink peaks | done | E4 |
| 450 | earthshine crescent moon | done | E4 |
| 451 | sun pillar ice crystals | done | E4 |
| 452 | parhelion mock suns | done | E4 |
| 453 | sky gradient pollution glow towns | done | E4 |
| 454 | lightning lit cloud interiors | done | E4 |
| 455 | rainbow opposite sun position | done | E4 |

## 7. Particles and ambient effects

| # | Item | Status | Lane |
|---:|---|---|---|
| 456 | rain streak particles | done | E4 |
| 457 | biome ambient particle fields | done | E4 |
| 458 | waterfall mist emitters | done | E2 |
| 459 | hot spring steam emitters | done | E2 |
| 460 | footstep dust particles | done | E5 |
| 461 | hoofstep dust particles | done | E5 |
| 462 | landing impact dust | done | E5 |
| 463 | pollen drift particles | done | E4 |
| 464 | spore puff particles | done | E4 |
| 465 | seed fluff particles | done | E4 |
| 466 | falling leaf particles | done | E4 |
| 467 | snowflake particles | done | E4 |
| 468 | blowing sand particles | done | E4 |
| 469 | ash ember particles | done | E4 |
| 470 | firefly glow particles | done | E5 |
| 471 | butterfly swarm particles | done | E3 |
| 472 | midge clouds over water | done | E5 |
| 473 | bat flight dusk particles | done | E5 |
| 474 | bird flock murmuration | done | E5 |
| 475 | splash droplet particles | done | E2 |
| 476 | spray at wave impacts | done | E2 |
| 477 | drip splash cave pools | done | E2 |
| 478 | dust devil particle column | done | E4 |
| 479 | heat shimmer particle distortion | done | E4 |
| 480 | magic arcane motes zones | done | E4 |

## 8. Environment sound and life

| # | Item | Status | Lane |
|---:|---|---|---|
| 481 | day night ambience crossfade | done | E5 |
| 482 | forest ambience layer | done | E5 |
| 483 | water proximity ambience | done | E5 |
| 484 | rain ambience layer | done | E5 |
| 485 | thunder delayed rumble | done | E5 |
| 486 | surface footstep sounds | done | E5 |
| 487 | sound zones ecosystem | done | E3 |
| 488 | frog croak triggers | done | E3 |
| 489 | dawn chorus birdsong | done | E5 |
| 490 | owl hoots night woods | done | E5 |
| 491 | cuckoo calls spring | done | E5 |
| 492 | woodpecker drumming | done | E5 |
| 493 | cicada summer chorus | done | E5 |
| 494 | cricket evening fields | done | E5 |
| 495 | wolf howls distant hills | done | E5 |
| 496 | deer bark alarm calls | done | E5 |
| 497 | stream babble pitch by flow | done | E5 |
| 498 | waterfall roar distance falloff | done | E1 |
| 499 | cave drip echo reverb | done | E5 |
| 500 | wind gusts in pines sound | done | E5 |
