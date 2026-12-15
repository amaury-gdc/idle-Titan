extends GdUnitTestSuite
## Unit tests for GoldRateMeter (story 022): gold per second averaged over 30 seconds, not ready
## during the first 5.
## Story: production/epics/idle-titans/story-022-wake-lock-eco-mode.md

var _meter: GoldRateMeter


func before_test() -> void:
	_meter = GoldRateMeter.new()


func _earn_per_second(gold: int, seconds: int) -> void:
	for second in seconds:
		_meter.add(BigNumber.from_int(gold))
		_meter.tick(1.0)


func test_new_meter_is_not_ready_and_reads_zero() -> void:
	# Arrange, Act, Assert
	assert_bool(_meter.is_ready()).is_false()
	assert_str(_meter.per_second().to_decimal_string()).is_equal("0")


func test_meter_is_ready_after_five_seconds() -> void:
	# Arrange, Act
	_meter.tick(4.9)
	var before: bool = _meter.is_ready()
	_meter.tick(0.1)

	# Assert
	assert_bool(before).is_false()
	assert_bool(_meter.is_ready()).is_true()


func test_steady_income_reads_its_rate() -> void:
	# Arrange, Act
	_earn_per_second(120, 10)

	# Assert
	assert_str(_meter.per_second().to_decimal_string()).is_equal("120")


func test_rate_is_the_average_of_what_was_earned() -> void:
	# Arrange, Act: 6 seconds, gold in two of them only
	_meter.add(BigNumber.from_int(300))
	_meter.tick(1.0)
	_meter.tick(4.0)
	_meter.add(BigNumber.from_int(300))
	_meter.tick(1.0)

	# Assert
	assert_str(_meter.per_second().to_decimal_string()).is_equal("100")


func test_window_forgets_what_is_older_than_thirty_seconds() -> void:
	# Arrange
	_earn_per_second(1000, 30)

	# Act: 30 more seconds at another rate
	_earn_per_second(10, 30)

	# Assert
	assert_str(_meter.per_second().to_decimal_string()).is_equal("10")


func test_small_frames_add_up_to_whole_seconds() -> void:
	# Arrange, Act: 6 seconds of 60 frames, 2 gold per frame
	for frame in 360:
		_meter.add(BigNumber.from_int(2))
		_meter.tick(1.0 / 60.0)

	# Assert: 120 a second, whatever frame the second boundary falls on
	assert_bool(_meter.is_ready()).is_true()
	assert_int(_meter.per_second().to_decimal_string().to_int()).is_between(118, 122)


func test_huge_amounts_stay_exact() -> void:
	# Arrange
	var huge: BigNumber = BigNumber.from_string("3000000000000000000000000000000")

	# Act
	for second in 3:
		_meter.add(huge)
		_meter.tick(1.0)

	# Assert
	assert_str(_meter.per_second().to_decimal_string()).is_equal("3000000000000000000000000000000")


func test_reset_starts_the_measure_again() -> void:
	# Arrange
	_earn_per_second(50, 10)

	# Act
	_meter.reset()

	# Assert
	assert_bool(_meter.is_ready()).is_false()
	assert_str(_meter.per_second().to_decimal_string()).is_equal("0")


func test_negative_delta_counts_as_none() -> void:
	# Arrange, Act
	_meter.tick(-3.0)
	_meter.tick(4.0)

	# Assert
	assert_bool(_meter.is_ready()).is_false()
