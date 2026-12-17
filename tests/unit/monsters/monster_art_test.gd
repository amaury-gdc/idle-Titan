extends GdUnitTestSuite
## Unit tests for the slot of each monster picture: the same MonsterArt, pointed at a folder that
## holds an imported monster_chat_rond.png and at one that holds none, gives the image in the first
## case and the stand-in drawing in the second, with no other change. Also the placement of a
## picture in the monster box, and the size of a painted look.
## Story: production/epics/idle-titans/story-021-monster-variety.md

## Holds monster_chat_rond.png (64 px, a square with a transparent border) and its .import.
const WITH_FILE: String = "res://tests/fixtures/monsters"
## A folder that exists but holds no monster picture (only the folder above).
const WITHOUT_FILE: String = "res://tests/fixtures"
const FIXTURE_PIXELS: float = 64.0

var _look: MonsterCatalog.Look = MonsterCatalog.Look.new("chat_rond", "Boule de Poils", Color("#5A9BD0"), false, MonsterCatalog.NO_ANCHOR)
var _other: MonsterCatalog.Look = MonsterCatalog.Look.new("chat_trapu", "Gros Matou", Color("#E0823A"), false, MonsterCatalog.NO_ANCHOR)


func _art(folder: String) -> MonsterArt:
	var art: MonsterArt = auto_free(MonsterArt.new())
	art.set_folder(folder)
	return art


func test_slot_path_is_monster_id_png_in_the_folder() -> void:
	assert_str(MonsterArt.image_path(MonsterArt.DEFAULT_FOLDER, "chat_rond")).is_equal("res://assets/art/monsters/monster_chat_rond.png")


func test_with_a_file_the_picture_replaces_the_drawing() -> void:
	var art: MonsterArt = _art(WITH_FILE)
	assert_bool(art.has_image("chat_rond")).is_true()
	var texture: Texture2D = art.texture_for(_look)
	assert_object(texture).is_not_null()
	assert_str(texture.resource_path).is_equal(WITH_FILE + "/monster_chat_rond.png")
	assert_object(texture.get_size()).is_equal(Vector2(FIXTURE_PIXELS, FIXTURE_PIXELS))


func test_without_a_file_the_drawing_is_used() -> void:
	var art: MonsterArt = _art(WITHOUT_FILE)
	assert_bool(art.has_image("chat_rond")).is_false()
	assert_object(art.image_for(_look)).is_null()
	# Not painted yet: EnemyView draws the shapes straight.
	assert_object(art.texture_for(_look)).is_null()


func test_a_look_without_its_own_file_keeps_the_drawing_next_to_one_that_has_it() -> void:
	var art: MonsterArt = _art(WITH_FILE)
	assert_bool(art.has_image("chat_rond")).is_true()
	assert_bool(art.has_image("chat_trapu")).is_false()


func test_a_picture_is_never_painted() -> void:
	var with_file: MonsterArt = _art(WITH_FILE)
	add_child(with_file)
	with_file.prepare([_look, _other], 132.0)
	assert_int(with_file.painted_count()).is_equal(1)
	var without_file: MonsterArt = _art(WITHOUT_FILE)
	add_child(without_file)
	without_file.prepare([_look, _other], 132.0)
	assert_int(without_file.painted_count()).is_equal(2)


func test_prepare_frees_the_looks_no_longer_listed() -> void:
	var art: MonsterArt = _art(WITHOUT_FILE)
	add_child(art)
	art.prepare([_look, _other], 132.0)
	art.prepare([_other], 132.0)
	assert_int(art.painted_count()).is_equal(1)


func test_a_look_being_painted_has_no_texture_yet() -> void:
	# The frame it is painted in: EnemyView draws its shapes straight.
	var art: MonsterArt = _art(WITHOUT_FILE)
	add_child(art)
	art.prepare([_look], 132.0)
	assert_object(art.texture_for(_look)).is_null()


func test_picture_fills_the_box_width_centered_by_default() -> void:
	var rect: Rect2 = MonsterArt.texture_rect(Vector2(512, 512), MonsterCatalog.NO_ANCHOR)
	assert_object(rect).is_equal(Rect2(-150, -150, 300, 300))


func test_picture_anchor_sits_on_the_center_of_the_monster() -> void:
	var rect: Rect2 = MonsterArt.texture_rect(Vector2(512, 512), Vector2(256, 320))
	var units: float = MonsterShapes.UNITS / 512.0
	assert_vector(rect.position).is_equal_approx(-Vector2(256, 320) * units, Vector2.ONE * 0.001)
	assert_vector(rect.size).is_equal_approx(Vector2(300, 300), Vector2.ONE * 0.001)


func test_painted_side_is_twice_the_screen_box_within_its_bounds() -> void:
	assert_int(MonsterArt.cell_pixels(132.0)).is_equal(264)
	assert_int(MonsterArt.cell_pixels(900.0)).is_equal(MonsterArt.MAX_CELL_PIXELS)
	assert_int(MonsterArt.cell_pixels(1.0)).is_equal(MonsterArt.MIN_CELL_PIXELS)


func test_all_painted_looks_stay_under_32_mib_on_the_largest_screen() -> void:
	# The 11 looks of the real file, on the largest box (MAX_BOX at 2 screen pixels per unit).
	for count: int in [1, 11, 40]:
		var cell: float = float(MonsterArt.cell_pixels(EnemyView.MAX_BOX * 2.0, count))
		assert_float(cell * cell * 4.0 * float(count)).override_failure_message("%d looks" % count).is_less_equal(32.0 * 1024.0 * 1024.0)
