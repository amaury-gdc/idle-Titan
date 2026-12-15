extends GdUnitTestSuite
## Unit tests for ScreenWakeLock (story 022): its states, with a fake browser bridge.
## Story: production/epics/idle-titans/story-022-wake-lock-eco-mode.md


## A browser that answers when the test says so.
class FakeBridge extends ScreenWakeLock.Bridge:
	var supported: bool = true
	var requests: int = 0
	var releases: int = 0
	var granted: Callable
	var refused: Callable
	var released: Callable

	func is_supported() -> bool:
		return supported

	func request(on_granted: Callable, on_refused: Callable, on_released: Callable) -> void:
		requests += 1
		granted = on_granted
		refused = on_refused
		released = on_released

	func release() -> void:
		releases += 1


var _bridge: FakeBridge
var _changes: Array[int] = []


func before_test() -> void:
	_bridge = FakeBridge.new()
	_changes = []


func _lock() -> ScreenWakeLock:
	var lock: ScreenWakeLock = ScreenWakeLock.new(_bridge)
	lock.state_changed.connect(func() -> void: _changes.append(lock.state()))
	return lock


func test_unsupported_browser_never_asks_anything() -> void:
	# Arrange
	_bridge.supported = false
	var lock: ScreenWakeLock = _lock()

	# Act
	lock.acquire()
	lock.release()

	# Assert
	assert_int(lock.state()).is_equal(ScreenWakeLock.State.UNSUPPORTED)
	assert_bool(lock.is_supported()).is_false()
	assert_int(_bridge.requests).is_equal(0)
	assert_int(_bridge.releases).is_equal(0)
	assert_array(_changes).is_empty()


func test_default_bridge_is_unsupported() -> void:
	# Arrange, Act
	var lock: ScreenWakeLock = ScreenWakeLock.new(ScreenWakeLock.Bridge.new())

	# Assert
	assert_bool(lock.is_supported()).is_false()


func test_acquire_granted_holds_the_lock() -> void:
	# Arrange
	var lock: ScreenWakeLock = _lock()

	# Act
	lock.acquire()
	_bridge.granted.call()

	# Assert
	assert_bool(lock.is_held()).is_true()
	assert_array(_changes).is_equal([ScreenWakeLock.State.REQUESTING, ScreenWakeLock.State.HELD])


func test_acquire_refused_can_be_asked_again() -> void:
	# Arrange
	var lock: ScreenWakeLock = _lock()
	lock.acquire()
	_bridge.refused.call()
	assert_int(lock.state()).is_equal(ScreenWakeLock.State.REFUSED)

	# Act
	lock.acquire()
	_bridge.granted.call()

	# Assert
	assert_int(_bridge.requests).is_equal(2)
	assert_bool(lock.is_held()).is_true()


func test_acquire_twice_asks_once() -> void:
	# Arrange
	var lock: ScreenWakeLock = _lock()

	# Act
	lock.acquire()
	lock.acquire()
	_bridge.granted.call()
	lock.acquire()

	# Assert
	assert_int(_bridge.requests).is_equal(1)


func test_browser_dropping_the_lock_goes_back_to_released() -> void:
	# Arrange: held, then the tab is hidden and the browser releases it by itself
	var lock: ScreenWakeLock = _lock()
	lock.acquire()
	_bridge.granted.call()

	# Act
	_bridge.released.call()

	# Assert: nothing is given back by us, and it can be asked for again
	assert_int(lock.state()).is_equal(ScreenWakeLock.State.RELEASED)
	assert_int(_bridge.releases).is_equal(0)
	lock.acquire()
	assert_int(_bridge.requests).is_equal(2)


func test_release_gives_a_held_lock_back() -> void:
	# Arrange
	var lock: ScreenWakeLock = _lock()
	lock.acquire()
	_bridge.granted.call()

	# Act
	lock.release()

	# Assert
	assert_int(lock.state()).is_equal(ScreenWakeLock.State.RELEASED)
	assert_int(_bridge.releases).is_equal(1)


func test_release_while_asking_cancels_the_request() -> void:
	# Arrange
	var lock: ScreenWakeLock = _lock()
	lock.acquire()

	# Act: released before the browser answered
	lock.release()

	# Assert: the bridge is told, so that the answer on its way is dropped
	assert_int(lock.state()).is_equal(ScreenWakeLock.State.RELEASED)
	assert_int(_bridge.releases).is_equal(1)


func test_late_grant_after_a_release_is_given_back() -> void:
	# Arrange: a bridge that still delivers the answer of a cancelled request
	var lock: ScreenWakeLock = _lock()
	lock.acquire()
	lock.release()

	# Act
	_bridge.granted.call()

	# Assert
	assert_int(lock.state()).is_equal(ScreenWakeLock.State.RELEASED)
	assert_int(_bridge.releases).is_equal(2)


func test_late_refusal_after_a_release_changes_nothing() -> void:
	# Arrange
	var lock: ScreenWakeLock = _lock()
	lock.acquire()
	lock.release()

	# Act
	_bridge.refused.call()

	# Assert
	assert_int(lock.state()).is_equal(ScreenWakeLock.State.RELEASED)


func test_asking_again_after_a_cancelled_request_asks_the_browser_again() -> void:
	# Arrange: ON, OFF, ON faster than the browser answers
	var lock: ScreenWakeLock = _lock()
	lock.acquire()
	lock.release()

	# Act
	lock.acquire()
	_bridge.granted.call()

	# Assert
	assert_int(_bridge.requests).is_equal(2)
	assert_bool(lock.is_held()).is_true()


func test_release_forgets_a_refusal() -> void:
	# Arrange
	var lock: ScreenWakeLock = _lock()
	lock.acquire()
	_bridge.refused.call()

	# Act
	lock.release()

	# Assert
	assert_int(lock.state()).is_equal(ScreenWakeLock.State.RELEASED)
	assert_int(_bridge.releases).is_equal(0)
