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
## targeting:       "damage" (expected damage), "kill" (strongly prefer likely kills),
##                  "weakest" (lowest current HP)
## priority:        unit names that get a targeting bonus
## spare:           unit names it never starts a fight with (it still counters; berserk
##                  ignores it): the Royal Guard won't strike the princess
## caution:         weight on expected counter damage (0 = reckless)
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
	"targeting": "damage",
	"priority": [],
	"spare": [],
	"caution": 0.5,
	"retreat_below": 0.0,
	"retreat_until": 1.0,
	"retreat_to": "healer_or_tile",
	"retreat_attacks": false,
	"loot": false,
	"breaks": true,
	"breach": false,
	"talk": false,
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
