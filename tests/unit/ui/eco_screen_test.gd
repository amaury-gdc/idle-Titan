extends GdUnitTestSuite
## Unit tests for EcoScreen (story 022): its texts, the "Boss" line, the warning line, the refresh
## once a second, the jump of the block and the presses that leave the mode.
## Story: production/epics/idle-titans/story-022-wake-lock-eco-mode.md

const SMALL_LANDSCAPE: Vector2 = Vector2(959, 443)
const SMALL_PORTRAIT: Vector2 = Vector2(363, 645)
const LONG_NOTICE: String = "L'écran peut s'éteindre : le téléphone a refusé de le garder allumé."

var _screen: EcoScreen
var _wakes: Array[int] = [0]
var _by_keyboard: Array[bool] = []


func before_test() -> void:
	_wakes = [0]
	_by_keyboard = []
	_screen = auto_free(EcoScreen.new())
	_screen.wake_requested.connect(func(by_keyboard: bool) -> void:
		_wakes[0] += 1
		_by_keyboard.append(by_keyboard))
	add_child(_screen)
	_screen.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_screen.size = SMALL_PORTRAIT


func _texts() -> PackedStringArray:
	var texts: PackedStringArray = PackedStringArray()
	for child: Node in _screen._block.get_children():
		if child is Label and (child as Label).visible:
			texts.append((child as Label).text)
	return texts


func _key(pressed: bool, echo: bool = false) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = KEY_A
	event.pressed = pressed
	event.echo = echo
	return event


# --- Texts ----------------------------------------------------------------------------------------

func test_screen_is_hidden_until_opened() -> void:
	# Arrange, Act, Assert
	assert_bool(_screen.visible).is_false()
	_screen.open()
	assert_bool(_screen.visible).is_true()
	_screen.close()
	assert_bool(_screen.visible).is_false()


func test_show_values_writes_stage_and_gold_rate() -> void:
	# Arrange
	_screen.open()

	# Act
	_screen.show_values(214, false, "+1,2 M")

	# Assert: the boss line keeps its room with a space
	assert_array(_texts()).is_equal(PackedStringArray(["Étage", "214", " ", "Or par seconde", "+1,2 M", "Touche l'écran pour revenir"]))


func test_boss_word_shows_during_a_boss_fight_and_moves_nothing() -> void:
	# Arrange
	_screen.open()
	_screen.show_values(210, false, "+1,2 M")
	await get_tree().process_frame
	var height_without: float = _screen._block.size.y
	var rate_y_without: float = _screen._rate_value.position.y

	# Act
	_screen.show_values(210, true, "+1,2 M")
	await get_tree().process_frame

	# Assert
	assert_str(_screen._boss_label.text).is_equal("Boss")
	assert_float(_screen._block.size.y).is_equal(height_without)
	assert_float(_screen._rate_value.position.y).is_equal(rate_y_without)


func test_notice_shows_only_when_given() -> void:
	# Arrange
	_screen.open()
	assert_bool(_screen._notice_label.visible).is_false()

	# Act
	_screen.set_notice("Sur ce navigateur, l'écran peut s'éteindre.")

	# Assert
	assert_bool(_screen._notice_label.visible).is_true()
	assert_str(_screen._notice_label.text).is_equal("Sur ce navigateur, l'écran peut s'éteindre.")
	_screen.set_notice("")
	assert_bool(_screen._notice_label.visible).is_false()


func test_colors_keep_five_to_one_on_black() -> void:
	# Arrange: relative luminance of sRGB, contrast against pure black = (L + 0.05) / 0.05
	var colors: Array[Color] = [EcoScreen.VALUE_COLOR, EcoScreen.GOLD_COLOR, EcoScreen.LABEL_COLOR]

	# Act, Assert
	for color: Color in colors:
		var linear: Color = color.srgb_to_linear()
		var luminance: float = 0.2126 * linear.r + 0.7152 * linear.g + 0.0722 * linear.b
		assert_float((luminance + 0.05) / 0.05).is_greater_equal(5.0)


# --- Refresh and jump -----------------------------------------------------------------------------

func test_advance_asks_for_the_values_once_a_second() -> void:
	# Arrange
	_screen.open()

	# Act: 3 seconds at 60 frames per second
	var refreshes: int = 0
	for frame in 180:
		if _screen.advance(1.0 / 60.0):
			refreshes += 1

	# Assert: at once on opening, then once a second
	assert_int(refreshes).is_between(3, 4)


func test_advance_does_nothing_while_closed() -> void:
	# Arrange, Act, Assert
	assert_bool(_screen.advance(5.0)).is_false()


func test_block_starts_centred_and_jumps_every_60_seconds() -> void:
	# Arrange
	_screen.open()
	assert_int(_screen.place()).is_equal(EcoScreen.CENTER_PLACE)

	# Act
	_screen.advance(59.0)
	var before: int = _screen.place()
	_screen.advance(1.5)

	# Assert
	assert_int(before).is_equal(EcoScreen.CENTER_PLACE)
	assert_int(_screen.place()).is_not_equal(EcoScreen.CENTER_PLACE)


func test_next_place_is_never_the_same_and_reaches_the_eight_others() -> void:
	# Arrange, Act, Assert
	for current in EcoScreen.PLACE_COUNT:
		var reached: Dictionary = {}
		for roll in 40:
			var next: int = EcoScreen.next_place(current, roll)
			assert_int(next).is_not_equal(current)
			assert_int(next).is_between(0, EcoScreen.PLACE_COUNT - 1)
			reached[next] = true
		assert_int(reached.size()).is_equal(EcoScreen.PLACE_COUNT - 1)


func test_place_offsets_are_nine_points_24_units_around_the_centre() -> void:
	# Arrange, Act
	var offsets: Dictionary = {}
	for place in EcoScreen.PLACE_COUNT:
		offsets[EcoScreen.place_offset(place)] = true

	# Assert
	assert_int(offsets.size()).is_equal(9)
	assert_vector(EcoScreen.place_offset(EcoScreen.CENTER_PLACE)).is_equal(Vector2.ZERO)
	assert_vector(EcoScreen.place_offset(0)).is_equal(Vector2(-24, -24))
	assert_vector(EcoScreen.place_offset(8)).is_equal(Vector2(24, 24))


func test_block_fits_the_smallest_screens_in_every_place_with_the_longest_texts() -> void:
	# Arrange: the longest value of the game's format, a boss, and the longer warning line
	for screen_size: Vector2 in [SMALL_PORTRAIT, SMALL_LANDSCAPE]:
		_screen.size = screen_size
		_screen.open()
		_screen.show_values(999, true, "+999,9e99")
		_screen.set_notice(LONG_NOTICE)
		await get_tree().process_frame
		await get_tree().process_frame

		# Act, Assert
		for place in EcoScreen.PLACE_COUNT:
			_screen._place = place
			_screen._place_block()
			var rect: Rect2 = Rect2(_screen._block.position, _screen._block.size)
			assert_bool(Rect2(Vector2.ZERO, screen_size).encloses(rect)).override_failure_message("block %s out of %s at place %d" % [rect, screen_size, place]).is_true()


# --- Presses --------------------------------------------------------------------------------------

func test_wake_presses_are_touch_click_key_and_gamepad_going_down() -> void:
	# Arrange
	var touch: InputEventScreenTouch = InputEventScreenTouch.new()
	touch.pressed = true
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.pressed = true
	var pad: InputEventJoypadButton = InputEventJoypadButton.new()
	pad.pressed = true
	var release: InputEventScreenTouch = InputEventScreenTouch.new()
	release.pressed = false

	# Act, Assert
	assert_bool(EcoScreen.is_wake_press(touch)).is_true()
	assert_bool(EcoScreen.is_wake_press(click)).is_true()
	assert_bool(EcoScreen.is_wake_press(pad)).is_true()
	assert_bool(EcoScreen.is_wake_press(_key(true))).is_true()
	assert_bool(EcoScreen.is_wake_press(_key(true, true))).is_false()
	assert_bool(EcoScreen.is_wake_press(_key(false))).is_false()
	assert_bool(EcoScreen.is_wake_press(release)).is_false()
	assert_bool(EcoScreen.is_wake_press(InputEventMouseMotion.new())).is_false()


func test_a_press_while_open_asks_to_wake() -> void:
	# Arrange
	_screen.open()

	# Act
	_screen._input(_key(true))
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.pressed = true
	_screen._input(click)

	# Assert: the owner is told whether it was a key
	assert_int(_wakes[0]).is_equal(2)
	assert_array(_by_keyboard).is_equal([true, false])


func test_a_press_while_closed_is_left_alone() -> void:
	# Arrange, Act
	_screen._input(_key(true))

	# Assert
	assert_int(_wakes[0]).is_equal(0)


func test_a_release_or_a_movement_does_not_wake() -> void:
	# Arrange
	_screen.open()

	# Act
	_screen._input(_key(false))
	_screen._input(InputEventMouseMotion.new())

	# Assert
	assert_int(_wakes[0]).is_equal(0)
