class_name MonsterSequence
extends RefCounted
## Which look the screen shows from one enemy to the next (story 021, design/monster-variety.md,
## "Cadence"): the look and the name change at most once every
## [method MonsterCatalog.appearance_min_seconds], with or without the "Effets visuels" setting, so
## that fast kills never make the monster blink. Under that floor the next enemy keeps the look on
## screen ([method next] returns null). Three changes never wait: a boss comes in, a boss goes out,
## and a look that the new zone does not offer leaves. Cosmetic only: it reads the stage and
## whether a boss is fought, and changes nothing.
##
## The die and the clock are injected: [param roll] returns a float in [0, 1) (its own generator,
## never the one of the loot or of the critical hits), [param clock] returns seconds.
##
## Usage:
## [codeblock]
## var sequence: MonsterSequence = MonsterSequence.new(catalog, look_rng.randf, func() -> float: return Time.get_ticks_msec() / 1000.0)
## var look: MonsterCatalog.Look = sequence.next(stage, floors.is_boss_fight()) # null: keep the current look
## [/codeblock]

var _catalog: MonsterCatalog
var _roll: Callable
var _clock: Callable
var _current: MonsterCatalog.Look = null
var _changed_at: float = 0.0


func _init(catalog: MonsterCatalog, roll: Callable, clock: Callable) -> void:
	_catalog = catalog
	_roll = roll
	_clock = clock


## The look on screen; null before the first [method next].
func current() -> MonsterCatalog.Look:
	return _current


## The look of the next enemy of [param stage], or null when the screen keeps the one it shows.
func next(stage: int, is_boss: bool) -> MonsterCatalog.Look:
	var now: float = float(_clock.call())
	if _current != null and not _must_change(stage, is_boss) \
			and now - _changed_at < _catalog.appearance_min_seconds():
		return null
	var look: MonsterCatalog.Look = _catalog.pick(stage, is_boss, _current, _roll)
	if look == _current:
		return null
	_current = look
	_changed_at = now
	return look


# A change that does not wait for the floor: a boss in or out, or a look the zone no longer offers.
func _must_change(stage: int, is_boss: bool) -> bool:
	if is_boss != _current.is_boss:
		return true
	if is_boss:
		return _current != _catalog.boss_for_stage(stage)
	return not _catalog.monsters_for_stage(stage).has(_current)
