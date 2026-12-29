extends RefCounted

const WORKTOP := preload("res://assets/kitchen/worktop.svg")

# Use the same cells and rotation for the wide shot and the tabletop.
static func surface(ui, area: Rect2) -> void:
	ui.draw_texture_rect(WORKTOP,area,false)
	ui.draw_texture_rect_region(WORKTOP,Rect2(area.position+area.size*Vector2(.025,.025),
		area.size*Vector2(.95,.94)),Rect2(16,12,604,175))

static func centered(area: Rect2, at: Vector2, width: float) -> Rect2:
	var side := area.size.x*width
	return Rect2(area.position+area.size*at-Vector2.ONE*side*.5,Vector2.ONE*side)
