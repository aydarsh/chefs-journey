extends RefCounted

# Feet coordinates on the 390 × 844 artboard. Furniture uses its floor
# footprint, not its full projected sprite. Extents include 14 px clearance.
const FLOOR := Rect2(14, 180, 362, 575)
const FURNITURE := [
	Rect2(-14, 251, 91, 193), # sink
	Rect2(301, 251, 103, 199), # shelf
	Rect2(101, 371, 188, 164), # table
	Rect2(-14, 545, 117, 207), # refrigerator
	Rect2(289, 597, 115, 143), # cart
]
const STAFF := [
	Rect2(85, 328, 46, 43), # colleague
	Rect2(116, 229, 66, 45), # mentor
]
const BLOCKED := FURNITURE + STAFF
const APPROACHES := {
	"mentor": [Vector2(216, 296), Vector2(208, 235)],
	"colleague": [Vector2(164, 352), Vector2(150, 311)],
	"table": [Vector2(194, 558), Vector2(190, 350), Vector2(86, 455), Vector2(295, 455)],
	"shelf": [Vector2(264, 325), Vector2(306, 480)],
	"fridge": [Vector2(136, 666), Vector2(72, 511)],
	"left": [Vector2(68, 505)],
	"right": [Vector2(325, 546)],
}
const CELL := 5
var grid := AStarGrid2D.new()
var _blocked: Array

func _init(live := false, people := []) -> void:
	_blocked = FURNITURE + people if live else BLOCKED
	grid.region = Rect2i(3, 36, 73, 115)
	grid.cell_size = Vector2.ONE * CELL
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for rect: Rect2 in _blocked:
		var low := Vector2i((rect.position / CELL).ceil())
		var high := Vector2i((rect.end / CELL).floor())
		grid.fill_solid_region(Rect2i(low, high - low + Vector2i.ONE).intersection(grid.region))

# Save files also need to work in builds where both people still stand still.
static func saved_position(point: Vector2) -> Vector2:
	for box: Rect2 in STAFF:
		if box.grow(0.01).has_point(point):
			var edge := box.position.y - 1 if point.y < box.get_center().y else box.end.y + 1
			# Below the colleague is the prep table.
			if edge >= 371:
				edge = box.position.y - 1
			return Vector2(point.x, edge)
	return point

func clear_segment(a: Vector2, b: Vector2) -> bool:
	if not FLOOR.has_point(a) or not FLOOR.has_point(b):
		return false
	# Clip the segment against each closed obstacle, including corner contact.
	for box: Rect2 in _blocked:
		var enter := 0.0
		var leave := 1.0
		for axis in 2:
			var change := b[axis] - a[axis]
			if change == 0:
				if a[axis] < box.position[axis] or a[axis] > box.end[axis]:
					leave = -1.0
				continue
			var first := (box.position[axis] - a[axis]) / change
			var last := (box.end[axis] - a[axis]) / change
			enter = maxf(enter, minf(first, last))
			leave = minf(leave, maxf(first, last))
		if enter <= leave:
			return false
	return true

func _anchor(point: Vector2) -> Vector2i:
	var rounded := Vector2i((point / CELL).round())
	var best := Vector2i(-1, -1)
	var distance := INF
	for x in range(rounded.x - 1, rounded.x + 2):
		for y in range(rounded.y - 1, rounded.y + 2):
			var cell := Vector2i(x, y)
			if not grid.is_in_boundsv(cell) or grid.is_point_solid(cell):
				continue
			var candidate := Vector2(cell * CELL)
			var length := point.distance_squared_to(candidate)
			if length < distance and clear_segment(point, candidate):
				best = cell
				distance = length
	return best

func path(start: Vector2, end: Vector2) -> PackedVector2Array:
	if clear_segment(start, end):
		return PackedVector2Array([end])
	var result := PackedVector2Array()
	if not clear_segment(start, start) or not clear_segment(end, end):
		return result
	var a := _anchor(start)
	var b := _anchor(end)
	if a.x < 0 or b.x < 0:
		return result
	var points := grid.get_point_path(a, b, false)
	if points.is_empty():
		return result
	points.append(end)
	# Keep the last visible grid point before each obstacle.
	var origin := start
	for i in points.size():
		if clear_segment(origin, points[i]):
			continue
		if i == 0 or not clear_segment(points[i - 1], points[i]):
			return PackedVector2Array()
		origin = points[i - 1]
		result.append(origin)
	result.append(end)
	return result

func approach(start: Vector2, object_id: String, person := Vector2.INF) -> PackedVector2Array:
	var best := PackedVector2Array()
	var shortest := INF
	var options: Array = APPROACHES.get(object_id, [])
	if person.is_finite():
		options = [person + Vector2(70, 0), person - Vector2(70, 0),
			person + Vector2(58, 38), person + Vector2(-58, 38),
			person + Vector2(58, -38), person - Vector2(58, 38)]
	elif object_id == "window":
		options = [Vector2(195, 211)]
	for target: Vector2 in options:
		var route := path(start, target)
		if route.is_empty():
			continue
		var distance := 0.0
		var last := start
		for point in route:
			distance += last.distance_to(point)
			last = point
		if distance < shortest:
			best = route
			shortest = distance
	return best
