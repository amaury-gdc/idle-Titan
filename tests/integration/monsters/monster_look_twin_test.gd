extends GdUnitTestSuite
## Story 021, on the real main screen (its scene and its script, on the real data files): the looks
## of the monsters are cosmetic. Two games, same seeds, same frames, same clicks: one draws a look
## for each enemy on the real catalog, the other never draws (a window of one monster). HP, gold,
## damage, loot, the click zone and what is saved come out the same, to the unit. The twin draws
## many looks while the other draws none, so a look that touched the loot or the critical-hit dice
## would split them (seen failing with the looks wired to the loot die).
## Each screen gets save and settings files of its own, removed after the test.
## Story: production/epics/idle-titans/story-021-monster-variety.md

const SCENE: String = "res://src/ui/main_screen.tscn"
const REAL_FILE: String = "res://assets/data/monster_appearances.json"
const FILE_PREFIX: String = "monster_look_twin_test_"
const FRAME: float = 1.0 / 60.0
## Three simulated minutes, a click every few frames.
const FRAMES: int = 10800
const CLICK_EVERY_FRAMES: int = 6
const LOOT_SEED: int = 7
const CRIT_SEED: int = 8
const STARTING_GOLD: String = "100000000"
const SCOUT_LEVELS: int = 60

var _content_scale_at_start: Vector2i = Vector2i.ZERO
var _had_shape_meta: bool = false
var _screens: Array[Control] = []


func before_test() -> void:
	_content_scale_at_start = get_window().content_scale_size
	_had_shape_meta = get_window().has_meta(&"adaptive_shape")


func after_test() -> void:
	for screen: Control in _screens:
		if is_instance_valid(screen):
			screen.free()
	_screens.clear()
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


# A main screen on a new game, the dice seeded, the looks timed by [param clock] on [param catalog],
# and no frame of its own: the test feeds them.
func _make_screen(tag: String, catalog: MonsterCatalog, clock: Array, look_seed: int) -> Control:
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
	screen._look_rng.seed = look_seed
	screen._monster_looks = screen._make_monster_looks(catalog, func() -> float: return clock[0])
	screen._game.gold = BigNumber.from_string(STARTING_GOLD)
	screen._companions.buy_levels("scout", SCOUT_LEVELS)
	screen._floors.set_auto_challenge(true)
	return screen


func _single_look_catalog() -> MonsterCatalog:
	var data: Dictionary = DataLoader.load_json(REAL_FILE)
	data["window_size"] = 1
	return MonsterCatalog.parse(data)


func test_looks_change_nothing_the_game_counts_or_saves() -> void:
	# Arrange: the same game twice; only the looks differ
	var clock: Array = [0.0]
	var varied: Control = _make_screen("varied", MonsterCatalog.parse(DataLoader.load_json(REAL_FILE)), clock, 1)
	var plain: Control = _make_screen("plain", _single_look_catalog(), clock, 2)
	var looks: Dictionary = {varied: {}, plain: {}}
	var bosses: Dictionary = {varied: 0, plain: 0}
	for screen: Control in [varied, plain]:
		screen._floors.boss_killed.connect(func(_stage: int) -> void: bosses[screen] += 1)
	var anchor_at_start: Vector2 = varied._enemy.anchor_global()
	var anchor_moved: float = 0.0

	# Act: the same frames and clicks, in step, the clock of the looks moving with them
	for frame in FRAMES:
		clock[0] += FRAME
		for screen: Control in [varied, plain]:
			if frame % CLICK_EVERY_FRAMES == 0:
				screen._on_enemy_clicked()
			screen._process(FRAME)
			var look: MonsterCatalog.Look = screen._enemy.shown_look()
			looks[screen][look.id] = true
		anchor_moved = maxf(anchor_moved, varied._enemy.anchor_global().distance_to(anchor_at_start))

	# Assert: the looks differed, the game did not
	assert_int(bosses[varied]).is_greater(0)
	assert_int((looks[varied] as Dictionary).size()).is_greater(3)
	assert_int((looks[plain] as Dictionary).size()).is_less((looks[varied] as Dictionary).size())
	assert_dict(_without_time(varied._game.to_dict())).is_equal(_without_time(plain._game.to_dict()))
	assert_dict(varied._permanent.to_dict()).is_equal(plain._permanent.to_dict())
	assert_str(varied._floors.current_hp().to_decimal_string()).is_equal(plain._floors.current_hp().to_decimal_string())
	assert_str(varied._floors.click_damage().to_decimal_string()).is_equal(plain._floors.click_damage().to_decimal_string())
	assert_int(varied._inventory.bag().size()).is_equal(plain._inventory.bag().size())
	assert_float(varied._enemy.hit_radius()).is_equal(plain._enemy.hit_radius())
	# The two screens are laid out apart in the test window: each anchor is checked against itself.
	assert_float(anchor_moved).is_equal(0.0)


func test_save_holds_no_look() -> void:
	var clock: Array = [0.0]
	var screen: Control = _make_screen("save", MonsterCatalog.parse(DataLoader.load_json(REAL_FILE)), clock, 1)
	var saved: String = JSON.stringify(screen._game.to_dict()) + JSON.stringify(screen._permanent.to_dict())
	for look: MonsterCatalog.Look in screen._monster_catalog.monsters() + screen._monster_catalog.bosses():
		assert_str(saved).not_contains(look.id)


func test_the_name_never_takes_a_tap_meant_for_the_monster() -> void:
	# Arrange: the real screen laid out, the name shown, then see-through (a boss fight hides it by
	# its alpha, and a see-through Control still takes taps unless it ignores the mouse).
	var clock: Array = [0.0]
	var screen: Control = _make_screen("tap", MonsterCatalog.parse(DataLoader.load_json(REAL_FILE)), clock, 1)
	await get_tree().process_frame
	await get_tree().process_frame
	var enemy: EnemyView = screen._enemy
	var label: Label = screen._monster_name
	var taps: Array = [0]
	enemy.clicked.connect(func() -> void: taps[0] += 1)
	var center: Vector2 = enemy.anchor_global()
	# First guard: the monster comes after the name in the scene, so it is above it.
	assert_int(enemy.get_index()).is_greater(label.get_index())
	# Second guard, tried alone: the name laid over the center of the monster and raised above it.
	# Only its mouse filter can let the tap through (seen failing with MOUSE_FILTER_STOP).
	label.get_parent().move_child(label, -1)
	label.global_position = center - label.size / 2.0
	assert_bool(label.get_global_rect().has_point(center)).is_true()

	# Act and assert: each tap reaches the monster, name shown or see-through
	assert_int(label.mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)
	var expected: int = 0
	for alpha: float in [1.0, 0.0]:
		label.self_modulate.a = alpha
		_tap(center)
		expected += 1
		assert_int(taps[0]).override_failure_message("name alpha %s" % alpha).is_equal(expected)


# A left press and release at [param point] (global), from a mouse (not the touch emulation).
func _tap(point: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.device = 1
		event.position = point
		event.global_position = point
		get_viewport().push_input(event)


# The game state but the time it was saved at, which the two screens take from the wall clock.
func _without_time(state: Dictionary) -> Dictionary:
	state.erase("last_saved_unix")
	return state
