extends GdUnitTestSuite
## Unit tests for EcoMode (story 022): the "Écran allumé" switch, the screen lock asked for by the
## economy mode, its warning line, the power saving and the guard after waking.
## Story: production/epics/idle-titans/story-022-wake-lock-eco-mode.md

const NOW: float = 100.0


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
		released.call()


var _bridge: FakeBridge
var _lock: ScreenWakeLock
var _saved: Array[bool] = []
var _low_processor_at_start: bool = false


func before_test() -> void:
	_bridge = FakeBridge.new()
	_saved = []
	_low_processor_at_start = OS.low_processor_usage_mode


func after_test() -> void:
	OS.low_processor_usage_mode = _low_processor_at_start


func _eco() -> EcoMode:
	_lock = ScreenWakeLock.new(_bridge)
	var eco: EcoMode = EcoMode.new(_lock)
	eco.keep_screen_on_changed.connect(func(enabled: bool) -> void: _saved.append(enabled))
	return eco


# --- The switch of "Réglages" ---------------------------------------------------------------------

func test_view_without_wake_lock_is_unsupported_and_a_press_does_nothing() -> void:
	# Arrange
	_bridge.supported = false
	var eco: EcoMode = _eco()
	eco.start(true)

	# Act
	eco.press_keep_screen_on(true)

	# Assert
	assert_int(eco.view()).is_equal(EcoMode.View.UNSUPPORTED)
	assert_bool(eco.keep_screen_on()).is_false()
	assert_int(_bridge.requests).is_equal(0)
	assert_array(_saved).is_empty()


func test_press_on_granted_saves_yes() -> void:
	# Arrange
	var eco: EcoMode = _eco()
	eco.start(false)
	assert_int(eco.view()).is_equal(EcoMode.View.OFF)

	# Act
	eco.press_keep_screen_on(true)
	_bridge.granted.call()

	# Assert
	assert_int(eco.view()).is_equal(EcoMode.View.ON)
	assert_bool(eco.keep_screen_on()).is_true()
	assert_array(_saved).is_equal([true])


func test_press_on_refused_goes_back_to_no_with_the_refused_help() -> void:
	# Arrange
	var eco: EcoMode = _eco()
	eco.start(false)

	# Act
	eco.press_keep_screen_on(true)
	_bridge.refused.call()

	# Assert: nothing saved, the help says the device refused, until "Réglages" closes
	assert_int(eco.view()).is_equal(EcoMode.View.REFUSED)
	assert_bool(eco.keep_screen_on()).is_false()
	assert_array(_saved).is_empty()
	eco.forget_refusal()
	assert_int(eco.view()).is_equal(EcoMode.View.OFF)


func test_press_off_saves_no_and_gives_the_lock_back() -> void:
	# Arrange
	var eco: EcoMode = _eco()
	eco.start(true)
	_bridge.granted.call()

	# Act
	eco.press_keep_screen_on(false)

	# Assert
	assert_int(eco.view()).is_equal(EcoMode.View.OFF)
	assert_array(_saved).is_equal([false])
	assert_bool(_lock.is_held()).is_false()
	assert_int(_bridge.releases).is_equal(1)


# --- Launch and tab return ------------------------------------------------------------------------

func test_start_with_yes_asks_at_once_and_stays_silent_on_refusal() -> void:
	# Arrange
	var eco: EcoMode = _eco()

	# Act
	eco.start(true)
	_bridge.refused.call()

	# Assert: the setting and the switch stay on OUI, nothing is saved
	assert_int(_bridge.requests).is_equal(1)
	assert_int(eco.view()).is_equal(EcoMode.View.ON)
	assert_bool(eco.keep_screen_on()).is_true()
	assert_array(_saved).is_empty()


func test_first_press_asks_again_after_a_refusal_at_launch() -> void:
	# Arrange: the browser wanted a user gesture
	var eco: EcoMode = _eco()
	eco.start(true)
	_bridge.refused.call()

	# Act
	eco.note_user_gesture()
	_bridge.granted.call()
	eco.note_user_gesture()

	# Assert: asked again once, then never for a mere press
	assert_int(_bridge.requests).is_equal(2)
	assert_bool(_lock.is_held()).is_true()


func test_start_with_no_asks_nothing_even_on_a_press() -> void:
	# Arrange
	var eco: EcoMode = _eco()

	# Act
	eco.start(false)
	eco.note_user_gesture()

	# Assert
	assert_int(_bridge.requests).is_equal(0)


func test_resume_asks_again_when_the_setting_is_on() -> void:
	# Arrange: held, then the tab is hidden and the browser drops the lock
	var eco: EcoMode = _eco()
	eco.start(true)
	_bridge.granted.call()
	_bridge.released.call()
	assert_bool(_lock.is_held()).is_false()

	# Act: the tab comes back
	eco.resume()
	_bridge.granted.call()

	# Assert
	assert_int(_bridge.requests).is_equal(2)
	assert_bool(_lock.is_held()).is_true()


func test_resume_asks_nothing_when_the_setting_is_off() -> void:
	# Arrange
	var eco: EcoMode = _eco()
	eco.start(false)

	# Act
	eco.resume()

	# Assert
	assert_int(_bridge.requests).is_equal(0)


# --- The economy mode -----------------------------------------------------------------------------

func test_enter_asks_for_the_lock_without_changing_the_setting() -> void:
	# Arrange
	var eco: EcoMode = _eco()
	eco.start(false)

	# Act
	eco.enter()
	_bridge.granted.call()

	# Assert
	assert_bool(eco.is_active()).is_true()
	assert_bool(_lock.is_held()).is_true()
	assert_bool(eco.keep_screen_on()).is_false()
	assert_array(_saved).is_empty()
	assert_str(eco.notice()).is_empty()


func test_leave_gives_the_lock_back_when_the_setting_is_off() -> void:
	# Arrange
	var eco: EcoMode = _eco()
	eco.start(false)
	eco.enter()
	_bridge.granted.call()

	# Act
	eco.leave(NOW)

	# Assert
	assert_bool(eco.is_active()).is_false()
	assert_bool(_lock.is_held()).is_false()
	assert_int(_bridge.releases).is_equal(1)


func test_leave_keeps_the_lock_when_the_setting_is_on() -> void:
	# Arrange
	var eco: EcoMode = _eco()
	eco.start(true)
	_bridge.granted.call()
	eco.enter()

	# Act
	eco.leave(NOW)

	# Assert
	assert_bool(_lock.is_held()).is_true()
	assert_int(_bridge.releases).is_equal(0)


func test_notice_without_wake_lock_says_the_screen_may_turn_off() -> void:
	# Arrange
	_bridge.supported = false
	var eco: EcoMode = _eco()
	eco.start(false)

	# Act
	eco.enter()

	# Assert: the mode works all the same
	assert_bool(eco.is_active()).is_true()
	assert_str(eco.notice()).is_equal("Sur ce navigateur, l'écran peut s'éteindre.")


func test_notice_when_the_device_refuses_during_the_mode() -> void:
	# Arrange
	var eco: EcoMode = _eco()
	eco.start(false)
	eco.enter()

	# Act
	_bridge.refused.call()

	# Assert
	assert_str(eco.notice()).is_equal("L'écran peut s'éteindre : le téléphone a refusé de le garder allumé.")
	assert_bool(eco.is_active()).is_true()


func test_notice_when_the_device_takes_a_granted_lock_back_during_the_mode() -> void:
	# Arrange
	var eco: EcoMode = _eco()
	eco.start(false)
	eco.enter()
	_bridge.granted.call()
	assert_str(eco.notice()).is_empty()

	# Act: the battery saver comes on, the tab still visible
	_bridge.released.call()

	# Assert
	assert_str(eco.notice()).is_equal(EcoMode.NOTICE_REFUSED)


func test_a_press_before_the_launch_answer_keeps_the_retry() -> void:
	# Arrange: launch with OUI, the browser has not answered yet
	var eco: EcoMode = _eco()
	eco.start(true)

	# Act: a press, then the refusal, then another press
	eco.note_user_gesture()
	_bridge.refused.call()
	eco.note_user_gesture()

	# Assert: the second press asks again
	assert_int(_bridge.requests).is_equal(2)


func test_enter_turns_the_low_processor_mode_on_and_leave_restores_it() -> void:
	# Arrange
	OS.low_processor_usage_mode = false
	var eco: EcoMode = _eco()

	# Act
	eco.enter()
	var during: bool = OS.low_processor_usage_mode
	eco.leave(NOW)

	# Assert: the constant is the one-line fallback to the black screen alone
	assert_bool(during).is_equal(EcoMode.LOW_PROCESSOR)
	assert_bool(OS.low_processor_usage_mode).is_false()


func test_leave_restores_a_low_processor_mode_that_was_already_on() -> void:
	# Arrange
	OS.low_processor_usage_mode = true
	var eco: EcoMode = _eco()

	# Act
	eco.enter()
	eco.leave(NOW)

	# Assert
	assert_bool(OS.low_processor_usage_mode).is_true()


func test_presses_are_swallowed_during_the_mode_and_300_ms_after() -> void:
	# Arrange
	var eco: EcoMode = _eco()
	assert_bool(eco.swallows_presses(NOW)).is_false()
	eco.enter()
	assert_bool(eco.swallows_presses(NOW)).is_true()

	# Act
	eco.leave(NOW)

	# Assert
	assert_bool(eco.swallows_presses(NOW + 0.29)).is_true()
	assert_bool(eco.swallows_presses(NOW + EcoMode.WAKE_GUARD_SECONDS)).is_false()


func test_enter_twice_and_leave_twice_change_nothing_more() -> void:
	# Arrange
	OS.low_processor_usage_mode = false
	var eco: EcoMode = _eco()

	# Act
	eco.enter()
	eco.enter()
	eco.leave(NOW)
	eco.leave(NOW + 10.0)

	# Assert: the second leave neither moves the guard nor touches the power setting
	assert_int(_bridge.requests).is_equal(1)
	assert_bool(eco.swallows_presses(NOW + 5.0)).is_false()
	assert_bool(OS.low_processor_usage_mode).is_false()


func test_stop_ends_the_mode_and_gives_everything_back() -> void:
	# Arrange
	var eco: EcoMode = _eco()
	eco.start(true)
	_bridge.granted.call()
	eco.enter()

	# Act
	eco.stop(NOW)

	# Assert: even with the setting on, nothing outlives the scene
	assert_bool(eco.is_active()).is_false()
	assert_bool(_lock.is_held()).is_false()
	assert_bool(eco.keep_screen_on()).is_true()
