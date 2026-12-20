# Lane U2 — Cursors, havens, duels, crime, wardens

Original Bladebound law system. Rules/state: `scripts/pvp_duels.gd`;
world/UI/AI hooks: the "Lane U2" block in `scripts/main.gd`.

## Colour cursors (◆ diamond over every head + HUD chip)
- **Green** — law-abiding (player, adventurers, villagers, wardens).
- **Yellow** — caution: a duel is challenged/counting/fought, or a haven
  ward just stopped your swing. Not a crime; expires in 6 s.
- **Orange** — criminal: struck a green cursor outside a duel in the
  wilds. 90 s timer, 120-gold fine.
- **Red** — killer: killed a green cursor, or struck again while orange.
  300 s timer, 450-gold fine.
- Striking an orange/red cursor is lawful (bounty justice).
- Restore green: wait out the timer, pay the fine in the law panel
  **[L]**, or surrender / be arrested and serve 20 s in the lockup.
  The record (crime, timer, fine, offences, duel W-L) saves/loads.

## Safe havens
Emberfall Town (existing safe ring, r34) and every other village/palace
(r30). Entering/leaving shows a banner; the HUD chip always shows
haven vs wilds. **No HP can be lost in a haven** — enemy hits and
unsanctioned swings are warded (yellow caution, no crime). The one
exception is a consented duel, and even that clamps at 1 HP in a haven.

## Duels vs NPC adventurers — [U] or [E] near one
Panel picks the mode; both diamonds turn yellow; **3-2-1 countdown**
(hits before FIGHT don't count, rival holds position), then the rival
fights back with real melee. Straying >26 m from the challenge ground
voids the duel. Sword and bow count; spells only target monsters.
- **First-Strike** — first clean hit wins (25 gold).
- **Half-Loss** — first to drop the other to half HP wins (50 gold);
  HP clamps at half, nobody dies.
- **Full-Loss** — to the end (100 gold); 1 HP stop inside a haven,
  death is real in the wilds (consented, so no cursor stain).

## Crime, wardens, lockup
Adventurers/villagers/wardens have HP, names and cursors; townsfolk
flee an orange/red cursor. Two named town wardens (Halloway, Brisk)
patrol Emberfall; palace guards are registered too. Wardens hunt a
criminal within 48 m: in a haven (or if you're under 35 HP) they arrest
you into the **Emberfall Lockup** (barred cell east of the plaza,
confinement clamped, release outside the bars, cursor green); in the
wilds they fight you with real hits. Killed NPCs respawn at home after
60 s, green and whole.

## Tests / screenshots
`tests/pvp_duels_test.tscn` — pure rules + live main integration
(haven ward, all three duel modes, countdown gate, orange→red, fine,
timer restore, warden hit/arrest, jail release, law panel) and JPG
shots (`bladebound-u2-*.jpg` in `~/workspace/your_files/`).
