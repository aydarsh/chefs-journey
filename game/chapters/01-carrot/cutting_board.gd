extends RefCounted

const IDS := ["onion", "potato", "carrot"]
const LABELS := ["Лук", "Картофель", "Морковь"]
const SHAPE_KEYS := ["shape_rings", "shape_wedges", "shape_rounds"]
const SHAPES := ["Кольца", "Дольки", "Кружочки"]

static func _oval(ui, c: Vector2, radius: Vector2, color: Color) -> void:
	var points := PackedVector2Array()
	var count := 64 if radius.x>40 else 32
	for i in count:
		points.append(c+Vector2.from_angle(i*TAU/count)*radius)
	ui.draw_colored_polygon(points,color)

static func _guide(ui, c: Vector2, half: float, number: int) -> void:
	var top := c-Vector2(0,half)
	var end := c+Vector2(0,half)
	ui.draw_line(top,end,Color.WHITE,8,true)
	ui.draw_dashed_line(top,end,ui.INK,4,9,true)
	if number==0 and ui.slicing.held=="cut":
		var point := Vector2(c.x,clampf(ui.slicing.pointer.y,top.y,end.y))
		ui.draw_line(top,point,ui.TEAL,5,true)
		ui.draw_circle(point,9,Color.WHITE,true,-1,true)
		ui.draw_circle(point,6,ui.TEAL,true,-1,true)
	var marker := top-Vector2(0,16)
	ui.draw_circle(marker,17,ui.TEAL)
	if number==0:
		ui.icon_line(marker-Vector2(0,8),marker+Vector2(0,8))
		for side in [-1,1]:
			ui.icon_line(marker+Vector2(0,8),marker+Vector2(7*side,1))
