extends GdUnitTestSuite
## Story 022, on the real main screen (its scene and its script, on the real data files): the
## economy mode entered through "Réglages" leaves the game computing exactly the same, cuts what is
## shown without changing what is saved, keeps a loot, a lost boss and a first awakening quiet until
## the player is back, and the press that wakes the screen does nothing else.
## Each screen gets save and settings files of its own, removed after the test: no real save is
## touched. The frames are fed by hand, so that both screens of a comparison get the same ones.
## Story: production/epics/idle-titans/story-022-wake-lock-eco-mode.md

const SCENE: String = "res://src/ui/main_screen.tscn"
const FILE_PREFIX: String = "eco_main_screen_test_"
const FRAME: float = 1.0 / 60.0
## One simulated minute.
const FRAMES: int = 3600
const LOOT_SEED: int = 7
const CRIT_SEED: int = 8
const STARTING_GOLD: String = "100000000"
const SCOUT_LEVELS: int = 60
const BOSS_STAGE: int = 10

var _low_processor_at_start: bool = false
# The main screen sets the scale of the window it runs in, and remembers its shape there: both are
# put back, or the suites that follow would aim their touches at the wrong place.
var _content_scale_at_start: Vector2i = Vector2i.ZERO
var _had_shape_meta: bool = false
var _screens: Array[Control] = []


func before_test() -> void:
	_low_processor_at_start = OS.low_processor_usage_mode
	_content_scale_at_start = get_window().content_scale_size
	_had_shape_meta = get_window().has_meta(&"adaptive_shape")


func after_test() -> void:
	# The screens go first: alive, they would answer the window's change below by setting their own
	# scale again. They save once more as they leave the tree, hence the files removed after.
	for screen: Control in _screens:
		if is_instance_valid(screen):
			screen.free()
	_screens.clear()
	OS.low_processor_usage_mode = _low_processor_at_start
	get_window().content_scale_size = _content_scale_at_start
	if not _had_shape_meta and get_window().has_meta(&"adaptive_shape"):
		get_window().remove_meta(&"adaptive_shape")
	_remove_files()


func after() -> void:
	_remove_files()


func _remove_files() -> void:
	var dir: DirAccess = DirAccess.open("user://")
	for file: String in dir.get_files():
		if file.begins_with(FILE_PREFIX):
			dir.remove(file)


# A main screen on a new game, with enough companions to kill and earn, the dice seeded, and no
# frame of its own: the test feeds them.
func _make_screen(tag: String) -> Control:
	var screen: Control = (load(SCENE) as PackedScene).instantiate()
	_screens.append(screen)
	screen.save_game_path = "user://%s%s_game.json" % [FILE_PREFIX, tag]
	screen.save_permanent_path = "user://%s%s_permanent.json" % [FILE_PREFIX, tag]
	screen.settings_path = "user://%s%s_settings.cfg" % [FILE_PREFIX, tag]
	add_child(screen)
	screen.set_process(false)
	assert_bool(screen._error_label.visible).is_false()
	screen._loot_rng.seed = LOOT_SEED
	screen._crit_rng.seed = CRIT_SEED
	screen._game.gold = BigNumber.from_string(STARTING_GOLD)
	screen._companions.buy_levels("scout", SCOUT_LEVELS)
	screen._floors.set_auto_challenge(true)
	return screen


func _enter_eco(screen: Control) -> void:
	# The player's path: the gear, then "Économie d'énergie".
	screen._save_button.pressed.emit()
	assert_bool(screen._save_screen.visible).is_true()
	(screen._save_screen.find_child("EcoButton", true, false) as Button).pressed.emit()


func _play(screen: Control, frames: int) -> void:
	for frame in frames:
		screen._process(FRAME)


func _press(event: InputEvent) -> InputEvent:
	event.pressed = true
	return event


# --- Same simulation ------------------------------------------------------------------------------

func test_economy_mode_computes_the_same_game_as_the_normal_screen() -> void:
	# Arrange: two identical games, one behind the economy screen
	var normal: Control = _make_screen("normal")
	var eco: Control = _make_screen("eco")
	var kills: Dictionary = {normal: 0, eco: 0}
	for screen: Control in [normal, eco]:
		screen._floors.enemy_killed.connect(func(_stage: int, _gold: BigNumber) -> void: kills[screen] += 1)
	var gold_at_start: String = normal._game.gold.to_decimal_string()
	_enter_eco(eco)
	assert_bool(eco._eco.is_active()).is_true()

	# Act
	_play(normal, FRAMES)
	_play(eco, FRAMES)

	# Assert: the game moved, and moved the same, to the unit
	assert_int(kills[normal]).is_greater(5)
	assert_str(normal._game.gold.to_decimal_string()).is_not_equal(gold_at_start)
	assert_str(eco._game.gold.to_decimal_string()).is_equal(normal._game.gold.to_decimal_string())
	assert_int(eco._game.stage).is_equal(normal._game.stage)
	assert_int(eco._game.max_stage_reached).is_equal(normal._game.max_stage_reached)
	assert_int(kills[eco]).is_equal(kills[normal])
	assert_bool(eco._eco.is_active()).is_true()


func test_game_goes_on_behind_the_economy_screen() -> void:
	# Arrange
	var screen: Control = _make_screen("goes_on")
	_enter_eco(screen)
	var gold_before: String = screen._game.gold.to_decimal_string()

	# Act
	_play(screen, 600)

	# Assert: "Réglages" would have paused the game; the mode closed it
	assert_bool(screen._save_screen.visible).is_false()
	assert_str(screen._game.gold.to_decimal_string()).is_not_equal(gold_before)


func test_economy_screen_shows_the_stage_and_the_gold_rate_of_the_game() -> void:
	# Arrange
	var screen: Control = _make_screen("values")
	_enter_eco(screen)

	# Act: under 5 seconds, then past them
	_play(screen, 120)
	var early: String = screen._eco_screen._rate_value.text
	_play(screen, 600)

	# Assert
	assert_str(early).is_equal("calcul…")
	assert_str(screen._eco_screen._stage_value.text).is_equal(str(screen._game.stage))
	assert_str(screen._eco_screen._rate_value.text).starts_with("+")
	assert_str(screen._eco_screen._rate_value.text).is_not_equal("+0")


# --- What is shown, what is saved -----------------------------------------------------------------

func test_entering_hides_the_game_and_cuts_the_effects_without_touching_the_settings() -> void:
	# Arrange
	var screen: Control = _make_screen("settings")
	OS.low_processor_usage_mode = false
	var effects_saved: bool = screen._display.has_visual_effects_choice()

	# Act
	_enter_eco(screen)

	# Assert: shown
	assert_bool(screen._eco_screen.visible).is_true()
	assert_bool(screen._layout.visible).is_false()
	assert_bool(screen._save_screen.visible).is_false()
	assert_bool(screen._texts._enabled).is_false()
	assert_bool(OS.low_processor_usage_mode).is_equal(EcoMode.LOW_PROCESSOR)
	# Assert: saved, and what "Réglages" will say
	assert_bool(screen._display.has_visual_effects_choice()).is_equal(effects_saved)
	assert_bool(screen._visual_effects_on()).is_true()
	assert_bool(screen._display.keep_screen_on()).is_false()
	assert_bool(DisplaySettings.new(screen.settings_path).keep_screen_on()).is_false()
	assert_bool(DisplaySettings.new(screen.settings_path).has_visual_effects_choice()).is_equal(effects_saved)


func test_leaving_brings_everything_back() -> void:
	# Arrange
	var screen: Control = _make_screen("leave")
	OS.low_processor_usage_mode = false
	_enter_eco(screen)

	# Act: any press on the black screen
	screen._eco_screen._input(_press(InputEventScreenTouch.new()))

	# Assert
	assert_bool(screen._eco.is_active()).is_false()
	assert_bool(screen._eco_screen.visible).is_false()
	assert_bool(screen._layout.visible).is_true()
	assert_bool(screen._save_screen.visible).is_false()
	assert_bool(screen._texts._enabled).is_true()
	assert_bool(OS.low_processor_usage_mode).is_false()
	assert_int(screen.focus_behavior_recursive).is_equal(Control.FOCUS_BEHAVIOR_INHERITED)


func test_mode_is_not_kept_for_the_next_session() -> void:
	# Arrange: a session that ends in the economy mode
	var first: Control = _make_screen("session")
	_enter_eco(first)
	first._save()
	remove_child(first)

	# Act: the same files, loaded again
	var second: Control = (load(SCENE) as PackedScene).instantiate()
	_screens.append(second)
	second.save_game_path = first.save_game_path
	second.save_permanent_path = first.save_permanent_path
	second.settings_path = first.settings_path
	add_child(second)
	second.set_process(false)

	# Assert
	assert_bool(second._eco.is_active()).is_false()
	assert_bool(second._eco_screen.visible).is_false()
	assert_bool(second._layout.visible).is_true()


# --- The press that wakes -------------------------------------------------------------------------

func test_wake_press_is_followed_by_a_guard_on_every_press_and_release() -> void:
	# Arrange
	var screen: Control = _make_screen("guard")
	var touch_up: InputEventScreenTouch = InputEventScreenTouch.new()
	var key: InputEventKey = _press(InputEventKey.new())
	key.physical_keycode = KEY_1
	assert_bool(screen._swallow_wake_press(_press(InputEventMouseButton.new()))).is_false()
	_enter_eco(screen)

	# Act: the touch wakes; its release, its emulated click and a key follow at once
	screen._eco_screen._input(_press(InputEventScreenTouch.new()))

	# Assert: all dropped before any control; a movement is not
	assert_bool(screen._swallow_wake_press(touch_up)).is_true()
	assert_bool(screen._swallow_wake_press(_press(InputEventMouseButton.new()))).is_true()
	assert_bool(screen._swallow_wake_press(key)).is_true()
	assert_bool(screen._swallow_wake_press(InputEventMouseMotion.new())).is_false()


func test_wake_press_hits_nothing_and_buys_nothing() -> void:
	# Arrange
	var screen: Control = _make_screen("no_hit")
	_enter_eco(screen)
	var gold: String = screen._game.gold.to_decimal_string()
	var hp: String = screen._floors.current_hp().to_decimal_string()
	var levels: Dictionary = screen._game.companion_levels.duplicate()

	# Act: the press, through the viewport, where the monster and the buttons are
	var touch: InputEventScreenTouch = _press(InputEventScreenTouch.new())
	touch.position = screen._enemy.get_global_rect().get_center()
	get_viewport().push_input(touch)
	# And the finger leaves the screen: no press may stay held in the viewport after the test.
	var release: InputEventScreenTouch = InputEventScreenTouch.new()
	release.position = touch.position
	get_viewport().push_input(release)

	# Assert
	assert_bool(screen._eco.is_active()).is_false()
	assert_str(screen._floors.current_hp().to_decimal_string()).is_equal(hp)
	assert_str(screen._game.gold.to_decimal_string()).is_equal(gold)
	assert_dict(screen._game.companion_levels).is_equal(levels)


func test_keyboard_wake_shows_the_focus_on_the_gear() -> void:
	# Arrange: the mode was entered with a click
	var screen: Control = _make_screen("focus")
	screen._keyboard_used = false
	_enter_eco(screen)

	# Act
	screen._eco_screen._input(_press(InputEventKey.new()))

	# Assert
	assert_bool(screen._keyboard_used).is_true()
	assert_bool(screen._save_button.has_focus()).is_true()


# --- Quiet until the player is back ---------------------------------------------------------------

func test_lost_boss_behind_the_mode_shows_nothing_and_keeps_the_mode() -> void:
	# Arrange
	var screen: Control = _make_screen("boss")
	_enter_eco(screen)

	# Act
	screen._floors.boss_failed.emit(BOSS_STAGE, BOSS_STAGE - 1)

	# Assert: no window, the one-time hint kept for a failure the player sees
	assert_bool(screen._eco.is_active()).is_true()
	assert_bool(screen._offline_panel.visible).is_false()
	assert_bool(screen._boss_hint_label.visible).is_false()
	assert_bool(screen._permanent.boss_hint_shown).is_false()


func test_lost_boss_on_the_normal_screen_still_shows_its_hint() -> void:
	# Arrange
	var screen: Control = _make_screen("boss_normal")

	# Act
	screen._floors.boss_failed.emit(BOSS_STAGE, BOSS_STAGE - 1)

	# Assert: the control case of the test above
	assert_bool(screen._permanent.boss_hint_shown).is_true()


func test_loot_behind_the_mode_stays_a_dot() -> void:
	# Arrange
	var screen: Control = _make_screen("loot")
	_enter_eco(screen)

	# Act
	var item: Item = screen._inventory.on_boss_killed(BOSS_STAGE)

	# Assert
	assert_object(item).is_not_null()
	assert_bool(screen._loot_toast.visible).is_false()
	assert_bool(screen._dots.is_lit(ManagementTabs.Tab.INVENTORY)).is_true()


func test_loot_on_the_normal_screen_still_shows_its_message() -> void:
	# Arrange
	var screen: Control = _make_screen("loot_normal")

	# Act
	var item: Item = screen._inventory.on_boss_killed(BOSS_STAGE)

	# Assert: the control case of the test above
	assert_object(item).is_not_null()
	assert_bool(screen._loot_toast.visible).is_true()


func test_first_awakening_sentence_waits_for_the_player_and_is_only_then_marked_seen() -> void:
	# Arrange
	var screen: Control = _make_screen("awakening")
	_enter_eco(screen)

	# Act: an awakening behind the black screen
	screen._on_companion_awakened("scout")
	var seen_during: bool = screen._display.awakening_intro_seen()
	var shown_during: bool = screen._loot_toast.visible
	screen._eco_screen._input(_press(InputEventScreenTouch.new()))

	# Assert
	assert_bool(seen_during).is_false()
	assert_bool(shown_during).is_false()
	assert_bool(screen._display.awakening_intro_seen()).is_true()
	assert_bool(screen._loot_toast.visible).is_true()


func test_awakening_sentence_does_not_show_behind_a_hidden_tab() -> void:
	# Arrange: the mode is left because the tab was hidden
	var screen: Control = _make_screen("awakening_tab")
	_enter_eco(screen)
	screen._on_companion_awakened("scout")
	screen._tab_hidden = true

	# Act
	screen._leave_eco()
	var seen_hidden: bool = screen._display.awakening_intro_seen()
	screen._tab_hidden = false
	screen._show_waiting_awakening_intro()

	# Assert: kept for the return
	assert_bool(seen_hidden).is_false()
	assert_bool(screen._display.awakening_intro_seen()).is_true()
