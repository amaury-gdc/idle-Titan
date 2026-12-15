class_name ScreenWakeLock
extends RefCounted
## Keeps the screen of the device on while the game is shown (story 022), through the Screen Wake
## Lock of the browser. This class only holds the state; the browser is reached through a
## [ScreenWakeLock.Bridge], so that a test gives a fake one and the game the [WebWakeLockBridge].
## Single-thread only.
##
## The browser drops the lock by itself when the tab is hidden: [member state] then goes back to
## RELEASED, and the owner asks again when the tab comes back ([method acquire]). A browser without
## the feature, or anything that is not the web export, is UNSUPPORTED for good: nothing is ever
## asked of it, so nothing can fail.
##
## Usage:
## [codeblock]
## var lock: ScreenWakeLock = ScreenWakeLock.new(WebWakeLockBridge.new())
## lock.state_changed.connect(func() -> void: print(lock.state()))
## if lock.is_supported():
##     lock.acquire()        # HELD or REFUSED comes later, through state_changed
## lock.release()
## [/codeblock]

## What the lock is doing.
enum State {
	## The browser has no screen wake lock (or this is not the web export).
	UNSUPPORTED,
	## Not held: never asked, released on purpose, or dropped by the browser (hidden tab).
	RELEASED,
	## Asked, the browser has not answered yet.
	REQUESTING,
	## The screen stays on.
	HELD,
	## The browser said no (battery saver, no user gesture yet). [method acquire] may ask again.
	REFUSED,
}

## [method state] changed.
signal state_changed

var _bridge: Bridge
var _state: State = State.UNSUPPORTED


## The door to the browser. The default one supports nothing: it is what the game gets outside the
## web export, and the base of the fakes of the tests.
class Bridge extends RefCounted:
	## True when the browser can keep the screen on.
	func is_supported() -> bool:
		return false

	## Asks the browser for the lock. Exactly one of [param granted] and [param refused] is called
	## later; [param released] is called when a granted lock ends, whoever ended it.
	func request(_granted: Callable, _refused: Callable, _released: Callable) -> void:
		pass

	## Gives a granted lock back, and cancels a request still on its way: its answer must then be
	## dropped, or given back at once. Does nothing when there is neither.
	func release() -> void:
		pass


## [param bridge] is asked once whether the browser supports the lock.
func _init(bridge: Bridge) -> void:
	_bridge = bridge
	if _bridge != null and _bridge.is_supported():
		_state = State.RELEASED


## The current [enum State].
func state() -> State:
	return _state


## False when nothing can ever keep the screen on here.
func is_supported() -> bool:
	return _state != State.UNSUPPORTED


## True while the screen is kept on.
func is_held() -> bool:
	return _state == State.HELD


## Asks for the lock. Does nothing when it is unsupported, already held or already asked. The
## answer comes through [signal state_changed]: HELD or REFUSED.
func acquire() -> void:
	if _state == State.UNSUPPORTED or _state == State.HELD or _state == State.REQUESTING:
		return
	_set_state(State.REQUESTING)
	_bridge.request(_on_granted, _on_refused, _on_released)


## Gives the lock back; a refusal is forgotten. A request still on its way is cancelled, and its
## answer, should the bridge still deliver it, is given back as soon as it comes.
func release() -> void:
	if _state == State.UNSUPPORTED or _state == State.RELEASED:
		return
	var with_the_browser: bool = _state == State.HELD or _state == State.REQUESTING
	_set_state(State.RELEASED)
	if with_the_browser:
		_bridge.release()


func _on_granted() -> void:
	if _state != State.REQUESTING:
		# Released while the browser was answering: nobody wants it any more.
		_bridge.release()
		return
	_set_state(State.HELD)


func _on_refused() -> void:
	if _state == State.REQUESTING:
		_set_state(State.REFUSED)


func _on_released() -> void:
	if _state == State.HELD:
		_set_state(State.RELEASED)


func _set_state(value: State) -> void:
	if value == _state:
		return
	_state = value
	state_changed.emit()
