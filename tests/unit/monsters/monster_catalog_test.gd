extends GdUnitTestSuite
## Unit tests for the looks of the monsters: the validation of monster_appearances.json (and the real
## file), the lists by stage and zone, the boss of each zone, the draw (one die at most, never the
## look on screen) and the cadence of MonsterSequence on an injected clock.
## Story: production/epics/idle-titans/story-021-monster-variety.md

const REAL_FILE: String = "res://assets/data/monster_appearances.json"
## Stages checked against the real file: well past the end of both lists.
const LAST_CHECKED_STAGE: int = 500
const MIN_SECONDS: float = 0.6


# A valid file of [param monster_count] monsters and [param boss_count] bosses, ids m0, m1… and b0…
func _data(monster_count: int, boss_count: int, window: int = 3) -> Dictionary:
	var monsters: Array = []
	for i in monster_count:
		monsters.append({"id": "m%d" % i, "name": "Monstre %d" % i, "color": "#808080"})
	var bosses: Array = []
	for i in boss_count:
		bosses.append({"id": "b%d" % i, "name": "Boss %d" % i, "color": "#404040"})
	return {
		"schema_version": 1, "zone_size": 10, "window_size": window, "appearance_min_seconds": MIN_SECONDS,
		"zone_tints": ["#111111", "#222222"], "monsters": monsters, "bosses": bosses,
	}


func _ids(looks: Array) -> PackedStringArray:
	var ids: PackedStringArray = PackedStringArray()
	for look: MonsterCatalog.Look in looks:
		ids.append(look.id)
	return ids


# A die that returns [param value] and counts its calls in [param calls] (a one-cell array).
func _die(value: float, calls: Array) -> Callable:
	return func() -> float:
		calls[0] += 1
		return value


# --- The real file ---------------------------------------------------------------------------------

func test_real_file_has_no_problem() -> void:
	var catalog: MonsterCatalog = MonsterCatalog.parse(DataLoader.load_json(REAL_FILE))
	assert_array(Array(catalog.problems())).is_empty()


func test_real_file_covers_every_stage_with_two_monsters_and_a_boss() -> void:
	var catalog: MonsterCatalog = MonsterCatalog.parse(DataLoader.load_json(REAL_FILE))
	assert_int(catalog.bosses().size()).is_greater_equal(2)
	for stage in range(1, LAST_CHECKED_STAGE + 1):
		assert_int(catalog.monsters_for_stage(stage).size()).override_failure_message("stage %d" % stage).is_greater_equal(2)
		assert_object(catalog.boss_for_stage(stage)).is_not_null()


func test_real_file_has_seven_drawn_monsters_and_four_drawn_bosses() -> void:
	var catalog: MonsterCatalog = MonsterCatalog.parse(DataLoader.load_json(REAL_FILE))
	assert_array(Array(_ids(catalog.monsters()))).is_equal(Array(MonsterShapes.MONSTER_IDS))
	assert_array(Array(_ids(catalog.bosses()))).is_equal(Array(MonsterShapes.BOSS_IDS))


# --- Validation -------------------------------------------------------------------------------------

func test_missing_file_gives_the_built_in_looks() -> void:
	var catalog: MonsterCatalog = MonsterCatalog.parse(null)
	assert_int(catalog.problems().size()).is_equal(1)
	assert_int(catalog.monsters().size()).is_equal((MonsterCatalog.DEFAULT_DATA["monsters"] as Array).size())
	assert_int(catalog.bosses().size()).is_equal((MonsterCatalog.DEFAULT_DATA["bosses"] as Array).size())


func test_built_in_boss_comes_back_even_when_a_monster_took_its_id() -> void:
	# A file whose monster wears the id of the built-in boss, and no valid boss: the game still has
	# a boss (no modulo by zero at the first boss stage).
	var data: Dictionary = _data(3, 0)
	var boss_id: String = (MonsterCatalog.DEFAULT_DATA["bosses"] as Array)[0]["id"]
	(data["monsters"] as Array)[0]["id"] = boss_id
	var catalog: MonsterCatalog = MonsterCatalog.parse(data)
	assert_int(catalog.bosses().size()).is_equal((MonsterCatalog.DEFAULT_DATA["bosses"] as Array).size())
	var boss: MonsterCatalog.Look = catalog.boss_for_stage(10)
	assert_object(boss).is_not_null()
	assert_str(boss.id).is_not_equal(boss_id)


func test_other_schema_version_gives_the_built_in_looks() -> void:
	var data: Dictionary = _data(5, 2)
	data["schema_version"] = 2
	var catalog: MonsterCatalog = MonsterCatalog.parse(data)
	assert_int(catalog.problems().size()).is_equal(1)
	assert_str(catalog.monsters()[0].id).is_equal("chat_rond")


func test_bad_scalars_take_their_defaults_with_a_problem_each() -> void:
	var data: Dictionary = _data(5, 2)
	data["zone_size"] = 0
	data["window_size"] = 2.5
	data["appearance_min_seconds"] = "vite"
	var catalog: MonsterCatalog = MonsterCatalog.parse(data)
	assert_int(catalog.problems().size()).is_equal(3)
	assert_int(catalog.zone_size()).is_equal(10)
	assert_float(catalog.appearance_min_seconds()).is_equal(0.6)
	assert_int(catalog.monsters_for_stage(1).size()).is_equal(3)


func test_bad_entries_are_dropped_and_the_rest_kept() -> void:
	var data: Dictionary = _data(3, 1)
	(data["monsters"] as Array).append({"id": "Majuscule", "name": "x", "color": "#808080"})
	(data["monsters"] as Array).append({"id": "sans_nom", "name": "  ", "color": "#808080"})
	(data["monsters"] as Array).append({"id": "m0", "name": "double", "color": "#808080"})
	(data["monsters"] as Array).append("pas un objet")
	(data["bosses"] as Array).append({"id": "m1", "name": "id déjà pris par un monstre", "color": "#404040"})
	var catalog: MonsterCatalog = MonsterCatalog.parse(data)
	assert_int(catalog.problems().size()).is_equal(5)
	assert_array(Array(_ids(catalog.monsters()))).is_equal(["m0", "m1", "m2"])
	assert_array(Array(_ids(catalog.bosses()))).is_equal(["b0"])


func test_bad_colour_and_anchor_keep_the_entry_with_defaults() -> void:
	var data: Dictionary = _data(2, 1)
	(data["monsters"] as Array)[0]["color"] = "bleu"
	(data["monsters"] as Array)[0]["anchor"] = [10]
	(data["monsters"] as Array)[1]["anchor"] = [256, 300]
	var catalog: MonsterCatalog = MonsterCatalog.parse(data)
	assert_int(catalog.problems().size()).is_equal(2)
	assert_object(catalog.monsters()[0].color).is_equal(MonsterCatalog.DEFAULT_COLOR)
	assert_object(catalog.monsters()[0].anchor).is_equal(MonsterCatalog.NO_ANCHOR)
	assert_object(catalog.monsters()[1].anchor).is_equal(Vector2(256, 300))


func test_empty_lists_fall_back_and_never_leave_a_stage_empty() -> void:
	var data: Dictionary = _data(0, 0)
	data["zone_tints"] = []
	var catalog: MonsterCatalog = MonsterCatalog.parse(data)
	assert_int(catalog.problems().size()).is_equal(3)
	for stage: int in [1, 10, 11, 999]:
		assert_int(catalog.monsters_for_stage(stage).size()).is_greater_equal(1)
		assert_object(catalog.boss_for_stage(stage)).is_not_null()
	assert_object(catalog.zone_tint(1)).is_equal(Color.html("#6FA8DC"))


# --- Zones ------------------------------------------------------------------------------------------

func test_zone_offers_a_sliding_window_of_three_modulo_the_list() -> void:
	var catalog: MonsterCatalog = MonsterCatalog.parse(_data(7, 4))
	assert_array(Array(_ids(catalog.monsters_for_stage(1)))).is_equal(["m0", "m1", "m2"])
	assert_array(Array(_ids(catalog.monsters_for_stage(10)))).is_equal(["m0", "m1", "m2"])
	assert_array(Array(_ids(catalog.monsters_for_stage(11)))).is_equal(["m1", "m2", "m3"])
	assert_array(Array(_ids(catalog.monsters_for_stage(61)))).is_equal(["m6", "m0", "m1"])
	assert_array(Array(_ids(catalog.monsters_for_stage(71)))).is_equal(["m0", "m1", "m2"])


func test_window_longer_than_the_list_never_repeats_a_monster() -> void:
	var catalog: MonsterCatalog = MonsterCatalog.parse(_data(2, 1))
	assert_array(Array(_ids(catalog.monsters_for_stage(1)))).is_equal(["m0", "m1"])
	assert_array(Array(_ids(catalog.monsters_for_stage(11)))).is_equal(["m1", "m0"])


func test_boss_is_fixed_by_zone_and_cycles() -> void:
	var catalog: MonsterCatalog = MonsterCatalog.parse(_data(7, 4))
	assert_str(catalog.boss_for_stage(10).id).is_equal("b0")
	assert_str(catalog.boss_for_stage(9).id).is_equal("b0")
	assert_str(catalog.boss_for_stage(20).id).is_equal("b1")
	assert_str(catalog.boss_for_stage(50).id).is_equal("b0")
	assert_bool(catalog.boss_for_stage(20).is_boss).is_true()


func test_zone_tints_go_in_turn() -> void:
	var catalog: MonsterCatalog = MonsterCatalog.parse(_data(7, 4))
	assert_object(catalog.zone_tint(5)).is_equal(Color.html("#111111"))
	assert_object(catalog.zone_tint(15)).is_equal(Color.html("#222222"))
	assert_object(catalog.zone_tint(25)).is_equal(Color.html("#111111"))


# --- The draw ---------------------------------------------------------------------------------------

func test_pick_never_shows_the_look_on_screen_again() -> void:
	var catalog: MonsterCatalog = MonsterCatalog.parse(_data(7, 4))
	var current: MonsterCatalog.Look = catalog.monsters()[1]
	for value: float in [0.0, 0.25, 0.5, 0.75, 0.999999, 1.0]:
		var look: MonsterCatalog.Look = catalog.pick(1, false, current, func() -> float: return value)
		assert_str(look.id).override_failure_message("die %s" % value).is_not_equal("m1")
		assert_bool(["m0", "m2"].has(look.id)).is_true()


func test_pick_die_at_zero_and_one_gives_the_first_and_last_candidate() -> void:
	var catalog: MonsterCatalog = MonsterCatalog.parse(_data(7, 4))
	assert_str(catalog.pick(1, false, null, func() -> float: return 0.0).id).is_equal("m0")
	assert_str(catalog.pick(1, false, null, func() -> float: return 1.0).id).is_equal("m2")


func test_pick_calls_the_die_once_with_two_candidates_or_more() -> void:
	var catalog: MonsterCatalog = MonsterCatalog.parse(_data(7, 4))
	var calls: Array = [0]
	catalog.pick(1, false, catalog.monsters()[0], _die(0.5, calls))
	assert_int(calls[0]).is_equal(1)


func test_pick_single_candidate_takes_no_die() -> void:
	# A window of 2 with the look on screen in it leaves one candidate; a window of 1 repeats.
	var calls: Array = [0]
	var two: MonsterCatalog = MonsterCatalog.parse(_data(7, 4, 2))
	assert_str(two.pick(1, false, two.monsters()[0], _die(0.5, calls)).id).is_equal("m1")
	var one: MonsterCatalog = MonsterCatalog.parse(_data(7, 4, 1))
	assert_str(one.pick(1, false, one.monsters()[0], _die(0.5, calls)).id).is_equal("m0")
	assert_int(calls[0]).is_equal(0)


func test_pick_on_a_boss_stage_gives_the_boss_without_a_die() -> void:
	var catalog: MonsterCatalog = MonsterCatalog.parse(_data(7, 4))
	var calls: Array = [0]
	assert_str(catalog.pick(30, true, catalog.monsters()[2], _die(0.5, calls)).id).is_equal("b2")
	assert_int(calls[0]).is_equal(0)


# --- The cadence ------------------------------------------------------------------------------------

# A sequence on the catalog of [param data], the die at [param die], the clock read from
# [param clock] (a one-cell array the test moves).
func _sequence(data: Dictionary, clock: Array, die: float = 0.0) -> MonsterSequence:
	return MonsterSequence.new(MonsterCatalog.parse(data), func() -> float: return die, func() -> float: return clock[0])


func test_first_enemy_always_gets_a_look() -> void:
	# A new game, or a game loaded from a save: nothing of the look was saved.
	var clock: Array = [0.0]
	var sequence: MonsterSequence = _sequence(_data(7, 4), clock)
	assert_str(sequence.next(1, false).id).is_equal("m0")


func test_look_changes_at_most_every_min_seconds() -> void:
	# From 0: the floor itself is then exact in floating point.
	var clock: Array = [0.0]
	var sequence: MonsterSequence = _sequence(_data(7, 4), clock)
	var first: MonsterCatalog.Look = sequence.next(1, false)
	clock[0] = MIN_SECONDS - 0.01
	assert_object(sequence.next(2, false)).is_null()
	assert_object(sequence.current()).is_same(first)
	clock[0] = MIN_SECONDS
	var second: MonsterCatalog.Look = sequence.next(3, false)
	assert_object(second).is_not_null()
	assert_object(second).is_not_same(first)


func test_several_kills_in_one_frame_change_the_look_once() -> void:
	var clock: Array = [5.0]
	var sequence: MonsterSequence = _sequence(_data(7, 4), clock)
	sequence.next(1, false)
	clock[0] = 6.0
	assert_object(sequence.next(2, false)).is_not_null()
	assert_object(sequence.next(3, false)).is_null()
	assert_object(sequence.next(4, false)).is_null()


func test_farm_respawns_change_the_look_once_the_floor_has_passed() -> void:
	# Farm mode: the same stage again and again.
	var clock: Array = [0.0]
	var sequence: MonsterSequence = _sequence(_data(7, 4), clock, 0.99)
	var seen: Dictionary = {}
	var previous: MonsterCatalog.Look = sequence.next(9, false)
	for i in 10:
		# Just past the floor: added ten times, the floor alone drifts in floating point.
		clock[0] += MIN_SECONDS + 0.01
		var look: MonsterCatalog.Look = sequence.next(9, false)
		assert_object(look).is_not_null()
		assert_object(look).is_not_same(previous)
		seen[look.id] = true
		previous = look
	assert_int(seen.size()).is_greater_equal(2)


func test_boss_comes_in_and_goes_out_without_waiting() -> void:
	var clock: Array = [0.0]
	var sequence: MonsterSequence = _sequence(_data(7, 4), clock)
	sequence.next(9, false)
	var boss: MonsterCatalog.Look = sequence.next(10, true)
	assert_str(boss.id).is_equal("b0")
	# The boss lost or abandoned: back to stage 9 in farm mode, in the same frame.
	var after: MonsterCatalog.Look = sequence.next(9, false)
	assert_object(after).is_not_null()
	assert_bool(after.is_boss).is_false()


func test_same_boss_after_a_failed_fight() -> void:
	var clock: Array = [0.0]
	var sequence: MonsterSequence = _sequence(_data(7, 4), clock)
	var first: MonsterCatalog.Look = sequence.next(20, true)
	clock[0] = 10.0
	sequence.next(19, false)
	clock[0] = 20.0
	assert_object(sequence.next(20, true)).is_same(first)


func test_zone_change_drops_a_look_the_new_zone_does_not_offer_at_once() -> void:
	var clock: Array = [0.0]
	var sequence: MonsterSequence = _sequence(_data(7, 4), clock)
	assert_str(sequence.next(10, false).id).is_equal("m0")
	# Stage 11 offers m1, m2, m3: m0 leaves even under the floor.
	var look: MonsterCatalog.Look = sequence.next(11, false)
	assert_object(look).is_not_null()
	assert_bool(["m1", "m2", "m3"].has(look.id)).is_true()


func test_single_monster_list_keeps_its_look_and_never_changes_it() -> void:
	var clock: Array = [0.0]
	var sequence: MonsterSequence = _sequence(_data(7, 4, 1), clock)
	assert_str(sequence.next(1, false).id).is_equal("m0")
	clock[0] = 10.0
	assert_object(sequence.next(2, false)).is_null()
