class_name MonsterArt
extends Node
## The pictures of the monsters (story 021, design/monster-variety.md, "Dessins"). Each look has a
## slot, [code]res://assets/art/monsters/monster_<id>.png[/code]: when an imported image sits there,
## it is the monster, with no change to the code or to the data; otherwise the stand-in drawing of
## [MonsterShapes] is used. Display only.
##
## A drawing is painted once into a texture, like the mice of [CompanionOrbs]: a [SubViewport] per
## look, rendered once at [constant BAKE_OVERSAMPLE] times the screen pixels of the monster box.
## [method prepare] paints every look at once, when the game starts, and paints them again only when
## the size of the box on screen changes (a rotation, a resized window): never while playing, so a
## change of zone costs nothing (story 021: painting a look at a zone change cost a 35 to 52 ms
## frame with the processor slowed 4 times). All looks together stay under
## [constant MAX_TEXTURE_BYTES]: the side of a painted look shrinks when there are many.
##
## While a look is being painted (the frame of a resize, the first frame of a game),
## [method texture_for] returns null and [EnemyView] draws its shapes straight: the same drawing,
## so nothing blinks.
##
## The texture of a painted look has premultiplied colours (it was painted on a transparent
## background) and is drawn with the usual blend: only the pixels at the very edge come out a little
## darker, and the edge of every drawing is its dark outline.
##
## Usage:
## [codeblock]
## var art: MonsterArt = MonsterArt.new()
## add_child(art)
## art.prepare(catalog.monsters() + catalog.bosses(), enemy.box_pixels())
## var texture: Texture2D = art.texture_for(look) # null while painted: draw the shapes
## [/codeblock]

## Where the images go.
const DEFAULT_FOLDER: String = "res://assets/art/monsters"
## Texture pixels per screen pixel of a painted look (display setting, not a gameplay value).
const BAKE_OVERSAMPLE: float = 2.0
## Largest side of a painted look, in pixels.
const MAX_CELL_PIXELS: int = 1024
## Smallest side of a painted look, in pixels.
const MIN_CELL_PIXELS: int = 16
## All painted looks together, in bytes (RGBA8): 32 MiB.
const MAX_TEXTURE_BYTES: int = 32 * 1024 * 1024

var _folder: String = DEFAULT_FOLDER
## id -> whether an image sits in the slot, and id -> the loaded image.
var _has_image: Dictionary = {}
var _images: Dictionary = {}
## id -> the [SubViewport] of a painted look.
var _bakers: Dictionary = {}
## id -> true once its painting is rendered; absent while it is being painted.
var _painted: Dictionary = {}


## Looks for the images in [param folder] instead of [constant DEFAULT_FOLDER] (the tests use their
## own). Forgets what was found before.
func set_folder(folder: String) -> void:
	_folder = folder
	_has_image.clear()
	_images.clear()


## The slot of the look [param id] in [param folder].
static func image_path(folder: String, id: String) -> String:
	return "%s/monster_%s.png" % [folder, id]


## True when an imported image sits in the slot of [param id]. Asked once per id.
func has_image(id: String) -> bool:
	if not _has_image.has(id):
		_has_image[id] = ResourceLoader.exists(image_path(_folder, id))
	return _has_image[id]


## The image of [param look], loaded once; null when its slot is empty or holds no texture.
func image_for(look: MonsterCatalog.Look) -> Texture2D:
	if not has_image(look.id):
		return null
	if not _images.has(look.id):
		_images[look.id] = load(image_path(_folder, look.id)) as Texture2D
	return _images[look.id]


## What [EnemyView] draws for [param look]: its image, else its painted drawing; null while the
## drawing is being painted.
func texture_for(look: MonsterCatalog.Look) -> Texture2D:
	var image: Texture2D = image_for(look)
	if image != null:
		return image
	if not _painted.has(look.id):
		return null
	return (_bakers[look.id] as SubViewport).get_texture()


## Where a texture of [param texture_size] pixels goes in the [constant MonsterShapes.UNITS] box,
## centered on the box: the whole width of the box, [param anchor] (in its pixels;
## [constant MonsterCatalog.NO_ANCHOR] for its center) on the middle.
static func texture_rect(texture_size: Vector2, anchor: Vector2) -> Rect2:
	var units_per_pixel: float = MonsterShapes.UNITS / maxf(texture_size.x, 1.0)
	var point: Vector2 = texture_size / 2.0 if anchor == MonsterCatalog.NO_ANCHOR else anchor
	return Rect2(-point * units_per_pixel, texture_size * units_per_pixel)


## Side in pixels of each of [param count] looks painted for a box of [param box_pixels] screen
## pixels: [constant BAKE_OVERSAMPLE] times the box, within [constant MIN_CELL_PIXELS] and
## [constant MAX_CELL_PIXELS], and small enough for all of them to fit [constant MAX_TEXTURE_BYTES].
static func cell_pixels(box_pixels: float, count: int = 1) -> int:
	var by_memory: int = floori(sqrt(float(MAX_TEXTURE_BYTES) / (4.0 * float(maxi(count, 1)))))
	var wanted: int = ceili(box_pixels * BAKE_OVERSAMPLE)
	return maxi(mini(mini(wanted, MAX_CELL_PIXELS), by_memory), MIN_CELL_PIXELS)


## Paints every look of [param looks] that has no image, for a box of [param box_pixels] screen
## pixels, unless already painted at that size; frees the painted looks no longer in the list.
func prepare(looks: Array, box_pixels: float) -> void:
	var drawn: Array[MonsterCatalog.Look] = []
	for look: MonsterCatalog.Look in looks:
		if not has_image(look.id):
			drawn.append(look)
	var cell: int = cell_pixels(box_pixels, drawn.size())
	var kept: Dictionary = {}
	for look: MonsterCatalog.Look in drawn:
		kept[look.id] = true
		_paint(look, cell)
	for id: String in _bakers.keys():
		if not kept.has(id):
			(_bakers[id] as SubViewport).queue_free()
			_bakers.erase(id)
			_painted.erase(id)


## How many looks are painted or being painted (for the tests and the memory budget).
func painted_count() -> int:
	return _bakers.size()


func _paint(look: MonsterCatalog.Look, cell: int) -> void:
	var baker: SubViewport = _bakers.get(look.id)
	if baker != null and baker.size == Vector2i(cell, cell):
		return
	if baker == null:
		baker = SubViewport.new()
		baker.transparent_bg = true
		baker.disable_3d = true
		baker.gui_disable_input = true
		var painter: Control = Control.new()
		painter.mouse_filter = Control.MOUSE_FILTER_IGNORE
		painter.draw.connect(func() -> void:
			var side: float = float(baker.size.x)
			MonsterShapes.draw(painter, Vector2(side, side) / 2.0, side, look.id, look.color, look.is_boss))
		baker.add_child(painter)
		add_child(baker)
		_bakers[look.id] = baker
	baker.size = Vector2i(cell, cell)
	(baker.get_child(0) as Control).queue_redraw()
	baker.render_target_update_mode = SubViewport.UPDATE_ONCE
	_painted.erase(look.id)
	if not RenderingServer.frame_post_draw.is_connected(_show_painted):
		RenderingServer.frame_post_draw.connect(_show_painted, CONNECT_ONE_SHOT)


# Every look painted this frame is ready.
func _show_painted() -> void:
	for id: String in _bakers.keys():
		_painted[id] = true
