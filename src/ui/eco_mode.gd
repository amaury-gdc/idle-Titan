class_name EcoMode
extends RefCounted
## Rules of "Écran allumé" and of the economy screen (story 022), without any drawing: who wants the
## screen kept on, when the [ScreenWakeLock] is asked for and given back, what the economy screen
## must warn about, and the power saving of the mode. The main screen shows what this says and
## feeds it the events; the game itself is never touched, it computes the same with or without the
## mode. Single-thread only.
##
## Two things want the screen on: the "Écran allumé" setting, and the economy mode while it lasts
## (without changing the setting). The browser drops the lock when the tab is hidden: the owner
## calls [method leave] then, and [method resume] when the tab comes back.
##
## Power saving, measured on the web export (story file, "Mesures du 2026-11-15"): the black screen
## alone takes the main thread from 12.6 % to 7.7 %, and the low processor mode of the engine to
## 6.0 %, at 60 frames per second in both cases. Engine.max_fps is NOT used: on the web it holds
## 10 frames per second by keeping the main thread 97 % busy.
##
## Usage:
## [codeblock]
## var eco: EcoMode = EcoMode.new(ScreenWakeLock.new(WebWakeLockBridge.new()))
## eco.changed.connect(redraw)
## eco.start(settings.keep_screen_on())
## eco.enter()                      # economy screen on
## eco.leave(now_seconds)           # off; presses are swallowed for WAKE_GUARD_SECONDS
## [/codeblock]

## Fallback switch: false keeps the black screen alone, should the low processor mode of the engine
## misbehave on a phone. Nothing else needs to change.
const LOW_PROCESSOR: bool = true
## After the mode is left, presses are ignored for this long: the touch that wakes the screen must
## not hit the monster or buy anything.
const WAKE_GUARD_SECONDS: float = 0.3
## Shown on the economy screen when the browser cannot keep the screen on.
const NOTICE_UNSUPPORTED: String = "Sur ce navigateur, l'écran peut s'éteindre."
## Shown on the economy screen when the device refused to keep the screen on.
const NOTICE_REFUSED: String = "L'écran peut s'éteindre : le téléphone a refusé de le garder allumé."

## What "Réglages" shows for the "Écran allumé" switch.
enum View {
	## "indisponible", disabled.
	UNSUPPORTED,
	## "NON".
	OFF,
	## "OUI".
	ON,
	## "NON", with the help that says the device refused the press.
	REFUSED,
}

## Something [method view], [method notice] or [method keep_screen_on] tell changed.
signal changed
## The setting to remember changed: [param enabled] goes to the settings file.
signal keep_screen_on_changed(enabled: bool)

var _lock: ScreenWakeLock
var _keep_screen_on: bool = false
var _active: bool = false
# A press on the switch waits for the answer of the browser.
var _press_pending: bool = false
var _press_refused: bool = false
# The silent request of the start was refused: the browser may want a user gesture first.
var _retry_on_gesture: bool = false
var _guard_until: float = -1.0
var _low_processor_before: bool = false


func _init(lock: ScreenWakeLock) -> void:
	_lock = lock
	_lock.state_changed.connect(_on_lock_changed)


## Applies the remembered setting at launch. With [param keep_screen_on], the lock is asked for at
## once, silently: a refusal changes nothing shown, and the first press tries again
## ([method note_user_gesture]).
func start(keep_screen_on: bool) -> void:
	_keep_screen_on = keep_screen_on and _lock.is_supported()
	if _keep_screen_on:
		_retry_on_gesture = true
		_lock.acquire()


## The "Écran allumé" setting as it stands.
func keep_screen_on() -> bool:
	return _keep_screen_on


## True while the economy screen is on.
func is_active() -> bool:
	return _active


## What the switch of "Réglages" shows.
func view() -> View:
	if not _lock.is_supported():
		return View.UNSUPPORTED
	if _press_refused:
		return View.REFUSED
	return View.ON if _keep_screen_on or _press_pending else View.OFF


## The warning line of the economy screen, or "" when the screen is being kept on (or is about to).
func notice() -> String:
	if not _lock.is_supported():
		return NOTICE_UNSUPPORTED
	var state: ScreenWakeLock.State = _lock.state()
	# RELEASED during the mode: the device took a lock it had granted back (battery saver).
	if state == ScreenWakeLock.State.REFUSED or (_active and state == ScreenWakeLock.State.RELEASED):
		return NOTICE_REFUSED
	return ""


## The player pressed the switch. Turning it on asks the browser first: the setting only becomes
## OUI once the lock is granted, and a refusal leaves NON with [constant View.REFUSED].
func press_keep_screen_on(enabled: bool) -> void:
	if not _lock.is_supported():
		return
	_press_refused = false
	if not enabled:
		_press_pending = false
		_set_keep_screen_on(false)
		_sync_lock()
		changed.emit()
		return
	if _lock.is_held():
		_set_keep_screen_on(true)
		changed.emit()
		return
	_press_pending = true
	changed.emit()
	_lock.acquire()


## "Réglages" was closed: the refusal has been read.
func forget_refusal() -> void:
	if not _press_refused:
		return
	_press_refused = false
	changed.emit()


## Any press of the player. The lock refused at launch is asked for again, once; a press that
## comes before the browser answered the launch request does not use that chance up.
func note_user_gesture() -> void:
	if not _retry_on_gesture or _lock.state() == ScreenWakeLock.State.REQUESTING:
		return
	_retry_on_gesture = false
	_sync_lock()


## Turns the economy mode on: the screen is asked to stay on for its duration and the power
## saving starts. Does nothing when it is already on.
func enter() -> void:
	if _active:
		return
	_active = true
	_low_processor_before = OS.low_processor_usage_mode
	if LOW_PROCESSOR:
		OS.low_processor_usage_mode = true
	_sync_lock()
	changed.emit()


## Turns the economy mode off at [param now_seconds] (any clock in seconds): the power setting of
## before comes back, the lock is given back unless the setting wants it, and presses are ignored
## for [constant WAKE_GUARD_SECONDS]. Does nothing when the mode is off.
func leave(now_seconds: float) -> void:
	if not _active:
		return
	_active = false
	OS.low_processor_usage_mode = _low_processor_before
	_guard_until = now_seconds + WAKE_GUARD_SECONDS
	_sync_lock()
	changed.emit()


## The screen that owns this goes away (scene reload): the mode ends and the lock is given back,
## whatever the setting, so that nothing of it outlives the scene.
func stop(now_seconds: float) -> void:
	leave(now_seconds)
	_press_pending = false
	_lock.release()


## True while a press must be ignored: the mode is on, or was left less than
## [constant WAKE_GUARD_SECONDS] ago.
func swallows_presses(now_seconds: float) -> bool:
	return _active or now_seconds < _guard_until


## The tab is visible again: the browser dropped the lock while it was hidden, so it is asked for
## again when something still wants it. Silent on a refusal.
func resume() -> void:
	_sync_lock()


func _wanted() -> bool:
	return _keep_screen_on or _active or _press_pending


func _sync_lock() -> void:
	if _wanted():
		_lock.acquire()
	else:
		_lock.release()


func _set_keep_screen_on(enabled: bool) -> void:
	if enabled == _keep_screen_on:
		return
	_keep_screen_on = enabled
	keep_screen_on_changed.emit(enabled)


func _on_lock_changed() -> void:
	var state: ScreenWakeLock.State = _lock.state()
	if state == ScreenWakeLock.State.HELD:
		_retry_on_gesture = false
	if _press_pending and state == ScreenWakeLock.State.HELD:
		_press_pending = false
		_set_keep_screen_on(true)
	elif _press_pending and state == ScreenWakeLock.State.REFUSED:
		_press_pending = false
		_press_refused = true
		# Nothing wants the lock any more, unless the economy mode is on.
		_sync_lock()
	changed.emit()
