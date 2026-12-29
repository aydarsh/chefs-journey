extends RefCounted

const Navigation = preload("res://core/kitchen_navigation.gd")
const SPEED := 235.0
var position := Vector2(194, 727)
var facing := 1
var moving := false
var destination := position
var route_id := 0
var staff: RefCounted
var service_bench := Vector2.INF
var _navigation := Navigation.new()
var _object_id := ""
var _path := PackedVector2Array()
var _index := 0
var _pending := -1

func stop() -> void:
	route_id += 1
	moving = false
	destination = position
	_object_id = ""
	_path.clear()
	_index = 0
	_pending = -1

func go(point: Vector2, object_id: String = "") -> bool:
	if moving and object_id == _object_id and (object_id != "" or destination == point):
		return true
	stop()
	var target := "table" if object_id in ["take_onion","take_potato"] else object_id
	if staff != null:
		if target=="table" and service_bench.is_finite():
			_path = staff.plan(position,service_bench,"")
		else:
			_path = staff.plan(position,point,target)
	elif target.is_empty():
		_path = _navigation.path(position, point)
	else:
		_path = _navigation.approach(position, target)
	if _path.is_empty():
		return false
	destination = _path[-1]
	_object_id = object_id
	moving = true
	return true

func at_station() -> bool:
	return _pending==route_id and approaching("table") and destination==service_bench

func approaching(id: String) -> bool:
	return moving and _object_id == id

func route_distance(point: Vector2) -> float:
	var distance := position.distance_to(point)
	var prev := position
	if moving:
		for i in range(_index, _path.size()):
			var nearest := Geometry2D.get_closest_point_to_segment(point, prev, _path[i])
			distance = minf(distance, point.distance_to(nearest))
			prev = _path[i]
	return distance

func advance(delta: float) -> String:
	if not moving:
		return ""
	if _pending >= 0:
		return consume_arrival(_pending)
	var budget := SPEED * delta
	while budget > 0.0 and _index < _path.size():
		var next := _path[_index]
		if next.x != position.x:
			facing = 1 if next.x > position.x else -1
		var distance := position.distance_to(next)
		position = position.move_toward(next, budget)
		budget -= distance
		if position == next:
			_index += 1
	if _index == _path.size():
		# Allow input and lifecycle events to invalidate this arrival first.
		_pending = route_id
	return ""

func consume_arrival(serial: int) -> String:
	if not moving or serial != route_id or serial != _pending or position != destination:
		return ""
	var action := _object_id
	if action in ["mentor", "colleague"]:
		facing = 1 if staff != null and staff.feet[action].x > position.x else -1
	moving = false
	_pending = -1
	_object_id = ""
	return "" if action in ["left", "right"] else action
