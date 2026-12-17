extends GdUnitTestSuite
## Unit tests for the name of the monster: it shares the timer band above the HP bar (no size of the
## screen changes for it), every name of the real file fits that band whole at 16 u, at 844x390 and at
## 320x568, the boss marking "BOSS · <name>" fits next to the seconds, and the portrait panel keeps
## its rows of companions at 320x568 (computed from AdaptiveLayout, not written by hand).
## Story: production/epics/idle-titans/story-021-monster-variety.md

const REAL_FILE: String = "res://assets/data/monster_appearances.json"
const THEME: String = "res://src/ui/main_theme.tres"
const PORTRAIT: AdaptiveLayout.Shape = AdaptiveLayout.Shape.PORTRAIT
const LANDSCAPE: AdaptiveLayout.Shape = AdaptiveLayout.Shape.LANDSCAPE
const NAME_FONT_SIZE: int = 16
## Outline of the name and of the boss marking, in units (outline_size in the scenes).
const OUTLINE: float = 6.0
## Room the boss timer keeps on each side of its two labels (their offsets in boss_timer.tscn).
const TIMER_SIDE: float = 8.0
## The longest countdown the band shows next to the marking.
const LONGEST_SECONDS: String = "60 s"
## The longest name the design allows (design/monster-variety.md, "Nom").
const MAX_NAME_WIDTH: float = 191.0
## Left column of an 844x390 phone in landscape (959x443 u, story 019b lot 9).
const LANDSCAPE_844: Vector2 = Vector2(411.0, 391.0)
const PHONE_320: Vector2 = Vector2(320.0, 568.0)


func _font() -> Font:
	var theme: Theme = load(THEME)
	return theme.default_font if theme.default_font != null else ThemeDB.fallback_font


func _width(text: String) -> float:
	return _font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_FONT_SIZE).x + OUTLINE


func _names() -> PackedStringArray:
	var catalog: MonsterCatalog = MonsterCatalog.parse(DataLoader.load_json(REAL_FILE))
	var names: PackedStringArray = PackedStringArray()
	for look: MonsterCatalog.Look in catalog.monsters() + catalog.bosses():
		names.append(look.name)
	return names


# The timer band of the two sizes of the criterion.
func _bands() -> Dictionary:
	var portrait_logical: Vector2 = AdaptiveLayout.logical_size(PHONE_320, PORTRAIT)
	var portrait_scene: float = AdaptiveLayout.portrait_scene(portrait_logical.y)
	var portrait_zone: Vector2 = Vector2(floorf(portrait_logical.x), AdaptiveLayout.portrait_game_height(portrait_scene))
	return {
		"844x390": GameZone.blocks(LANDSCAPE, LANDSCAPE_844, 0.0)["timer"],
		"320x568": GameZone.blocks(PORTRAIT, portrait_zone, portrait_scene)["timer"],
	}


func test_every_name_fits_the_band_whole_at_844x390_and_320x568() -> void:
	var bands: Dictionary = _bands()
	for size: String in bands:
		var band: Rect2 = bands[size]
		for monster_name: String in _names():
			assert_float(_width(monster_name)).override_failure_message("%s at %s" % [monster_name, size]).is_less_equal(band.size.x)


func test_every_name_stays_under_the_width_of_the_design() -> void:
	for monster_name: String in _names():
		assert_float(_width(monster_name)).override_failure_message(monster_name).is_less_equal(MAX_NAME_WIDTH)


func test_boss_marking_fits_beside_the_seconds() -> void:
	var catalog: MonsterCatalog = MonsterCatalog.parse(DataLoader.load_json(REAL_FILE))
	var bands: Dictionary = _bands()
	for size: String in bands:
		var band: Rect2 = bands[size]
		for boss: MonsterCatalog.Look in catalog.bosses():
			var used: float = _width("BOSS · " + boss.name) + _width(LONGEST_SECONDS) + TIMER_SIDE * 2.0
			assert_float(used).override_failure_message("%s at %s" % [boss.name, size]).is_less_equal(band.size.x)


func test_name_band_holds_a_16_unit_text() -> void:
	# The band is 22 u: a 16 u text, centered; its line of 23 u (outline room) overflows by 1 u, as
	# the seconds of the boss timer always did in the same band.
	var bands: Dictionary = _bands()
	for size: String in bands:
		assert_float((bands[size] as Rect2).size.y).override_failure_message(size).is_greater_equal(float(NAME_FONT_SIZE))


func test_short_phone_panel_keeps_two_rows_of_companions() -> void:
	var height: float = AdaptiveLayout.logical_size(PHONE_320, PORTRAIT).y
	var room: float = AdaptiveLayout.portrait_panel(height) - AdaptiveLayout.HANDLE_HEIGHT - AdaptiveLayout.PANE_HEADER_HEIGHT
	assert_int(floori(room / CompanionPanel.ROW_HEIGHT)).is_greater_equal(2)
