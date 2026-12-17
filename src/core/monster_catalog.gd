class_name MonsterCatalog
extends RefCounted
## The looks of the monsters (story 021, design/monster-variety.md): which monsters a stage may
## show, which boss guards a zone, and the draw that picks the next look. Cosmetic only: nothing
## here touches HP, gold, damage, loot, the click zone or the save. Pure, no node: read, validated,
## and drawn with an injected die.
##
## Zones: a zone covers [code]zone_size[/code] stages, boss included (stages 1 to 10 are zone 0).
## Zone z offers the [code]window_size[/code] monsters z, z+1, z+2... of the list, modulo its
## length, so each monster appears in several zones in a row and no list is ever empty past the end.
## The boss of zone z is boss z modulo the boss list: the same boss after a failed fight.
##
## Invalid data never stops the game: each bad value takes its default and each bad entry is
## dropped, with one line per problem in [method problems] (and on the console through
## [method from_data]). A list left without any valid entry falls back to [constant DEFAULT_DATA].
##
## Usage:
## [codeblock]
## var catalog: MonsterCatalog = MonsterCatalog.from_data(DataLoader.load_json("res://assets/data/monster_appearances.json"))
## var look: MonsterCatalog.Look = catalog.pick(stage, false, current_look, rng.randf)
## [/codeblock]

## One look: what the screen shows of a monster. [member anchor] is the point of a replacing image,
## in its pixels, that sits on the center of the monster; [constant NO_ANCHOR] means the center of
## the image.
class Look:
	extends RefCounted
	var id: String = ""
	var name: String = ""
	var color: Color = Color.WHITE
	var is_boss: bool = false
	var anchor: Vector2 = NO_ANCHOR

	func _init(look_id: String, look_name: String, look_color: Color, boss: bool, look_anchor: Vector2) -> void:
		id = look_id
		name = look_name
		color = look_color
		is_boss = boss
		anchor = look_anchor


## The only [code]schema_version[/code] this code reads.
const SCHEMA_VERSION: int = 1
## The anchor of an entry that gives none: the center of its image.
const NO_ANCHOR: Vector2 = Vector2(-1.0, -1.0)
## An id is lowercase letters, figures and underscores: it names the image file.
const ID_PATTERN: String = "^[a-z0-9_]+$"
## Bounds of the scalar keys; a value outside them takes its default.
const MAX_ZONE_SIZE: int = 1000
const MAX_WINDOW_SIZE: int = 100
const MAX_MIN_SECONDS: float = 10.0
## Colour of an entry without a valid one.
const DEFAULT_COLOR: Color = Color(0.7, 0.7, 0.75)
## What the game shows when the file is missing or a list has no valid entry: one drawn monster
## pair and one boss, so that the rules (never twice in a row, a boss per zone) still hold.
const DEFAULT_DATA: Dictionary = {
	"zone_size": 10,
	"window_size": 3,
	"appearance_min_seconds": 0.6,
	"zone_tints": ["#6FA8DC"],
	"monsters": [
		{"id": "chat_rond", "name": "Boule de Poils", "color": "#5A9BD0"},
		{"id": "chat_trapu", "name": "Gros Matou", "color": "#E0823A"},
	],
	"bosses": [
		{"id": "boss_roi_matou", "name": "Roi Matou", "color": "#4A2A6B"},
	],
}

var _zone_size: int = 10
var _window_size: int = 3
var _min_seconds: float = 0.6
var _tints: PackedColorArray = PackedColorArray()
var _monsters: Array[Look] = []
var _bosses: Array[Look] = []
var _problems: PackedStringArray = PackedStringArray()


## Reads the parsed content of monster_appearances.json ([param data], whatever it holds) and prints
## each problem as a console warning, never as the error screen.
static func from_data(data: Variant) -> MonsterCatalog:
	var catalog: MonsterCatalog = parse(data)
	for problem: String in catalog.problems():
		push_warning("monster_appearances.json: " + problem)
	return catalog


## Same as [method from_data] without the console: the problems stay in [method problems].
static func parse(data: Variant) -> MonsterCatalog:
	var catalog: MonsterCatalog = MonsterCatalog.new()
	catalog._read(data)
	return catalog


## One line per value or entry that was replaced or dropped; empty for a valid file.
func problems() -> PackedStringArray:
	return _problems


## Stages per zone, boss included.
func zone_size() -> int:
	return _zone_size


## The shortest time between two changes of look, in seconds.
func appearance_min_seconds() -> float:
	return _min_seconds


## Every monster, in file order.
func monsters() -> Array[Look]:
	return _monsters


## Every boss, in file order.
func bosses() -> Array[Look]:
	return _bosses


## The zone of [param stage], from 0 (stages 1 to [method zone_size]).
@warning_ignore("integer_division")
func zone_of(stage: int) -> int:
	return maxi(stage - 1, 0) / _zone_size


## The monsters [param stage] may show: the window of its zone, without repeats when the window is
## longer than the list.
func monsters_for_stage(stage: int) -> Array[Look]:
	var zone: int = zone_of(stage)
	var looks: Array[Look] = []
	for k in mini(_window_size, _monsters.size()):
		looks.append(_monsters[(zone + k) % _monsters.size()])
	return looks


## The boss of the zone of [param stage]: always the same one for that zone.
func boss_for_stage(stage: int) -> Look:
	return _bosses[zone_of(stage) % _bosses.size()]


## The tint of the spotlight in the zone of [param stage]: the tints in turn.
func zone_tint(stage: int) -> Color:
	return _tints[zone_of(stage) % _tints.size()]


## The look of the next enemy of [param stage]. On a boss stage, the boss of the zone, with no die.
## Otherwise one of the zone's monsters other than [param current] (null at the start): a single
## candidate is taken without the die, two or more cost exactly one call to [param roll], a
## [Callable] returning a float in [0, 1), never a loop.
func pick(stage: int, is_boss: bool, current: Look, roll: Callable) -> Look:
	if is_boss:
		return boss_for_stage(stage)
	var candidates: Array[Look] = monsters_for_stage(stage)
	if candidates.size() > 1:
		candidates.erase(current)
	if candidates.size() == 1:
		return candidates[0]
	var index: int = floori(float(roll.call()) * float(candidates.size()))
	return candidates[clampi(index, 0, candidates.size() - 1)]


func _read(data: Variant) -> void:
	var values: Dictionary = {}
	if not data is Dictionary:
		_problems.append("missing or not a JSON object: built-in looks used")
	else:
		values = data
		var version: Variant = values.get("schema_version")
		if not _is_number(version) or float(version) != float(SCHEMA_VERSION):
			_problems.append("schema_version is not %d: built-in looks used" % SCHEMA_VERSION)
			values = {}
	_zone_size = _read_int(values, "zone_size", 1, MAX_ZONE_SIZE)
	_window_size = _read_int(values, "window_size", 1, MAX_WINDOW_SIZE)
	_min_seconds = _read_float(values, "appearance_min_seconds", 0.0, MAX_MIN_SECONDS)
	_tints = _read_tints(values)
	var ids: Dictionary = {}
	_monsters = _read_looks(values, "monsters", false, ids)
	_bosses = _read_looks(values, "bosses", true, ids)


func _read_int(values: Dictionary, key: String, low: int, high: int) -> int:
	var value: Variant = values.get(key)
	if _is_number(value) and float(value) == floorf(float(value)) and float(value) >= low and float(value) <= high:
		return int(value)
	if not values.is_empty():
		_problems.append("%s must be a whole number from %d to %d: %s used" % [key, low, high, DEFAULT_DATA[key]])
	return int(DEFAULT_DATA[key])


func _read_float(values: Dictionary, key: String, low: float, high: float) -> float:
	var value: Variant = values.get(key)
	if _is_number(value) and is_finite(float(value)) and float(value) >= low and float(value) <= high:
		return float(value)
	if not values.is_empty():
		_problems.append("%s must be a number from %s to %s: %s used" % [key, low, high, DEFAULT_DATA[key]])
	return float(DEFAULT_DATA[key])


func _read_tints(values: Dictionary) -> PackedColorArray:
	var tints: PackedColorArray = PackedColorArray()
	var list: Variant = values.get("zone_tints")
	if list is Array:
		for hex: Variant in list:
			if hex is String and Color.html_is_valid(hex):
				tints.append(Color.html(hex))
			else:
				_problems.append("zone_tints: %s is not a colour, dropped" % [hex])
	if tints.is_empty():
		if not values.is_empty():
			_problems.append("zone_tints has no valid colour: built-in tint used")
		for hex: String in DEFAULT_DATA["zone_tints"]:
			tints.append(Color.html(hex))
	return tints


# The valid entries of the list [param key]; [param ids] collects the ids of the whole file, so that
# an id is unique across monsters and bosses.
func _read_looks(values: Dictionary, key: String, boss: bool, ids: Dictionary) -> Array[Look]:
	var looks: Array[Look] = []
	var list: Variant = values.get(key)
	if list is Array:
		var pattern: RegEx = RegEx.create_from_string(ID_PATTERN)
		for entry: Variant in list:
			var look: Look = _read_look(entry, boss, pattern, key)
			if look == null:
				continue
			if ids.has(look.id):
				_problems.append("%s: id %s already used, dropped" % [key, look.id])
				continue
			ids[look.id] = true
			looks.append(look)
	if looks.is_empty():
		if not values.is_empty():
			_problems.append("%s has no valid entry: built-in looks used" % key)
		# Never skipped: a list left empty would leave the game without a boss (modulo by zero). An id
		# already taken by the other list gets a suffix (its picture slot changes with it).
		for entry: Dictionary in DEFAULT_DATA[key]:
			var look: Look = _read_look(entry, boss, RegEx.create_from_string(ID_PATTERN), key)
			while ids.has(look.id):
				look.id += "_2"
			ids[look.id] = true
			looks.append(look)
	return looks


func _read_look(entry: Variant, boss: bool, pattern: RegEx, key: String) -> Look:
	if not entry is Dictionary:
		_problems.append("%s: an entry is not an object, dropped" % key)
		return null
	var data: Dictionary = entry
	var id: Variant = data.get("id")
	if not id is String or pattern.search(id) == null:
		_problems.append("%s: id %s is not lowercase letters, figures and _, dropped" % [key, id])
		return null
	var name: Variant = data.get("name")
	if not name is String or (name as String).strip_edges().is_empty():
		_problems.append("%s: %s has no name, dropped" % [key, id])
		return null
	var color: Color = DEFAULT_COLOR
	var hex: Variant = data.get("color")
	if hex is String and Color.html_is_valid(hex):
		color = Color.html(hex)
	else:
		_problems.append("%s: %s has no valid colour, grey used" % [key, id])
	var anchor: Vector2 = NO_ANCHOR
	if data.has("anchor"):
		var point: Variant = data.get("anchor")
		if point is Array and (point as Array).size() == 2 and _is_number(point[0]) and _is_number(point[1]) \
				and float(point[0]) >= 0.0 and float(point[1]) >= 0.0:
			anchor = Vector2(float(point[0]), float(point[1]))
		else:
			_problems.append("%s: %s anchor must be [x, y] in pixels, center used" % [key, id])
	return Look.new(id, name, color, boss, anchor)


static func _is_number(value: Variant) -> bool:
	return value is int or value is float
