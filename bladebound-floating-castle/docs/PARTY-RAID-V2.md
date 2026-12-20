# Lane V2 — Party / Raid / Switch

Rules/state: `scripts/party_raid.gd` (pure, unit-tested).
Bodies/UI/aggro targeting: `scripts/main.gd` Lane V2 section.
Test: `tests/party_raid_test.gd` (+ `.tscn`), screenshots via `-- --shots=/tmp`.

## Party (leader + max 6 NPC companions)

- The six named town adventurers are recruitable, each with a role:
  - **Tank** — TankBhai (Shield Barbarian), SirLootalot (Knight):
    high threat multiplier, damage mitigation, taunt.
  - **DPS** — FenwickFox, MiraThorn, ShadowFox (rogues): fast, high damage.
  - **Healer** — HealzPls (Field Mage): heals the lowest-HP ally
    (leader included) at ≤68% HP, 3.2s cooldown, MP cost, ranged attacks.
- Recruit face-to-face: stand by an adventurer, **[E] Recruit**
  (prompt shows role; [U] still duels non-companions). Recruit range 15m.
  Party cap is enforced: 6 companions / 7 members total.
- **[F2]** party & raid panel: roster rows (role/class/HP/distance/blurb)
  with Recruit/Dismiss buttons, order + raid buttons, raid frames grid.
- Dismiss from the panel; the adventurer returns to town wandering.
- Companions cannot be duelled or friendly-fired; the haven ward covers them.
- Downed, not dead: at 0 HP a companion is DOWN for 18s (aggro cleared),
  then recovers at 50% HP in formation.
- Party (companions, order, raid state, counters) saves/loads with the game;
  on load companions re-form around the leader.

## Companion AI (`decide_ai` in party_raid.gd, bodies in main)

Priority: downed → retreat (non-tank ≤22% HP) → heal (healer) →
taunt (tank, monster on leader) → hold order → follow if >26m from
leader → attack → formation follow.

- **Follow**: shallow-V formation slots behind the leader (camera-facing),
  speed scales to catch up, teleport catch-up beyond 55m.
- **Attack**: leader's locked target first, else nearest monster near the
  party (24m leash on Follow order, 34m on Attack order).
- **Orders** (Shift+**[R]** cycles): Follow / Attack / Hold
  (hold = stay put, still heal/taunt).
- Companion kills are credited to the leader (party XP/loot); unrecruited
  adventurer kills keep the old anti-idle-XP rule.

## Switch — aggro swap ([R])

The SAO-style rotation mechanic:

1. Threat table per enemy: leader/companion damage and healing build
   threat (tank ×2.4, DPS ×1.0, healer ×0.55); threat decays slowly.
   Enemies melee whoever holds top threat — movement, flank/circle and
   the wind-up swing all retarget to the aggro holder, and the swing
   damages that companion instead of the leader.
2. Press **[R]** with a monster in reach (locked target preferred):
   the nearest ready companion dashes to the monster, strikes it, and
   takes its aggro outright (companion threat = leader threat ×1.6 + 30,
   tanks hold more), leader threat drops to 35%, leader regains stamina.
3. **Switch window** (4s): the enemy will not re-target the leader.
   Cooldowns: 5s global, 9s per companion — rotate companions to keep
   swapping. Hurt (≤22% HP) or downed companions cannot Switch.
4. Tanks also auto-taunt when a monster is on the leader (8s cooldown).

Honest limits: villain/boss *special abilities* still aim at the leader
(only melee aggro switches); remote multiplayer peers appear in party
frames but have no threat/AI; raid squads B–H are simulated frame data,
not physical bodies in the world.

## Raid frames (8 parties, A–H)

- **[F4]** forms/disbands the raid. Party A = your live party;
  B–H are seven named NPC squads of 6 (Emberfall Regulars, Thornwall
  Company, Riverlight Guild, Ashen Vow, Copper Kettle Crew, Night
  Cartographers, Last Lantern) with leader/role/level per member.
- Full raid = 8 parties, up to 49 climbers (7 + 7×6).
- Frame data per member: name, role glyph/colour, level, HP%, MP%,
  downed, leader, aggro. NPC squad HP/MP simulates in combat
  (tanks dip lowest, healers pull it back, floor 30%) and mends out
  of combat.
- HUD: compact party frames (top-left, role colours, HP/MP bars,
  ◉ AGGRO / DOWN markers, Switch cooldown in the title) plus a raid
  strip (per-party alive count + average HP). Full 8-column raid
  frames live in the [F2] panel and refresh while it is open.

## Keys

| Key | Action |
|---|---|
| E (near adventurer) | Recruit / party panel if already companion |
| R | Switch (aggro swap) |
| Shift+R | Cycle party order Follow → Attack → Hold |
| F2 | Party & raid panel (recruit/dismiss, raid frames) |
| F4 | Form / disband raid |
| U | Duel nearest non-companion adventurer (unchanged) |
