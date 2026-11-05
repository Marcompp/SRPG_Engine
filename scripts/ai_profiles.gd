class_name AIProfiles
extends RefCounted
## Enemy behavior settings. A roster entry's "ai" dictionary is resolved as
## DEFAULTS <- PRESETS[ai.preset] <- the entry's own keys, so a unit can name a
## preset, tweak one, or spell out raw settings.
##
## move:            "charge"   - head for the nearest player it can get to (by path), attack whatever scores best
##                  "in_range" - move only to attack something reachable this turn, else stay
##                  "hold"     - never move; attack only from its own tile
##                  "guard"    - stay within guard_radius of its starting tile; drift back when idle
##                  "goto"     - head for `destination`
##                  "follow"   - head for the unit named `target` (default: the player's
##                               Lord). Moves even when its side has no foes (yellow
##                               neutrals), so with attack false it's a pure pursuer
##                               (see the "pursuer" preset, and Objectives "caught_by")
## attack:          false = never starts a fight (it still counters)
## wake:            while asleep the unit uses `move`; the first condition met wakes it for
##                  good and it switches to `awake_move`. Conditions (any subset):
##                  radius (player within N tiles), in_threat (player inside its attack reach),
##                  turn (enemy phase >= N), attacked (a player targeted it),
##                  group (anyone sharing this group name woke up)
## wake_delay:      own phases a woken unit spends waking up before it acts (it doesn't
##                  move or catch anyone meanwhile); 0 = it acts the phase it wakes
## Targeting (EnemyAI._attack_score): each attack lands in a tier, from best to worst
## safe kill, priority, safe hit, risky kill, other; tiers are `tier_gap` points
## apart, and weighted factors (each scaled 0-1) are added on top, so an attack
## strong on every factor can beat one a tier up.
## tier_gap:        points between tiers
## cheap_counter:   counters adding up to at most this fraction of its current HP
##                  still count as "safe" (a staff user's 1-2 damage)
## priority:        unit names to hunt: their own tier, and full `w_target`
## priority_tier:   false = priority only counts as a factor (a tie-breaker)
## spare:           unit names it never starts a fight with (it still counters; berserk
##                  ignores it): the Royal Guard won't strike the princess
## lord_weight:     share of `w_target` for units whose death loses the map (Lords,
##                  the objective's "protect" units)
## w_damage:        damage dealt over the round, as a share of the target's HP
## w_taken:         penalty: counter damage taken, as a share of its own HP (0 = reckless)
## w_target:        who the target is (priority 1, game-over units `lord_weight`)
## w_hit:           its hit chance
## w_tile:          the tile it attacks from (a Fort's DEF and Avo count fully)
## w_mp:            penalty per MP a spell costs
## avoid_lethal:    true = only picks an attack whose counter would kill it when it
##                  has no other
## retreat_below:   HP fraction that starts a retreat (0 = never)
## retreat_until:   HP fraction at which it returns to normal
## retreat_to:      "healer_or_tile", "healer", "tile" (healing terrain) or "away" (from players)
## retreat_attacks: whether it still attacks while retreating
## talk:            walks up to a unit it has a Talk event with (either named first) and
##                  starts it, when it can get next to them this turn (Sir Hollow)
## loot:            heads for the nearest intact village or chest, or closed door it can
##                  open; burns the village, takes the chest's item or opens the door when
##                  it gets there (then `move` as usual)
## breaks:          when moving, opens doors (if it can open chests) and breaks
##                  breakable tiles that block a shorter way to its goal
## temporary:       skills it gets for the chapter (Unit.temporary_skills), for quirks
##                  the player should see as skills rather than AI: the turret's
##                  Stationed, the boss's Anchored. A roster's own "temporary" adds to
##                  these; its "ai" can set [] to drop a preset's. Recruited, it loses them
##                  (BattleEvents.recruit).
## breach:          a wall breaker: when it has no one to attack, heads for the nearest
##                  breakable tile it can break (not a door) and breaks it, opening new
##                  ways in for the rest (then `move` as usual once none are left)

const DEFAULTS := {
	"move": "charge",
	"guard_radius": 3,
	"destination": Vector2i(-1, -1),
	"target": "",
	"attack": true,
	"wake": {},
	"awake_move": "charge",
	"wake_delay": 0,
	"tier_gap": 60.0,
	"cheap_counter": 0.1,
	"priority": [],
	"priority_tier": true,
	"spare": [],
	"lord_weight": 0.6,
	"w_damage": 50.0,
	"w_taken": 40.0,
	"w_target": 30.0,
	"w_hit": 10.0,
	"w_tile": 10.0,
	"w_mp": 1.0,
	"avoid_lethal": false,
	"retreat_below": 0.0,
	"retreat_until": 1.0,
	"retreat_to": "healer_or_tile",
	"retreat_attacks": false,
	"loot": false,
	"breaks": true,
	"breach": false,
	"talk": false,
	"temporary": [],
}

## Classic Fire Emblem enemy archetypes.
static var PRESETS := GameData.entries("ai_presets")


static func resolve(ai: Dictionary) -> Dictionary:
	var result: Dictionary = DEFAULTS.duplicate(true)
	if ai.has("preset"):
		result.merge(PRESETS[ai.preset].duplicate(true), true)
	for key in ai:
		if key != "preset":
			result[key] = ai[key]
	return result
