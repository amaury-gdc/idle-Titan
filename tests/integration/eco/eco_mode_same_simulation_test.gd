extends GdUnitTestSuite
## Story 022: the economy mode changes nothing of the game. The same game, on the real data files
## and the real core, is played the same way, then left alone for a few minutes, once as the normal
## screen does and once with the economy mode on (its [EcoMode] entered, its [GoldRateMeter]
## listening and ticking). Gold, stage and kills must be identical, to the unit.
## A second test keeps the measure made when the way to save power was chosen: computing one frame
## in six gives the same gold and stage, should that way ever be used.
## Story: production/epics/idle-titans/story-022-wake-lock-eco-mode.md

const FRAME: float = 1.0 / 60.0
const WARMUP_STEP: float = 0.1
const WARMUP_MINUTES: float = 20.0
const MEASURE_MINUTES: float = 5.0
const CLICKS_PER_WARMUP_STEP: float = 0.3
const NOW: float = 0.0

var _low_processor_at_start: bool = false


func before_test() -> void:
	_low_processor_at_start = OS.low_processor_usage_mode


func after_test() -> void:
	OS.low_processor_usage_mode = _low_processor_at_start


# One game: an identical warm-up (3 clicks a second, cheapest level bought, auto challenge), then
# the measure without click or purchase, in the main screen's order: damage, then boss countdown.
func _play(eco_on: bool, frames_per_step: int) -> Dictionary:
	var curves: Variant = DataLoader.load_json("res://assets/data/core_curves.json")
	var combat: Combat = Combat.from_data(curves, DataLoader.load_json("res://assets/data/companions_roster.json"))
	var boss: BossFight = BossFight.from_data(DataLoader.load_json("res://assets/data/boss_curves.json"))
	var offline: OfflineIncome = OfflineIncome.from_data(curves, combat)
	var state: GameState = GameState.new()
	var permanent: PermanentState = PermanentState.new()
	permanent.auto_challenge = true
	var floors: FloorManager = FloorManager.new(state, combat, boss, permanent)
	var companions: CompanionManager = CompanionManager.new(state, combat, floors)
	var _hub: ModifierHub = ModifierHub.new(floors, offline, null, null)
	var kills: Array[int] = [0]
	floors.enemy_killed.connect(func(_stage: int, _gold: BigNumber) -> void: kills[0] += 1)
	var click_debt: float = 0.0
	for step in int(WARMUP_MINUTES * 60.0 / WARMUP_STEP):
		click_debt += CLICKS_PER_WARMUP_STEP
		while click_debt >= 1.0:
			click_debt -= 1.0
			floors.click()
		companions.tick(WARMUP_STEP)
		floors.tick(WARMUP_STEP)
		while _buy_cheapest(companions):
			pass
	var gold_at_start: BigNumber = state.gold
	kills[0] = 0
	var eco: EcoMode = EcoMode.new(ScreenWakeLock.new(ScreenWakeLock.Bridge.new()))
	var meter: GoldRateMeter = GoldRateMeter.new()
	if eco_on:
		floors.kill_rewarded.connect(func(_stage: int, gold: BigNumber, _was_boss: bool) -> void: meter.add(gold))
		meter.reset()
		eco.enter()
	var waited: float = 0.0
	for frame in int(MEASURE_MINUTES * 60.0 * 60.0):
		waited += FRAME
		if (frame + 1) % frames_per_step != 0:
			continue
		companions.tick(waited)
		floors.tick(waited)
		if eco_on:
			meter.tick(waited)
		waited = 0.0
	eco.leave(NOW)
	return {
		"gold": state.gold.to_decimal_string(),
		"earned": state.gold.subtract(gold_at_start).to_decimal_string(),
		"stage": state.stage,
		"best": state.max_stage_reached,
		"kills": kills[0],
		"rate": meter.per_second().to_decimal_string(),
	}


func _buy_cheapest(companions: CompanionManager) -> bool:
	var best_id: String = ""
	var best_cost: BigNumber = null
	for companion: Companion in companions.companions():
		if not companions.can_buy(companion.id):
			continue
		var cost: BigNumber = companions.next_cost(companion.id)
		if best_cost == null or cost.compare(best_cost) < 0:
			best_id = companion.id
			best_cost = cost
	return not best_id.is_empty() and companions.buy_or_upgrade(best_id)


func test_economy_mode_earns_the_same_gold_and_stage_as_the_normal_screen() -> void:
	# Arrange, Act
	var normal: Dictionary = _play(false, 1)
	var eco: Dictionary = _play(true, 1)

	# Assert: the measure is not empty, and nothing differs
	assert_int(normal["kills"]).is_greater(10)
	assert_str(normal["earned"]).is_not_equal("0")
	assert_str(eco["gold"]).is_equal(normal["gold"])
	assert_int(eco["stage"]).is_equal(normal["stage"])
	assert_int(eco["best"]).is_equal(normal["best"])
	assert_int(eco["kills"]).is_equal(normal["kills"])


func test_gold_rate_of_the_economy_screen_matches_what_the_game_paid() -> void:
	# Arrange, Act
	var eco: Dictionary = _play(true, 1)

	# Assert: the 30 s average is within 20 % of the average of the whole measure (kills come in
	# bursts, so the two windows differ a little)
	var whole: float = eco["earned"].to_float() / (MEASURE_MINUTES * 60.0)
	assert_float(eco["rate"].to_float()).is_between(whole * 0.8, whole * 1.2)


func test_one_frame_in_six_earns_the_same_within_one_percent() -> void:
	# Arrange, Act
	var every_frame: Dictionary = _play(false, 1)
	var one_in_six: Dictionary = _play(false, 6)

	# Assert
	var reference: float = every_frame["earned"].to_float()
	assert_float(one_in_six["earned"].to_float()).is_between(reference * 0.99, reference * 1.01)
	assert_int(one_in_six["stage"]).is_equal(every_frame["stage"])
