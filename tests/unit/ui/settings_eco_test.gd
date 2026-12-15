extends GdUnitTestSuite
## Unit tests for what story 022 adds to "Réglages": the "Économie d'énergie" button, the "Écran
## allumé" switch in its four states, the screen that always opens scrolled to its top, and the
## choice kept in the settings file.
## Story: production/epics/idle-titans/story-022-wake-lock-eco-mode.md

const SCREEN_PATH: String = "res://src/ui/save_screen.tscn"
const SETTINGS_FILE: String = "settings_eco_test_settings.cfg"
const SETTINGS_PATH: String = "user://" + SETTINGS_FILE
## A short window: the content of "Réglages" is taller, so it scrolls.
const SHORT_WINDOW: Vector2 = Vector2(363, 420)

var _toggled: Array = []
var _eco_presses: Array[int] = [0]


func before_test() -> void:
	_toggled = []
	_eco_presses = [0]
	DirAccess.open("user://").remove(SETTINGS_FILE)


func after_test() -> void:
	DirAccess.open("user://").remove(SETTINGS_FILE)


func _make_screen() -> SaveScreen:
	var holder: Control = auto_free(Control.new())
	holder.size = SHORT_WINDOW
	add_child(holder)
	var screen: SaveScreen = (load(SCREEN_PATH) as PackedScene).instantiate()
	holder.add_child(screen)
	screen.setup("0.0.0")
	return screen


func _node(screen: SaveScreen, node_name: String) -> Control:
	return screen.find_child(node_name, true, false)


# --- "Économie d'énergie" -------------------------------------------------------------------------

func test_eco_button_is_the_first_action_under_the_version() -> void:
	# Arrange
	var screen: SaveScreen = _make_screen()
	var content: Control = _node(screen, "Content")

	# Act
	var names: PackedStringArray = PackedStringArray()
	for child: Node in content.get_children():
		names.append(child.name)

	# Assert: title, version, then the button with its help, before the first toggle
	assert_array(names.slice(0, 5)).is_equal(PackedStringArray(["Title", "VersionLabel", "EcoBox", "EffectsToggle", "WakeLockBox"]))
	var button: Button = _node(screen, "EcoButton")
	assert_str(button.text).is_equal("Économie d'énergie")
	assert_float(button.custom_minimum_size.y).is_greater_equal(50.0)
	assert_str((_node(screen, "EcoHelp") as Label).text).is_equal("Écran noir, le jeu continue.")


func test_eco_button_press_is_reported() -> void:
	# Arrange
	var screen: SaveScreen = _make_screen()
	screen.eco_requested.connect(func() -> void: _eco_presses[0] += 1)
	screen.open()

	# Act
	(_node(screen, "EcoButton") as Button).pressed.emit()

	# Assert: the root decides what happens, the screen itself stays as it is
	assert_int(_eco_presses[0]).is_equal(1)
	assert_bool(screen.visible).is_true()


# --- "Écran allumé" -------------------------------------------------------------------------------

func test_wake_lock_switch_reads_each_state_with_its_help(view: int, text: String, help: String, pressed: bool, disabled: bool, test_parameters := [
	[EcoMode.View.OFF, "Écran allumé : NON", "Sur OUI, l'écran ne se met pas en veille pendant le jeu.", false, false],
	[EcoMode.View.ON, "Écran allumé : OUI", "L'écran reste allumé tant que le jeu est affiché.", true, false],
	[EcoMode.View.REFUSED, "Écran allumé : NON", "Le téléphone a refusé. Vérifie l'économiseur de batterie, puis réessaie.", false, false],
	[EcoMode.View.UNSUPPORTED, "Écran allumé : indisponible", "Ce navigateur ne permet pas de garder l'écran allumé.", false, true],
]) -> void:
	# Arrange
	var screen: SaveScreen = _make_screen()
	screen.wake_lock_toggled.connect(func(enabled: bool) -> void: _toggled.append(enabled))
	var toggle: Button = _node(screen, "WakeLockToggle")

	# Act
	screen.set_wake_lock(view)

	# Assert: shown, never reported back
	assert_str(toggle.text).is_equal(text)
	assert_str((_node(screen, "WakeLockHelp") as Label).text).is_equal(help)
	assert_bool(toggle.button_pressed).is_equal(pressed)
	assert_bool(toggle.disabled).is_equal(disabled)
	assert_array(_toggled).is_empty()


func test_wake_lock_switch_sits_under_effects_at_50_units_or_more() -> void:
	# Arrange
	var screen: SaveScreen = _make_screen()

	# Act
	var toggle: Button = _node(screen, "WakeLockToggle")
	var box: Control = toggle.get_parent()

	# Assert
	assert_int(box.get_index()).is_equal(_node(screen, "EffectsToggle").get_index() + 1)
	assert_float(toggle.custom_minimum_size.y).is_greater_equal(50.0)


func test_wake_lock_press_is_reported_and_the_label_waits_for_the_root() -> void:
	# Arrange
	var screen: SaveScreen = _make_screen()
	screen.set_wake_lock(EcoMode.View.OFF)
	screen.wake_lock_toggled.connect(func(enabled: bool) -> void: _toggled.append(enabled))
	var toggle: Button = _node(screen, "WakeLockToggle")

	# Act
	toggle.button_pressed = true

	# Assert: the browser may refuse, so the text is still the one the root gave
	assert_array(_toggled).is_equal([true])
	assert_str(toggle.text).is_equal("Écran allumé : NON")


# --- Always opened at its top ---------------------------------------------------------------------

func test_settings_open_scrolled_to_the_top_in_a_short_window() -> void:
	# Arrange: the web shows "Plein écran" as well, which makes the screen taller still
	var screen: SaveScreen = _make_screen()
	screen.set_fullscreen(true, false)
	var scroll: ScrollContainer = _node(screen, "Content").get_parent() as ScrollContainer

	# Act
	screen.open()
	for frame in 4:
		await get_tree().process_frame

	# Assert: the content does not fit, the focus is on "Fermer", and the top is what shows
	assert_float(_node(screen, "Content").size.y).is_greater(scroll.size.y)
	assert_bool((_node(screen, "CloseButton") as Button).has_focus()).is_true()
	assert_int(scroll.scroll_vertical).is_equal(0)


func test_settings_open_at_the_top_again_after_being_scrolled_down() -> void:
	# Arrange
	var screen: SaveScreen = _make_screen()
	screen.set_fullscreen(true, false)
	var scroll: ScrollContainer = _node(screen, "Content").get_parent() as ScrollContainer
	screen.open()
	for frame in 4:
		await get_tree().process_frame
	scroll.scroll_vertical = 200
	assert_int(scroll.scroll_vertical).is_greater(0)
	screen.close()

	# Act
	screen.open()
	for frame in 4:
		await get_tree().process_frame

	# Assert
	assert_int(scroll.scroll_vertical).is_equal(0)


# --- The choice in the settings file --------------------------------------------------------------

func test_keep_screen_on_is_off_by_default() -> void:
	# Arrange, Act, Assert
	assert_bool(DisplaySettings.new(SETTINGS_PATH).keep_screen_on()).is_false()


func test_keep_screen_on_survives_a_reload() -> void:
	# Arrange
	var saved: bool = DisplaySettings.new(SETTINGS_PATH).set_keep_screen_on(true)

	# Act
	var reloaded: DisplaySettings = DisplaySettings.new(SETTINGS_PATH)

	# Assert: in the settings file, next to the other display choices, never in the save
	assert_bool(saved).is_true()
	assert_bool(reloaded.keep_screen_on()).is_true()
	assert_bool(GameState.new().to_dict().has("keep_screen_on")).is_false()
	assert_bool(PermanentState.new().to_dict().has("keep_screen_on")).is_false()


func test_malformed_keep_screen_on_counts_as_off() -> void:
	# Arrange
	var file: ConfigFile = ConfigFile.new()
	file.set_value(DisplaySettings.SECTION, DisplaySettings.KEY_KEEP_SCREEN_ON, "oui")
	file.save(SETTINGS_PATH)

	# Act, Assert
	assert_bool(DisplaySettings.new(SETTINGS_PATH).keep_screen_on()).is_false()
