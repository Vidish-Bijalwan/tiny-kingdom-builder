# Story depth — Lane T2 (night round 4)

`scripts/story.gd` (BBStory) + targeted hooks in `scripts/quests.gd` and
`scripts/main.gd`. No new save format breakage: story state rides in the
existing save dict under `"story"`; old saves load with neutral standing
and any already-turned-in villain chapters queue their choice as pending.

## What shipped

- **Branching choices + flags** — one hard choice after each villain
  chapter (mq03 Ghorza's camp, mq05 Thistledown, mq07 Cindermaw's heart,
  mq09 whispering blade, mq10 climber's oath). 3 options each (2 at the
  gate): set story flags, move faction standing, pay gold/XP/items, and
  two options per choice unlock a branch side quest
  (`sq_branch_*`, 8 total, `requires_flag` in quests.gd). Choices are
  made once, recorded, and deferrable ("Decide later" → pending until
  next talk with that NPC; prompt + tracker surface it).
- **Faction reputation** — Ledger Circle (Emberfall + bounty board),
  Harvest Union (Wheatmere/Millbrook), Pine Wardens (Pinehollow),
  Aurelion Guard. Rep −100..100, tiers Hostile→Champion. Effects in
  force: quest-gold standing bonus from that faction's givers
  (−20%..+20%), deeper rumours at Known (≥20), waking forgiveness at
  Trusted (≥50), rival spillover (−3 when you gain ≥10 with their
  rival). Main-quest and branch-quest turn-ins pay faction standing.
  `[Y]` Standing & Story screen: bars, perks, choices written/pending.
- **NPC schedules day/night** — Maren/Odda/Sella/Bram/Yseult now have
  bodies + nameplates and walk home → work → plaza midday → work →
  plaza dusk → home → sleep. Quest markers, tracker distance and the
  [E] prompt follow the live NPC; tracker notes "asleep until dawn".
  Sleeping givers can be woken (−3 standing unless Trusted+).
  Generic villagers get village roles (farmer/woodcutter/miller/
  guard/townsfolk) with the same rhythm; asleep = indoors/hidden.
- **Dialogue trees data + UI** — per-NPC trees (greeting variants by
  first-meet/night/faction/choice flags, village, faction, rumours +
  gated deep rumour, schedule line). Quest accept/turn-in/talk is
  injected as the first root choice; named NPCs are talkable with no
  quest business (never burying door/vendor prompts). Parchment panel,
  typewriter text, [1–6]/click choices, [E] full text, [Esc] leave,
  tree paused while open. Bounty board keeps instant interaction.
- **Main-chain polish** — chapter cards (title/subtitle/recap) for
  mq01–mq10 in chat + dialogue on accept; quest log shows chapter,
  branch-consequence tag and faction rewards.

## Tests

- `tests/story_test.tscn` — 140 checks incl. screenshots
  (`-- --shots` under xvfb): dialogue, branch choice, standing screen
  → `~/workspace/your_files/bladebound-t2-*.jpg`.
- `tests/content_pack_test.tscn` counts updated (55 quests: 10 main /
  30 side incl. 8 branch / 15 bounty), 66/66.
- main.gd parse-verified in an isolated copy (see lane report re:
  sibling lane's mid-edit file).
