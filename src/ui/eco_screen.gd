class_name EcoScreen
extends Control
## The economy screen (story 022): a pure black screen over the whole game, with the stage, the word
## "Boss" during a boss fight, the gold earned per second and how to come back. Display only: the
## game goes on behind it, and any press (touch, click, key, gamepad button) asks to leave through
## [signal wake_requested] without reaching what lies under. Built in code, no scene.
##
## Nothing is animated and nothing blinks. The owner refreshes the values once a second
## ([method advance] says when), and the block jumps every [constant JUMP_SECONDS] to another of
## 9 places, [constant JUMP_UNITS] around the centre, never the same twice in a row, so that no
## pixel stays lit at the same spot. The "Boss" line keeps its room when it is empty: the rest
## never moves when it comes and goes.
##
## Usage:
## [codeblock]
## var screen: EcoScreen = EcoScreen.new()
## add_child(screen)
## screen.wake_requested.connect(leave_the_mode)
## screen.open()
## if screen.advance(delta):                      # every frame; true once a second
##     screen.show_values(214, true, "+1,2 M")
## screen.set_notice("")
## screen.close()
## [/codeblock]

## Any press while the screen is open. [param by_keyboard] is true for a key: the owner then shows
## the keyboard focus where it gives it back.
signal wake_requested(by_keyboard: bool)

## Seconds between two refreshes of the values.
const REFRESH_SECONDS: float = 1.0
## Seconds between two jumps of the block.
const JUMP_SECONDS: float = 60.0
## Distance of a jump from the centre, on each axis.
const JUMP_UNITS: float = 24.0
## Places of the block: a 3 x 3 grid around the centre.
const PLACE_COUNT: int = 9
## The place in the middle of the grid, where the block starts.
const CENTER_PLACE: int = 4
## Font size of the stage and of the gold per second.
const VALUE_FONT_SIZE: int = 40
## Font size of "Étage", "Boss" and "Or par seconde".
const LABEL_FONT_SIZE: int = 20
## Font size of "Touche l'écran pour revenir".
const HINT_FONT_SIZE: int = 18
## Font size of the warning line.
const NOTICE_FONT_SIZE: int = 16
## The stage: 6.2:1 on pure black.
const VALUE_COLOR: Color = Color("8c8c8c")
## The gold per second: 6.2:1 on pure black.
const GOLD_COLOR: Color = Color("a08a3c")
## Labels, "Boss", the hint and the warning line: 5.3:1 on pure black. Do not darken it.
const LABEL_COLOR: Color = Color("808080")
## Side room kept free, on top of the jump, so that the notice wraps instead of touching the edge.
const SIDE_GUARD: float = 8.0

var _block: VBoxContainer
var _stage_value: Label
var _boss_label: Label
var _rate_value: Label
var _notice_label: Label
var _refresh_left: float = 0.0
var _jump_left: float = JUMP_SECONDS
var _place: int = CENTER_PLACE
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# Its own focus, while the main screen has its focus cut (as "Réglages" does).
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	var black: ColorRect = ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(black)
	_block = VBoxContainer.new()
	_block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_block.add_theme_constant_override("separation", 0)
	add_child(_block)
	_add_line(tr("Étage"), LABEL_FONT_SIZE, LABEL_COLOR)
	_stage_value = _add_line("", VALUE_FONT_SIZE, VALUE_COLOR)
	# One space: an empty Label would give its line back.
	_boss_label = _add_line(" ", LABEL_FONT_SIZE, LABEL_COLOR)
	_add_gap(24.0)
	_add_line(tr("Or par seconde"), LABEL_FONT_SIZE, LABEL_COLOR)
	_rate_value = _add_line("", VALUE_FONT_SIZE, GOLD_COLOR)
	_add_gap(32.0)
	_add_line(tr("Touche l'écran pour revenir"), HINT_FONT_SIZE, LABEL_COLOR)
	_add_gap(8.0)
	_notice_label = _add_line("", NOTICE_FONT_SIZE, LABEL_COLOR)
	_notice_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice_label.visible = false
	resized.connect(_place_block)
	_block.minimum_size_changed.connect(_place_block)


func _ready() -> void:
	accessibility_name = tr("Mode économie")
	_rng.randomize()


func _input(event: InputEvent) -> void:
	if not visible or not is_wake_press(event):
		return
	# Handled here, before any control: the press that wakes the screen does nothing else.
	get_viewport().set_input_as_handled()
	wake_requested.emit(event is InputEventKey)


## True for the presses that leave the mode: a touch, a click, a key or a gamepad button going
## down. Releases, movements and key repeats are not presses.
static func is_wake_press(event: InputEvent) -> bool:
	if event is InputEventKey:
		return event.pressed and not event.echo
	if event is InputEventScreenTouch or event is InputEventMouseButton or event is InputEventJoypadButton:
		return event.pressed
	return false


## The place that follows [param current] for the dice value [param roll] (any integer, 0 or
## more): one of the 8 others, never [param current] itself.
static func next_place(current: int, roll: int) -> int:
	return (current + 1 + roll % (PLACE_COUNT - 1)) % PLACE_COUNT


## Offset of [param place] (0 to 8, row by row) from the centre of the screen.
static func place_offset(place: int) -> Vector2:
	@warning_ignore("integer_division")
	return Vector2(float(place % 3 - 1), float(place / 3 - 1)) * JUMP_UNITS


## Shows the screen, centred, and takes the focus. The first [method advance] asks for the values.
func open() -> void:
	_place = CENTER_PLACE
	_jump_left = JUMP_SECONDS
	_refresh_left = 0.0
	visible = true
	_place_block()
	grab_focus()


## Hides the screen.
func close() -> void:
	visible = false


## Advances the clocks of the screen by [param delta] seconds: the block jumps when its time has
## come. Returns true when the values are due for a refresh ([method show_values]).
func advance(delta: float) -> bool:
	if not visible:
		return false
	_jump_left -= delta
	if _jump_left <= 0.0:
		_jump_left = JUMP_SECONDS
		_place = next_place(_place, _rng.randi_range(0, PLACE_COUNT - 2))
		_place_block()
	_refresh_left -= delta
	if _refresh_left > 0.0:
		return false
	_refresh_left = REFRESH_SECONDS
	return true


## The place of the block now, 0 to 8.
func place() -> int:
	return _place


## Shows [param stage], the word "Boss" when [param boss_fight], and [param rate_text] (the gold
## per second already written for the player, or "calcul…").
func show_values(stage: int, boss_fight: bool, rate_text: String) -> void:
	_stage_value.text = str(stage)
	_boss_label.text = tr("Boss") if boss_fight else " "
	_rate_value.text = rate_text
	var boss: String = " %s." % tr("Boss") if boss_fight else ""
	accessibility_description = "%s %d.%s %s %s. %s %s" % [tr("Étage"), stage, boss, tr("Or par seconde"), rate_text, tr("Touche l'écran pour revenir"), _notice_label.text]


## Shows the warning line [param text] under the rest, or removes it when [param text] is empty.
func set_notice(text: String) -> void:
	_notice_label.text = text
	_notice_label.visible = not text.is_empty()
	_place_block()


func _add_line(text: String, font_size: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	_block.add_child(label)
	return label


func _add_gap(height: float) -> void:
	var gap: Control = Control.new()
	gap.custom_minimum_size = Vector2(0.0, height)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_block.add_child(gap)


# Centred, moved by the offset of its place, and never wider than the screen minus the jump.
func _place_block() -> void:
	var width: float = maxf(size.x - (JUMP_UNITS + SIDE_GUARD) * 2.0, 0.0)
	_block.size = Vector2(width, 0.0)
	_block.size.y = _block.get_combined_minimum_size().y
	_block.position = ((size - _block.size) / 2.0 + place_offset(_place)).round()
