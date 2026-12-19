# Ability & loot SFX credits

All files below were sourced from OpenGameArt.org on 2026-12-19, licence-checked
on each source page, then trimmed/faded/peak-normalised with ffmpeg and encoded
as Ogg Vorbis, 44.1 kHz stereo. No NC/ND material, nothing ripped from
commercial games or anime. CC0 files need no credit; they are credited here
anyway. The two CC-BY files **must** keep their attribution lines in the
game's credits.

## Ability sounds

| File | Duration | Source (original file) | Author | Source page | Licence | Edits |
|---|---|---|---|---|---|---|
| `fireball_cast.ogg` | 1.60 s | "Fireball" (`105016__julien-matthey__jm-fx-fireball-01.wav`) | Julien Matthey | https://opengameart.org/content/fireball-1 | CC0 1.0 | Trimmed 0.12–1.72 s, 0.30 s fade-out, peak-normalised to ≈ −1 dB |
| `fireball_impact.ogg` | 1.00 s | "25 CC0 bang / firework SFX" (`bang_03.ogg`, recorded firework bang) | rubberduck | https://opengameart.org/content/25-cc0-bang-firework-sfx | CC0 1.0 | Trimmed 0.03–1.03 s, 0.20 s fade-out, peak-normalised |
| `frost_nova.ogg` | 1.84 s | "Freeze Spell" (`freeze.wav`) | artisticdude | https://opengameart.org/content/freeze-spell-0 | CC0 1.0 | Trimmed 0.18–2.02 s, 0.25 s fade-out, peak-normalised |
| `frost_nova_shatter.ogg` | 0.62 s | "Ice spells" (`ice.wav`, ice crackle from Stephan/pdsounds via bart) | bart | https://opengameart.org/content/ice-spells | CC0 1.0 | Trimmed 0–0.62 s, +7 dB into a limiter (quiet body, hot transients), 0.12 s fade-out, peak-normalised |
| `lightning_zap.ogg` | 0.67 s | "Ice & Electricity Magic" (`qubodupElectricityDamage01.flac`) | Iwan 'qubodup' Gabovitch | https://opengameart.org/content/ice-electricity-magic | **CC-BY 3.0** | Full clip, 0.10 s fade-out, peak-normalised |
| `lightning_strike.ogg` | 2.50 s | "Thunder, Very Close, Rain, 01" (`Thunder, Very Close, Rain, 01.wav`, field recording, Zoom H1, England 2016) | InspectorJ | https://opengameart.org/content/thunder-very-close-rain-01 | **CC-BY 3.0** | Trimmed 1.06–3.56 s (the close crack + rolling rumble; faint rain remains in the tail), 30 Hz high-pass, 0.60 s fade-out, peak-normalised |
| `dash_slash.ogg` | 0.70 s | Mix of "100 CC0 SFX #2" (`sfx100v2_air_02.ogg`, air whoosh) + "80 CC0 RPG SFX" (`blade_02.ogg`) | rubberduck | https://opengameart.org/content/100-cc0-sfx-2 and https://opengameart.org/content/80-cc0-rpg-sfx | CC0 1.0 | Whoosh trimmed to 0.70 s at −7 dB with fade-out; blade layered in at +90 ms; limiter, peak-normalised |

### Required CC-BY attribution lines (copy into game credits)

- Ice and Electricity Magic by Iwan 'qubodup' Gabovitch http://opengameart.org/users/qubodup — CC-BY 3.0 (https://creativecommons.org/licenses/by/3.0/)
- "Thunder, Very Close, Rain, 01.wav" by InspectorJ (www.jshaw.co.uk) — CC-BY 3.0 (https://creativecommons.org/licenses/by/3.0/)

## Loot pickup sounds

| File | Duration | Source (original file) | Author | Source page | Licence | Edits |
|---|---|---|---|---|---|---|
| `loot_coin.ogg` | 0.58 s | "80 CC0 RPG SFX" (`item_coins_02.ogg`) | rubberduck | https://opengameart.org/content/80-cc0-rpg-sfx | CC0 1.0 | Trimmed 0–0.58 s, fade-out, peak-normalised to ≈ −2 dB |
| `loot_gem.ogg` | 0.53 s | "80 CC0 RPG SFX" (`item_gem_04.ogg`) | rubberduck | https://opengameart.org/content/80-cc0-rpg-sfx | CC0 1.0 | Trimmed 0.06–0.59 s, fade-out, peak-normalised to ≈ −2 dB |
| `loot_potion.ogg` | 0.70 s | Mix of "80 CC0 RPG SFX" (`item_misc_02.ogg` bottle/item clink + `spell_01.ogg` heal shimmer) | rubberduck | https://opengameart.org/content/80-cc0-rpg-sfx | CC0 1.0 | Clink at −9 dB, shimmer layered at +70 ms, trimmed to 0.70 s, limiter, peak-normalised to ≈ −2 dB |
| `loot_drop.ogg` | 0.34 s | "100 CC0 SFX #2" (`sfx100v2_hit_01.ogg`, soft thud) | rubberduck | https://opengameart.org/content/100-cc0-sfx-2 | CC0 1.0 | Trimmed 0–0.34 s, fade-out, peak-normalised to ≈ −3 dB (kept soft) |

CC0 1.0 licence text: https://creativecommons.org/publicdomain/zero/1.0/

## Suggested trigger points / relative volume

- Fireball: `fireball_cast` on cast/launch (whoosh peaks ≈ 0.5 s in, so it
  reads as travel too); `fireball_impact` on projectile hit, full volume.
- Frost Nova: `frost_nova` on cast (builds over ≈ 0.7 s to the burst);
  layer `frost_nova_shatter` at the burst moment or on enemy freeze/shatter,
  ≈ −4 dB under the main sound.
- Lightning: `lightning_strike` on the strike frame, full volume (crack lands
  ≈ 0.05–0.1 s in, biggest boom ≈ 0.5 s); optional `lightning_zap` layered
  ≈ −6 dB for electric sizzle, or alone for a smaller zap.
- Dash Slash: `dash_slash` at dash start (whoosh first, blade lands ≈ 0.1–0.25 s in).
- Loot: `loot_coin` / `loot_gem` / `loot_potion` on pickup at ≈ −4 to −6 dB
  relative to ability impacts; `loot_drop` when loot spawns/drops, quiet
  (≈ −8 dB), it's a soft thud, not a reward sting.
