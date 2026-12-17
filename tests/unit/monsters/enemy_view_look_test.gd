extends GdUnitTestSuite
## Unit tests for the look of the enemy on screen: a null look keeps the drawing, the ghost of a
## transition keeps the previous look, and the anchor and the click zone never follow the look (a
## picture replaced by a drawing included): displacement 0.00.
## Story: production/epics/idle-titans/story-021-monster-variety.md

const PICTURES: String = "res://tests/fixtures/monsters"
const BOX: Vector2 = Vector2(300.0, 300.0)

var _picture: MonsterCatalog.Look = MonsterCatalog.Look.new("chat_rond", "Boule de Poils", Color("#5A9BD0"), false, Vector2(10, 50))
var _drawing: MonsterCatalog.Look = MonsterCatalog.Look.new("chat_trapu", "Gros Matou", Color("#E0823A"), false, MonsterCatalog.NO_ANCHOR)
var _boss: MonsterCatalog.Look = MonsterCatalog.Look.new("boss_roi_matou", "Roi Matou", Color("#4A2A6B"), true, MonsterCatalog.NO_ANCHOR)


func _enemy() -> EnemyView:
	var art: MonsterArt = auto_free(MonsterArt.new())
	art.set_folder(PICTURES)
	add_child(art)
	var enemy: EnemyView = auto_free(EnemyView.new())
	add_child(enemy)
	enemy.size = BOX
	enemy.set_monster_art(art)
	return enemy


func test_null_look_keeps_the_look_on_screen() -> void:
	var enemy: EnemyView = _enemy()
	enemy.set_stage(1, false, _drawing)
	enemy.set_stage(2, false, null)
	assert_object(enemy.shown_look()).is_same(_drawing)


func test_ghost_keeps_the_previous_look() -> void:
	var enemy: EnemyView = _enemy()
	enemy.set_stage(1, false, _picture)
	enemy.set_stage(2, false, _drawing)
	assert_object(enemy.shown_look()).is_same(_drawing)
	assert_object(enemy.shown_ghost_look()).is_same(_picture)


func test_without_transition_there_is_no_ghost() -> void:
	var enemy: EnemyView = _enemy()
	enemy.set_transition_enabled(false)
	enemy.set_stage(1, false, _picture)
	enemy.set_stage(2, false, _drawing)
	assert_object(enemy.shown_ghost_look()).is_null()


func test_anchor_and_click_zone_never_move_with_the_look() -> void:
	var enemy: EnemyView = _enemy()
	enemy.set_stage(1, false, _picture)
	var anchor: Vector2 = enemy.anchor_global()
	var radius: float = enemy.hit_radius()
	# Picture to drawing, drawing to picture, and a null look.
	for look: MonsterCatalog.Look in [_drawing, _picture, null]:
		enemy.set_stage(2, false, look)
		assert_float(enemy.anchor_global().distance_to(anchor)).is_equal(0.0)
		assert_float(enemy.hit_radius()).is_equal(radius)


func test_click_zone_follows_the_boss_flag_not_the_look() -> void:
	var enemy: EnemyView = _enemy()
	enemy.set_stage(10, true, _boss)
	var boss_radius: float = enemy.hit_radius()
	# Under the floor of the cadence the look stays, but the enemy is no longer a boss.
	enemy.set_stage(9, false, null)
	assert_float(enemy.hit_radius()).is_less(boss_radius)
	assert_float(enemy.hit_radius()).is_equal(EnemyView.BODY_RADIUS * enemy.box_scale())


func test_box_pixels_ignore_the_hit_squash() -> void:
	# A layout during a hit must not see a smaller box: every look would be painted again (story
	# 021, frames of 35 to 70 ms with the processor slowed 4 times, portrait).
	var enemy: EnemyView = _enemy()
	var unsquashed: float = enemy.box_pixels()
	enemy.play_hit()
	assert_float(enemy.scale.x).is_less(1.0)
	assert_float(enemy.box_pixels()).is_equal_approx(unsquashed, 0.001)
