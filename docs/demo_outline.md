# Demo campaign: The Princess Is Out (outline)

Working outline for the 10-chapter proof of concept (all ten chapters built 2026-10-26, none playtested by hand yet). Agreed as a starting point
("fine for now"): expect it to change once chapters are built and played. Goals: a
small, lighthearted, self-contained story; every chapter built around one strong
gameplay concept, preferring mechanics the engine already has.

## Premise

Princess Rosalind has never left the palace gardens, and her coming-of-age ceremony is
ten days away. Before a lifetime of opening bridges, she wants to see the sea. She goes
over the wall one night in a "commoner" disguise that fools nobody, and lands in front
of the **Copper Kettle Company**: a small, broke mercenary band that came to collect a
payment and was turned away. She hires them to take her to the coast, promising a
reward she can't pay yet.

**Captain Amaryllis Thorne** of the Royal Guard is sent to bring her back: competent,
tireless, and always one chapter behind. Running gag: chapters end with the Guard
arriving on an empty battlefield and finding a clue. The finale pays it off: the Guard
finally arrives in time, and helps.

**The real troublemaker:** Prince Fabian, her pompous suitor from the neighbouring
kingdom, who wants to win her hand by "rescuing" her. He hires bandits to stage a
kidnapping and frames the mercenaries for it.

## The Royal Guard (recurring mechanic)

On some maps the Guard arrives as reinforcements on a set turn: yellow, never
attacking, heading straight for Rosalind. If a guard ends its move next to her, she's
**caught** and the chapter must be retried. Block them, Shove them aside, or just
finish first; winning in time plays the arrived-too-late scene. The arrival turn is set
per chapter. Used in chapters 2, 4, 7 and 9, so it doesn't get stale (chapter 3 dropped it:
its yellow crowd would count as catchers).

## Cast

| Character | Class | Notes |
|---|---|---|
| Rosalind ("Rose, a commoner") | Lord, Mage | Learned her magic from books. Low stats, high growths, endless enthusiasm |
| Captain Doran Vey | Swordsman | Leads the company. Tired, broke, secretly kind |
| Bex | Axeman | Loud. Thinks everything is a great adventure |
| Fennick | Rogue | Knew she was the princess at once; hasn't said so, because it's funnier |
| Mags | Monk | Medic and cook. Mothers everyone |
| Juniper | Archer | Quiet; the company's best shot |
| Sir Hollow | Guard (Ghost) | Ch 5. A manor ghost, lonely for 200 years |
| Wren | Footman | Ch 6. Defects from the rival company, the Iron Gulls |
| Sir Plinth | Gladiator (Stoneborn), joins promoted | Ch 7. A gladiator statue from the palace gardens that came alive and followed her on foot |
| Moth | Occultist (Fairy) | Ch 8. A bored swamp fairy: Sleep, Silence and Berserk |

Rosalind gets a pegasus in chapter 7.

The casters each learn a spell by level: Rosalind Firestorm (Lv 5), Mags Restore (Lv 5),
Moth Bind (Lv 6: she joins at 5). Two spellbooks: Earth Spike (a chest in the manor's
north-east room, ch 5) and Stone (the north-west village, ch 6).

## Chapters

| # | Chapter | Gameplay concept | Story beat | Joins |
|---|---|---|---|---|
| 1 | Over the Wall (built) | **Sneaking out.** Escape: Rosalind to the gate. Palace guards doze at their posts (sleeper AI with a wake radius); waking them closes routes. The enemies are burglars who broke in the same night | She climbs out and meets the company, who are robbing the kitchen of what they were owed | Rosalind, Doran, Bex, Fennick, Mags |
| 2 | Honest Work (built) | **First job, with the Guard clock.** Rout bandits from a farmstead before the Guard arrives on turn 8. Teaches the caught rule | Rosalind insists on helping, badly. The Guard finds a grateful farmer | Juniper |
| 3 | Market Day (built) | **Cut him off.** A market town full of neutral townsfolk, who let the thieves slip past but block the company; a thief steals her tiara and runs for the gate (objective `getaway`: lose if he reaches it). Shop on the prep screen and a stall on the map. No Guard clock (the crowd is yellow); Thorne has a cameo in the ending | Her first shopping; she doesn't understand money | – |
| 4 | The Ferry (built) | **Ships.** Ferry the army across the Wend (Board, Unload) while river pirates raid; Rosalind escapes by the east road. Two ferries, crewed by guests Old Moss and Tilly (two passengers each, must stay afloat). The Guard arrives behind the company, on the near bank, on turn 7 | The Guard watches the ferry leave | – |
| 5 | The Haunted Manor (built) | **Dungeon crawl.** A paid job: evict the "ghosts". Doors, keys, Lockpick, cracked walls, chests; the real ghosts are yellow and harmless (nobody can attack them), the burglars faking the haunting aren't. Sir Hollow (Ghost Guard) drifts after Rosalind through the walls until she talks to him. Seize the study from Lady Veil (Phantom) | The company finally gets paid | Sir Hollow |
| 6 | The Tourney (built) | **Three-way fight.** Millbrook's tourney: the company, the rival Iron Gulls (purple) and bandits who crashed it (red) all fight each other; defeat Black Rook in the royal box. Rosalind talks Wren over; Doran can talk Marsh into a truce. Thorne enters on turn 3 as a masked knight (a slow yellow pursuer: caught if she gets next to Rosalind) | Thorne almost catches her and loses on a technicality | Wren |
| 7 | Wings (built) | **Mounts.** Brightwater Ranch gives Rosalind Clover, a pegasus (chapter `mounts`: she rides it as a Flier, keeping her spells; a Javelin from the rancher) and sells steeds (a map ranch; the prep screen's Ranch opens here and stays), then the Greywall Pass: turret archers on the heights (bows are effective against her), harpies in the peaks, Captain Crag (Huntsman) on the gatehouse to seize. Flying lets her cross the mountains. Sir Plinth walks up the road on turn 2 (green) and joins when she talks to him; the Guard arrives at the ranch on turn 7 | She flies for the first time and refuses to land | Sir Plinth |
| 8 | The Wandering Lights (built) | **Status effects.** The Fenmire by night: Moth (purple, at odds with everyone) casts Sleep, Silence and Berserk at whoever is nearest, bandits included. She silences Rosalind at the start, so Rosalind fights with her weapon (the Javelin, on Clover) until Moth joins and lifts it. Mire Rats (Lizal spearmen swimming the pools, archers, brutes on the boardwalk); defeat Gristle on the island fort (one bridge in, or fly) | The fairy was only bored | Moth |
| 9 | The Kidnapping (built) | **Split army.** Fabian's staged kidnapping: Rosalind wakes in a cell of an old fort with two of the company (the first deploy cells; Check Map swaps who), the rest outside the walls, led by Doran (locked to the outside group). Break the cell door or its cracked wall, break in through the gate or the east wall, and defeat Slye in the keep; a Hexer casts Sleep. The Guard arrives behind the company on turn 8 | Fabian frames the company; the Guard now thinks they're the kidnappers | – |
| 10 | The Sea (built) | **Turn the Guard.** Saltmere's harbour festival: the Guard (purple, on time at last) attacks the company but never strikes Rosalind (AI `spare`), and Fabian's hirelings attack everyone. Rosalind reaches Thorne and talks her over (the Guard stands down and turns on the hirelings), then they defeat Fabian on the pier fort. Thorne must not fall | The Guard arrives on time, at last. She sees the sea | – |

Arcs: 1-4 the escape and the road, 5-8 odd jobs and growing up, 9-10 the frame-up and
the reckoning.

## Engine work it needs

- **The Guard: built.** Objective `"caught_by": "neutral"` (losing if a unit of that
  side is ever next to the Lord; a carried Lord is safe; the danger zone shows the catch
  zone), the `pursuer` AI preset (`move: "follow"`, no attacks), and `protect` now
  meaning "falls" so the Guard can be protected before it arrives. The Guard arrives by
  `@spawn` with `event_units` (team "neutral"). Test map: Royal Pursuit.
- **Ch 1: built.** A `wake` event trigger; sleepers' wake radius counts any unit not
  friendly to their side (so neutral watchmen notice the player); a sleeping catcher
  catches nobody, and the danger zone shows its wake radius instead. A woken watchman
  spends that phase waking up (AI `wake_delay`, 1 on pursuers): no move, no catch.
- **Ch 4: built.** Guest units (a chapter's `guests`: player-controlled for that map
  only, never join the army, their deaths aren't the army's), crewing the ferries.
- **Ch 7: built.** A chapter's `mounts` join the stable, optionally under a rider and as
  a given class (Rosalind on her pegasus as a Flier).
- **Ch 8: built.** The enemy AI casts status spells: each status has an `ai_value`
  (docs/status_effects.md), so it silences casters and sleeps the awake.
- **Ch 9: no engine work.** Deploy cells can be anywhere, so two groups are just two
  clusters of cells (the Lord and the next in order take the first ones).

- **Ch 10: built.** AI `spare`: unit names a unit never starts a fight with (the Guard
  and the princess).

Everything else exists: escape, defend a tile, sleeper AI, thieves, shops, ships,
doors and chests, three factions, talking units over, mounts and the pegasus rider
rule, statuses, reinforcements.

## Open questions

- **Rosalind's class:** Mage (book-learned, so the Lord plays unlike a sword Lord), or a
  classic rapier Swordsman? Default: Mage.
- **Ending:** she goes home on her own terms (company on retainer), or stays with the
  company with the King's grudging blessing? Built with the default: goes home, with
  the company on retainer.
- **Permadeath:** decided 2026-10-26: the demo uses the `wounded` rule (a fallen unit
  sits out the next chapter).
- **The current 5-chapter campaign:** kept. The demo becomes a second campaign
  (`data/campaigns/`), and the Border March stays as the test suite's campaign.
