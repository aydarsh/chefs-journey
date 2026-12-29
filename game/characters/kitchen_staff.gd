extends RefCounted

const Navigation = preload("res://core/kitchen_navigation.gd")
const START := {"colleague": Vector2(212,351), "mentor": Vector2(113,246)}
const FIRST_MENTOR := Vector2(109,285)
const BY_FRIDGE := Vector2(217,663)
const FIRST_SHELF := Vector2(275,340)
const TOMATOES := Vector2(300,348)
const STEP_BACK := Vector2(234,342)
const SINK := Vector2(106,351)
const IDS := ["colleague", "mentor"]
const REACH := 34.0
const SET_DOWN := 0.55
const GLIMPSE := 1.15

var feet := START.duplicate()
var facing := {"colleague":1, "mentor":1}
var stride := {"colleague":0.0, "mentor":0.0}
var basket_time := 0.0
var shared := false
var _by_fridge := false
var _station := SINK
var _rest := 0.0
var _floor := Navigation.new(true)
var _attempt := ""

func plan(start: Vector2, point: Vector2, target: String) -> PackedVector2Array:
	if shared:
		return _shared_path(start,point,target)
	if target=="mentor":
		point = feet.mentor+Vector2(77,34)
		target = ""
	elif target=="window":
		return PackedVector2Array()
	elif target=="" and point.y<282:
		point.y = 282
	var people := []
	for id in IDS:
		var extent := Vector2(58,64)
		people.append(Rect2(feet[id]-extent,extent*2))
	var map := Navigation.new(true,people)
	# If someone currently occupies the only way through, they step aside.
	for nav in [map, _floor]:
		var path: PackedVector2Array
		if target.is_empty():
			path = nav.path(start,point)
		else:
			path = nav.approach(start,target,feet.get(target,Vector2.INF))
		if not path.is_empty():
			return path
	return PackedVector2Array()

func tick(delta: float, data: Dictionary, paused: bool, motion: RefCounted) -> bool:
	var waiting: bool = shared and data.get("task")=="morning" and data.stage in ["blocked","found"]
	# The mentor has joined the student during the shelf close-up.
	if waiting and not _by_fridge:
		feet.mentor = BY_FRIDGE
		facing.mentor = -1
	_by_fridge = waiting
	if data.attempt_id != _attempt:
		_attempt = data.attempt_id
		feet = START.duplicate()
		facing = {"colleague":1, "mentor":1}
		stride = {"colleague":0.0, "mentor":0.0}
		basket_time = 0.0
		if shared:
			feet = _stations()
			_station = TOMATOES
			_rest = 0.0
			facing.mentor = -1 if feet.mentor.x>200 else 1
			facing.colleague = 1 if feet.colleague.x<200 else -1
			basket_time = SET_DOWN+GLIMPSE
		else:
			feet.mentor = FIRST_MENTOR
			feet.colleague = Vector2(249,340)
			if data.drawer_open or "carrot" in data.collection or data.revision>3:
				feet.colleague = FIRST_SHELF
				basket_time = SET_DOWN + GLIMPSE
				facing.colleague = -1
		# Don't spawn on a saved player position.
		for id in IDS:
			if motion.position.distance_to(feet[id]) < REACH:
				feet[id] = _aside(id,motion)
	if paused or data.step != "kitchen" or delta <= 0.0:
		return false
	if shared:
		return _shared_tick(delta,motion)
	return _first_tick(delta,motion)

func _first_tick(delta: float, motion: RefCounted) -> bool:
	facing.mentor = 1 if motion.position.x>=feet.mentor.x else -1
	var here: Vector2 = feet.colleague
	if motion.approaching("colleague"):
		facing.colleague = 1 if motion.position.x>=here.x else -1
		return false
	if here==FIRST_SHELF:
		basket_time = minf(SET_DOWN + GLIMPSE,basket_time+delta)
		facing.colleague = 1 if basket_time<SET_DOWN else -1
		return true
	var next := here.move_toward(FIRST_SHELF,56*delta)
	if motion.route_distance(next)<REACH:
		return false
	feet.colleague = next
	facing.colleague = 1 if next.x>=here.x else -1
	return true

func _aside(id: String, motion: RefCounted) -> Vector2:
	var here: Vector2 = feet[id]
	var other: Vector2 = feet.mentor if id == "colleague" else feet.colleague
	var best := here
	var clearance: float = motion.route_distance(here)
	for dir: Vector2 in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
		var option := here + dir*42
		if option.distance_to(other) < 52 or not _floor.clear_segment(here,option):
			continue
		var distance: float = motion.route_distance(option)
		if distance > clearance:
			best = option
			clearance = distance
	return best

func _stations() -> Dictionary:
	if _by_fridge:
		return {"mentor":BY_FRIDGE,"colleague":STEP_BACK}
	return {"mentor":FIRST_MENTOR,"colleague":STEP_BACK}

func sorting(motion) -> bool:
	return feet.colleague==TOMATOES and _rest>.3 and not motion.approaching("colleague")

func _shared_path(start: Vector2, point: Vector2, target: String) -> PackedVector2Array:
	var people := []
	for id in IDS:
		var area := Rect2(feet[id]-Vector2(54,73),Vector2(108,146))
		if not area.has_point(start):
			people.append(area)
	var map := Navigation.new(true,people)
	if target=="fridge":
		# Stand by the door, including when returning from the upper aisle.
		point = Navigation.APPROACHES.fridge[0]
	if target in IDS:
		var spot: Vector2 = feet[target]
		for nav in [map,_floor]:
			var route: PackedVector2Array = nav.approach(start,target,spot)
			if not route.is_empty():
				return route
		return PackedVector2Array()
	if point.x<32 or point.x>358 or point.y>733:
		return PackedVector2Array()
	for area: Rect2 in people:
		if area.has_point(point):
			return PackedVector2Array()
	var route := map.path(start,point)
	return route if not route.is_empty() else _floor.path(start,point)

func _shared_tick(delta: float, motion) -> bool:
	var changed := false
	var goals := _stations()
	if not motion.approaching("colleague"):
		_rest = maxf(0,_rest-delta)
		# Stay by the shelf if the student is standing where we'd step back.
		if motion.route_distance(STEP_BACK)<54:
			_station = TOMATOES
			if feet.colleague==TOMATOES and _rest==0:
				_rest = 3.2
		elif _rest==0 and feet.colleague==_station:
			_station = STEP_BACK if _station==TOMATOES else TOMATOES
		goals.colleague = _station
	for id in IDS:
		var here: Vector2 = feet[id]
		var goal: Vector2 = goals[id]
		var working: bool = id=="colleague" and not motion.approaching(id)
		var next := here.move_toward(goal,(65 if working else 118)*delta)
		if motion.approaching(id):
			next = here
		elif motion.route_distance(here)<REACH:
			next = here.move_toward(_aside(id,motion),165*delta)
		elif motion.route_distance(next)<REACH:
			next = here
		if next!=here:
			changed = true
			feet[id] = next
			if working and next==_station:
				_rest = 3.2 if next==TOMATOES else 1.1
		if working:
			facing[id] = -1 if next.x<here.x else 1
			continue
		var gaze: float = next.x if next.x!=here.x else motion.position.x
		facing[id] = 1 if gaze>=here.x else -1
	return changed
