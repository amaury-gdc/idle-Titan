class_name GoldRateMeter
extends RefCounted
## Gold really earned per second, averaged over the last 30 seconds (story 022, economy screen).
## A display measure only: it reads what the game paid and changes nothing. During the first
## 5 seconds after [method reset] it is not ready, and the screen shows "calcul…" instead.
## Single-thread only.
##
## Usage:
## [codeblock]
## var meter: GoldRateMeter = GoldRateMeter.new()
## floors.kill_rewarded.connect(func(_stage: int, gold: BigNumber, _boss: bool) -> void: meter.add(gold))
## meter.tick(delta)                       # every frame
## if meter.is_ready():
##     print(meter.per_second().format())
## [/codeblock]

## Length of the average, in seconds (a display setting, not a balance value).
const WINDOW_SECONDS: int = 30
## Seconds before the first value is shown.
const WARMUP_SECONDS: float = 5.0

# Gold of each whole second, oldest first, WINDOW_SECONDS at most.
var _seconds: Array[BigNumber] = []
var _current: BigNumber = BigNumber.from_int(0)
var _second_left: float = 1.0
var _elapsed: float = 0.0


## Forgets everything: the measure starts again, not ready.
func reset() -> void:
	_seconds.clear()
	_current = BigNumber.from_int(0)
	_second_left = 1.0
	_elapsed = 0.0


## Counts [param gold] just earned.
func add(gold: BigNumber) -> void:
	_current = _current.add(gold)


## Advances the clock by [param delta] seconds; a negative value counts as none.
func tick(delta: float) -> void:
	if delta <= 0.0:
		return
	_elapsed += delta
	_second_left -= delta
	while _second_left <= 0.0:
		_second_left += 1.0
		_seconds.append(_current)
		_current = BigNumber.from_int(0)
		if _seconds.size() > WINDOW_SECONDS:
			_seconds.pop_front()


## True once [constant WARMUP_SECONDS] have passed since the start or the last [method reset].
func is_ready() -> bool:
	return _elapsed >= WARMUP_SECONDS


## Gold per second over the whole seconds measured so far, [constant WINDOW_SECONDS] at most.
## Zero before the first whole second.
func per_second() -> BigNumber:
	if _seconds.is_empty():
		return BigNumber.from_int(0)
	var total: BigNumber = BigNumber.from_int(0)
	for gold: BigNumber in _seconds:
		total = total.add(gold)
	return total.divide(BigNumber.from_int(_seconds.size()))
