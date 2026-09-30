class_name SpellswornWordmark
extends Control
## The approved flat lettering, sized by its visible pixels instead of PNG padding.

const LETTERING: Texture2D = preload("res://assets/ui/start-menu/spellsworn_alien.png")
# Visible ink bounds plus two pixels of edge padding; faint export pixels outside
# the lettering should not shrink the title or change its placement.
const SOURCE_RECT := Rect2(115, 114, 1948, 504)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	resized.connect(queue_redraw)
	queue_redraw()


func _draw() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var fit_scale := minf(size.x / SOURCE_RECT.size.x, size.y / SOURCE_RECT.size.y)
	var drawn_size := SOURCE_RECT.size * fit_scale
	var destination := Rect2((size - drawn_size) * 0.5, drawn_size)
	draw_texture_rect_region(LETTERING, destination, SOURCE_RECT)
