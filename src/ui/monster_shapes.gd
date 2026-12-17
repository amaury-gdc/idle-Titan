class_name MonsterShapes
extends RefCounted
## The stand-in drawings of the monsters (story 021, design/monster-variety.md, "Variantes"), until
## the real artwork comes: seven cats and the boss medallion, in the flat style of [MouseFace] (flat
## shapes, a dark outline, pink ear insides, round eyes). Each cat differs from the others by its
## silhouette (mass, top, sides), not only by its colour. Display only, at most 24 shapes each.
##
## Everything is laid out in a box of [constant UNITS] units centered on [param center], y down, and
## stays inside it; [param size] is the side of that box on the canvas. [MonsterArt] paints these
## once into a texture; [EnemyView] calls [method draw] straight only until that texture is ready.
##
## Usage:
## [codeblock]
## MonsterShapes.draw(self, size / 2.0, 300.0, "chat_rond", Color("#5A9BD0"), false)
## [/codeblock]

## Side of the layout box, in drawing units.
const UNITS: float = 300.0
const OUTLINE: Color = MouseFace.OUTLINE
const EAR_INSIDE: Color = MouseFace.EAR_INSIDE
const NOSE: Color = MouseFace.NOSE
const EYE_WHITE: Color = Color("#F5F5F0")
const PUPIL: Color = MouseFace.EYE
const BOSS_RING: Color = Color(1.0, 0.8, 0.2)
const BOSS_PUPIL: Color = Color(0.95, 0.1, 0.1)
## Outline width, in drawing units.
const OUTLINE_WIDTH: float = 7.0
## Points of a drawn ellipse.
const ELLIPSE_POINTS: int = 24

## Ids that have a drawing of their own; any other monster id is drawn as the first one, any other
## boss id as the first boss.
const MONSTER_IDS: PackedStringArray = ["chat_rond", "chat_trapu", "chat_boite", "chat_efflanque",
		"chat_herisse", "chat_aile", "chat_cyclope"]
const BOSS_IDS: PackedStringArray = ["boss_roi_matou", "boss_grand_griffu", "boss_mere_griffe",
		"boss_ronron_titan"]


## Draws the look [param id] in [param color] ([param boss]: the medallion), in a box [param size]
## wide centered on [param center], on [param canvas].
static func draw(canvas: CanvasItem, center: Vector2, size: float, id: String, color: Color, boss: bool) -> void:
	var pen: Pen = Pen.new(canvas, center, size / UNITS)
	if boss:
		_draw_boss(pen, id if BOSS_IDS.has(id) else BOSS_IDS[0], color)
		return
	match id if MONSTER_IDS.has(id) else MONSTER_IDS[0]:
		"chat_rond":
			_draw_round(pen, color)
		"chat_trapu":
			_draw_stocky(pen, color)
		"chat_boite":
			_draw_box(pen, color)
		"chat_efflanque":
			_draw_lanky(pen, color)
		"chat_herisse":
			_draw_bristly(pen, color)
		"chat_aile":
			_draw_winged(pen, color)
		"chat_cyclope":
			_draw_cyclops(pen, color)


# Boule de Poils: a circle and two pointed ears.
static func _draw_round(pen: Pen, color: Color) -> void:
	var ears: Array[PackedVector2Array] = _mirrored([Vector2(-92, -30), Vector2(-70, -130), Vector2(-25, -80)])
	var insides: Array[PackedVector2Array] = _mirrored([Vector2(-78, -48), Vector2(-67, -108), Vector2(-42, -78)])
	for ear: PackedVector2Array in ears:
		pen.outline_polygon(ear)
	pen.outline_circle(Vector2(0, 20), 100.0)
	for i in 2:
		pen.polygon(ears[i], color)
		pen.polygon(insides[i], EAR_INSIDE)
	pen.circle(Vector2(0, 20), 100.0, color)
	_eyes(pen, 38.0, 5.0, 20.0)
	pen.circle(Vector2(0, 42), 9.0, NOSE)


# Gros Matou: a wide ellipse and two round ears.
static func _draw_stocky(pen: Pen, color: Color) -> void:
	var body: PackedVector2Array = _ellipse(Vector2(0, 35), Vector2(135, 88))
	for side: float in [-1.0, 1.0]:
		pen.outline_circle(Vector2(78 * side, -45), 34.0)
	pen.outline_polygon(body)
	for side: float in [-1.0, 1.0]:
		pen.circle(Vector2(78 * side, -45), 34.0, color)
		pen.circle(Vector2(78 * side, -45), 18.0, EAR_INSIDE)
	pen.polygon(body, color)
	_eyes(pen, 42.0, 15.0, 18.0)
	pen.circle(Vector2(0, 47), 9.0, NOSE)


# Chat en Boîte: a square cardboard box with open flaps, a head peeking out.
static func _draw_box(pen: Pen, color: Color) -> void:
	var head: Color = color.lightened(0.35)
	var ears: Array[PackedVector2Array] = _mirrored([Vector2(-62, -62), Vector2(-50, -120), Vector2(-16, -90)])
	var box: PackedVector2Array = PackedVector2Array([Vector2(-118, 5), Vector2(118, 5), Vector2(118, 138), Vector2(-118, 138)])
	var flaps: Array[PackedVector2Array] = _mirrored([Vector2(-118, 5), Vector2(-148, -42), Vector2(-96, -42), Vector2(-64, 5)])
	for ear: PackedVector2Array in ears:
		pen.outline_polygon(ear)
	pen.outline_circle(Vector2(0, -25), 70.0)
	for ear: PackedVector2Array in ears:
		pen.polygon(ear, head)
	pen.circle(Vector2(0, -25), 70.0, head)
	_eyes(pen, 26.0, -32.0, 15.0)
	for flap: PackedVector2Array in flaps:
		pen.outline_polygon(flap)
	pen.outline_polygon(box)
	for flap: PackedVector2Array in flaps:
		pen.polygon(flap, color.darkened(0.15))
	pen.polygon(box, color)
	pen.polygon(PackedVector2Array([Vector2(-18, 5), Vector2(18, 5), Vector2(18, 138), Vector2(-18, 138)]), color.darkened(0.25))


# Grand Maigre: a tall ellipse and tall ears ending in tufts.
static func _draw_lanky(pen: Pen, color: Color) -> void:
	var body: PackedVector2Array = _ellipse(Vector2(0, 30), Vector2(72, 118))
	var ears: Array[PackedVector2Array] = _mirrored([Vector2(-66, -55), Vector2(-56, -138), Vector2(-20, -80)])
	var tufts: Array[PackedVector2Array] = _mirrored([Vector2(-64, -126), Vector2(-58, -150), Vector2(-46, -128)])
	for i in 2:
		pen.outline_polygon(ears[i])
		pen.outline_polygon(tufts[i])
	pen.outline_polygon(body)
	for i in 2:
		pen.polygon(tufts[i], color.darkened(0.3))
		pen.polygon(ears[i], color)
	pen.polygon(body, color)
	_eyes(pen, 26.0, 0.0, 14.0)
	pen.circle(Vector2(0, 24), 7.0, NOSE)


# Poil Hérissé: a spiky disc and ears laid flat to the sides.
static func _draw_bristly(pen: Pen, color: Color) -> void:
	# Few long spikes: many short ones blur into a disc at 90 px (UX review, story 021).
	var body: PackedVector2Array = PackedVector2Array()
	var spikes: int = 10
	for i in spikes * 2:
		var radius: float = 136.0 if i % 2 == 0 else 96.0
		body.append(Vector2(0, 8) + Vector2.from_angle(TAU * float(i) / float(spikes * 2) - PI / 2.0) * radius)
	var ears: Array[PackedVector2Array] = _mirrored([Vector2(-80, -60), Vector2(-146, -78), Vector2(-104, -18)])
	for ear: PackedVector2Array in ears:
		pen.outline_polygon(ear)
	pen.outline_polygon(body)
	for ear: PackedVector2Array in ears:
		pen.polygon(ear, color.darkened(0.2))
	pen.polygon(body, color)
	_eyes(pen, 38.0, 12.0, 20.0)
	# Frowning lids over the top of the eyes.
	for lid: PackedVector2Array in _mirrored([Vector2(-62, -12), Vector2(-14, 0), Vector2(-14, 8), Vector2(-62, 0)]):
		pen.polygon(lid, OUTLINE)
	pen.circle(Vector2(0, 42), 9.0, NOSE)


# Chauve-Chat: a small round head between two bat wings.
static func _draw_winged(pen: Pen, color: Color) -> void:
	# Wide wings as light as the body: dark ones vanish on the night-blue background.
	var wings: Array[PackedVector2Array] = _mirrored([Vector2(-55, 0), Vector2(-150, -96), Vector2(-132, -30),
			Vector2(-150, 22), Vector2(-112, 8), Vector2(-96, 58), Vector2(-60, 34)])
	var ears: Array[PackedVector2Array] = _mirrored([Vector2(-62, -28), Vector2(-50, -96), Vector2(-18, -60)])
	for i in 2:
		pen.outline_polygon(wings[i])
		pen.outline_polygon(ears[i])
	pen.outline_circle(Vector2(0, 10), 72.0)
	for i in 2:
		pen.polygon(wings[i], color.lightened(0.15))
		pen.polygon(ears[i], color)
	pen.circle(Vector2(0, 10), 72.0, color)
	_eyes(pen, 28.0, 2.0, 17.0)
	for fang: PackedVector2Array in _mirrored([Vector2(-18, 46), Vector2(-6, 46), Vector2(-12, 62)]):
		pen.polygon(fang, EYE_WHITE)


# Œil-de-Chat: a pear, one horn, one eye with a slit.
static func _draw_cyclops(pen: Pen, color: Color) -> void:
	var horn: PackedVector2Array = PackedVector2Array([Vector2(-18, -86), Vector2(0, -148), Vector2(18, -86)])
	# A wide base and a light horn: apart from the tall, narrow Grand Maigre.
	pen.outline_polygon(horn)
	pen.outline_circle(Vector2(0, -35), 62.0)
	pen.outline_circle(Vector2(0, 40), 106.0)
	pen.polygon(horn, color.lightened(0.45))
	pen.circle(Vector2(0, -35), 62.0, color)
	pen.circle(Vector2(0, 40), 106.0, color)
	pen.circle(Vector2(0, -22), 38.0, EYE_WHITE)
	pen.polygon(_ellipse(Vector2(0, -22), Vector2(8, 28)), PUPIL)
	pen.polygon(PackedVector2Array([Vector2(-24, 72), Vector2(24, 72), Vector2(16, 82), Vector2(-16, 82)]), OUTLINE)


# A boss: a disc in its colour inside a gold ring, a crown above the ring and apart from it, slit
# pupils. Ears or horns stand out of the ring on each side of the crown, light, and of a shape of
# their own for each boss, so the four differ by their top and not only by their colour.
static func _draw_boss(pen: Pen, id: String, color: Color) -> void:
	var c: Vector2 = Vector2(0, 18)
	var ear_color: Color = color.lightened(0.5)
	match id:
		"boss_mere_griffe":
			for side: float in [-1.0, 1.0]:
				pen.outline_circle(Vector2(84 * side, -86), 28.0)
				pen.circle(Vector2(84 * side, -86), 28.0, ear_color)
				pen.circle(Vector2(84 * side, -86), 14.0, EAR_INSIDE)
		"boss_ronron_titan":
			for horn: PackedVector2Array in _mirrored([Vector2(-62, -84), Vector2(-136, -132), Vector2(-100, -60)]):
				pen.outline_polygon(horn)
				pen.polygon(horn, EYE_WHITE)
		"boss_grand_griffu":
			# Torn ears: a notch in each.
			for ear: PackedVector2Array in _mirrored([Vector2(-58, -84), Vector2(-80, -146), Vector2(-90, -116),
					Vector2(-104, -134), Vector2(-108, -62)]):
				pen.outline_polygon(ear)
				pen.polygon(ear, ear_color)
		_:
			for ear: PackedVector2Array in _mirrored([Vector2(-58, -84), Vector2(-94, -148), Vector2(-108, -62)]):
				pen.outline_polygon(ear)
				pen.polygon(ear, ear_color)
	var crown: PackedVector2Array = PackedVector2Array([Vector2(-46, -112), Vector2(-46, -140), Vector2(-24, -125),
			Vector2(0, -150), Vector2(24, -125), Vector2(46, -140), Vector2(46, -112)])
	pen.outline_polygon(crown)
	pen.polygon(crown, BOSS_RING)
	pen.circle(c, 118.0 + OUTLINE_WIDTH, OUTLINE)
	pen.circle(c, 118.0, BOSS_RING)
	pen.circle(c, 104.0, color)
	if id == "boss_grand_griffu":
		for i in 3:
			var x: float = 46.0 + 16.0 * float(i)
			pen.line(Vector2(x, 34), Vector2(x - 18, 86), OUTLINE, 9.0)
	for side: float in [-1.0, 1.0]:
		pen.circle(c + Vector2(36 * side, -10), 20.0, EYE_WHITE)
		pen.polygon(_ellipse(c + Vector2(36 * side, -10), Vector2(5, 15)), BOSS_PUPIL)
	pen.polygon(PackedVector2Array([c + Vector2(-26, 40), c + Vector2(26, 40), c + Vector2(0, 54)]), OUTLINE)


# Two eyes [param gap] from the middle, at height [param y], of radius [param radius].
static func _eyes(pen: Pen, gap: float, y: float, radius: float) -> void:
	for side: float in [-1.0, 1.0]:
		pen.circle(Vector2(gap * side, y), radius, EYE_WHITE)
		pen.circle(Vector2((gap - radius * 0.1) * side, y + radius * 0.2), radius * 0.5, PUPIL)


# The left shape [param left] and its mirror on the right.
static func _mirrored(left: Array[Vector2]) -> Array[PackedVector2Array]:
	var right: PackedVector2Array = PackedVector2Array()
	for point: Vector2 in left:
		right.append(Vector2(-point.x, point.y))
	right.reverse()
	return [PackedVector2Array(left), right]


static func _ellipse(center: Vector2, radii: Vector2) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for i in ELLIPSE_POINTS:
		points.append(center + Vector2.from_angle(TAU * float(i) / float(ELLIPSE_POINTS)) * radii)
	return points


## Draws in the layout units of [constant UNITS] on a canvas, from a center and a scale.
class Pen:
	extends RefCounted
	var _canvas: CanvasItem
	var _center: Vector2
	var _scale: float

	func _init(canvas: CanvasItem, center: Vector2, units_scale: float) -> void:
		_canvas = canvas
		_center = center
		_scale = units_scale

	func circle(at: Vector2, radius: float, color: Color) -> void:
		_canvas.draw_circle(_center + at * _scale, radius * _scale, color)

	func outline_circle(at: Vector2, radius: float) -> void:
		circle(at, radius + OUTLINE_WIDTH, OUTLINE)

	func polygon(points: PackedVector2Array, color: Color) -> void:
		var placed: PackedVector2Array = PackedVector2Array()
		for point: Vector2 in points:
			placed.append(_center + point * _scale)
		_canvas.draw_colored_polygon(placed, color)

	func outline_polygon(points: PackedVector2Array) -> void:
		var grown: Array[PackedVector2Array] = Geometry2D.offset_polygon(points, OUTLINE_WIDTH, Geometry2D.JOIN_ROUND)
		if not grown.is_empty():
			polygon(grown[0], OUTLINE)

	func line(from: Vector2, to: Vector2, color: Color, width: float) -> void:
		_canvas.draw_line(_center + from * _scale, _center + to * _scale, color, width * _scale)
