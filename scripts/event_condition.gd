class_name EventCondition
extends RefCounted
## Conditions for events: headers' "if"/"unless" and (later) @if. A small fixed
## grammar, parsed and checked up front (docs/events.md, "Conditions"):
##
##   bridge_held                     a flag is set (not false, 0 or "")
##   alarm >= 3                      a flag's value: ==, !=, <, <=, >, >= ("<" and the
##   ending == "spared"              like only for numbers); values are numbers,
##   campaign.sasori_hired           "strings", true or false. "campaign." flags are
##                                   the campaign's, kept across chapters
##   gold >= 3000, turn > 5          the army's funds, the turn
##   choice == "Yes"                 the last @choice answer in this scene
##   alive Klaus                     the unit is on the map
##   dead Klaus                      it fell, on this map or an earlier chapter
##   in_army Sasori                  it's in the campaign army (or joined on this map)
##   deployed Wade                   it's on the map on the player's side, not a guest
##   resting Klaus                   it sits out chapters (Campaign.resting), with this
##                                   chapter's @rest and @unrest
##   side Landbert == player         the side of a unit on the map (== or !=)
##   not, and, or, ( )               in that order of precedence
##
## Unit names can have spaces ("alive Bandit King"), or be quoted. A flag that was
## never set compares as the empty value of the other side's type (false, 0, ""), so
## "alarm < 2" holds before any alarm.

const UNIT_TESTS: Array[String] = ["alive", "dead", "in_army", "deployed", "resting"]
const ORDERED: Array[String] = ["<", "<=", ">", ">="]
const OPS: Array[String] = ["==", "!=", "<", "<=", ">", ">="]
## Words a flag can't be called.
const RESERVED: Array[String] = ["and", "or", "not", "true", "false", "gold", "turn", "choice", "side",
	"alive", "dead", "in_army", "deployed", "resting"]

## Parsed conditions by text (talk markers ask often).
static var _cache := {}


## {"ast": ..., "error": ""}; the error says what's wrong when the text doesn't parse.
static func parse(text: String) -> Dictionary:
	if _cache.has(text):
		return _cache[text]
	var p := _Parser.new(text)
	var ast = p.parse()
	var result := {"ast": ast, "error": p.error}
	_cache[text] = result
	return result


## Whether `text` holds for the map `events` run (BattleEvents). False if it doesn't parse.
static func holds(text: String, events: BattleEvents) -> bool:
	var parsed := parse(text)
	if parsed.error != "":
		push_error("event condition \"%s\": %s" % [text, parsed.error])
		return false
	return _eval(parsed.ast, events)


static func _eval(ast: Array, ev: BattleEvents) -> bool:
	match ast[0]:
		"or":
			return _eval(ast[1], ev) or _eval(ast[2], ev)
		"and":
			return _eval(ast[1], ev) and _eval(ast[2], ev)
		"not":
			return not _eval(ast[1], ev)
		"flag":
			var value = ev.flag_value(ast[1])
			return truthy(value) if ast[2] == "" else compare(value, ast[2], ast[3])
		"gold":
			return compare(ev.battle.gold, ast[1], ast[2])
		"turn":
			return compare(ev.battle.turn, ast[1], ast[2])
		"choice":
			return compare(ev.choice, ast[1], ast[2])
		"alive":
			var u := ev.find_unit(ast[1])
			return u != null and u.hp > 0
		"dead":
			if ev.battle.fallen_names.has(ast[1]):
				return true
			return Campaign.active and Campaign.fallen.any(func(f): return f.unit.unit_name == ast[1])
		"in_army":
			if Campaign.active and not Campaign.army_unit(ast[1]).is_empty():
				return true
			var u := ev.find_unit(ast[1])
			return u != null and u.team == Unit.Team.PLAYER and not u.guest
		"deployed":
			var u := ev.find_unit(ast[1])
			return u != null and u.team == Unit.Team.PLAYER and not u.guest
		"resting":
			if ev.rest_changes.has(ast[1]):
				return ev.rest_changes[ast[1]] != 0
			return Campaign.active and Campaign.resting.has(ast[1])
		"side":
			var u := ev.find_unit(ast[1])
			return u != null and (u.team == ast[3]) == (ast[2] == "==")
	return false


## Whether a parsed condition tests nothing but flags (with not, and, or).
static func only_flags(ast: Array) -> bool:
	match ast[0]:
		"or", "and":
			return only_flags(ast[1]) and only_flags(ast[2])
		"not":
			return only_flags(ast[1])
		"flag":
			return true
	return false


## False, 0, "" and null (never set) are false; everything else is true.
static func truthy(value) -> bool:
	return not (value == null or (value is bool and not value) or (value is int and value == 0)
		or (value is String and value == ""))


## `value` (null: a flag never set) against `other` with `op`. Different types are
## never equal, and ordered ops only compare numbers.
static func compare(value, op: String, other) -> bool:
	if value == null:
		value = false if other is bool else (0 if other is int else "")
	if typeof(value) != typeof(other):
		return op == "!="
	match op:
		"==": return value == other
		"!=": return value != other
	if not value is int:
		return false
	match op:
		"<": return value < other
		"<=": return value <= other
		">": return value > other
		">=": return value >= other
	return false


## Parses a value written in an event: a number, "a string", true or false. Null if
## it's none of those.
static func value_of(token: String) -> Variant:
	if token.is_valid_int():
		return token.to_int()
	if token == "true" or token == "false":
		return token == "true"
	if token.length() >= 2 and token.begins_with("\"") and token.ends_with("\""):
		return token.substr(1, token.length() - 2).replace("\\\"", "\"")
	return null


## A flag name as written: a word, or "campaign." and a word. Not a reserved word.
static func is_flag_name(text: String) -> bool:
	return RegEx.create_from_string("^(campaign\\.)?[A-Za-z_]\\w*$").search(text) != null \
		and not RESERVED.has(text)


class _Parser:
	var tokens: Array[String] = []
	var i := 0
	var error := ""

	func _init(text: String) -> void:
		var re := RegEx.create_from_string("\\s*(\"(?:[^\"\\\\]|\\\\.)*\"|==|!=|<=|>=|<|>|\\(|\\)|-?\\d+|[A-Za-z_][\\w.]*)")
		var at := 0
		while at < text.length():
			var m := re.search(text, at)
			if m == null or m.get_start() != at:
				if text.substr(at).strip_edges() != "":
					error = "can't read \"%s\"" % text.substr(at).strip_edges()
				break
			tokens.append(m.get_string(1))
			at = m.get_end()

	func parse() -> Variant:
		if error != "":
			return null
		if tokens.is_empty():
			error = "empty condition"
			return null
		var ast = _or()
		if error == "" and i < tokens.size():
			error = "unexpected \"%s\"" % tokens[i]
		return ast if error == "" else null

	func _peek() -> String:
		return tokens[i] if i < tokens.size() else ""

	func _next() -> String:
		i += 1
		return tokens[i - 1] if i - 1 < tokens.size() else ""

	func _or() -> Variant:
		var left = _and()
		while error == "" and _peek() == "or":
			_next()
			left = ["or", left, _and()]
		return left

	func _and() -> Variant:
		var left = _not()
		while error == "" and _peek() == "and":
			_next()
			left = ["and", left, _not()]
		return left

	func _not() -> Variant:
		if _peek() == "not":
			_next()
			return ["not", _not()]
		return _atom()

	func _atom() -> Variant:
		var t := _next()
		if t == "(":
			var inner = _or()
			if error == "" and _next() != ")":
				error = "missing \")\""
			return inner
		if UNIT_TESTS.has(t):
			return [t, _unit_name(t)]
		if t == "side":
			var who := _unit_name(t)
			var op := _next()
			var side := Factions.from_key(_next())
			if error == "" and (op not in ["==", "!="] or side < 0):
				error = "\"side\" needs \"side <unit> == <side>\" (sides: %s)" % ", ".join(Factions.KEYS.values())
			return ["side", who, op, side]
		if t in ["gold", "turn"]:
			var op := _next()
			var n := _next()
			if error == "" and (not OPS.has(op) or not n.is_valid_int()):
				error = "\"%s\" needs a comparison with a number, like \"%s >= 3\"" % [t, t]
			return [t, op, n.to_int()]
		if t == "choice":
			return _comparison(["choice"], t)
		if EventCondition.is_flag_name(t):
			if OPS.has(_peek()):
				return _comparison(["flag", t], t)
			return ["flag", t, "", null]
		error = "expected a flag or a test, got \"%s\"" % t if t != "" else "the condition ends too soon"
		return null

	## `head` plus [op, value].
	func _comparison(head: Array, what: String) -> Array:
		var op := _next()
		var value = EventCondition.value_of(_next())
		if error == "" and (not OPS.has(op) or value == null):
			error = "\"%s\" needs a comparison with a value (a number, \"text\", true or false)" % what
		elif error == "" and ORDERED.has(op) and not value is int:
			error = "\"%s\" only compares numbers" % op
		return head + [op, value]

	## A unit name after `test`: quoted, or the words up to "and", "or", ")", an
	## operator or the end.
	func _unit_name(test: String) -> String:
		if _peek().begins_with("\""):
			return EventCondition.value_of(_next())
		var words: Array[String] = []
		while i < tokens.size() and not _peek() in ["and", "or", ")"] and not OPS.has(_peek()):
			words.append(_next())
		if words.is_empty() and error == "":
			error = "\"%s\" needs a unit name" % test
		return " ".join(words)
