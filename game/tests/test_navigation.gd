extends SceneTree

const Motion = preload("res://core/motion_state.gd")
const Navigation = preload("res://core/kitchen_navigation.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1

func _init() -> void:
	var nav := Navigation.new()
	var starts: Array[Vector2] = [Vector2(194, 727)]
	for options: Array in Navigation.APPROACHES.values():
		starts.append_array(options)
	for start in starts:
		for id: String in Navigation.APPROACHES:
			var route := nav.approach(start, id)
			check(not route.is_empty(), "reachable %s from %s" % [id, start])
			var last := start
			for turn in route:
				check(nav.clear_segment(last, turn), "unsafe shortcut")
				last = turn
	check(not nav.clear_segment(Vector2(100, 372), Vector2(102, 370)), "touching table corner")
	check(nav.approach(Vector2(183, 571), "table")[-1] == Vector2(194, 558), "near side")
	var m := Motion.new()
	for p: Vector2 in [Vector2(191, 616), Vector2(192, 617), Vector2(79, 293)]:
		check(m.go(p), "floor %s" % p)
		for frame in 600:
			var prev := m.position
			check(m.advance(0.016) == "", "no incidental contact")
			check(nav.clear_segment(prev, m.position), "blocked segment")
			if not m.moving:
				break
		check(m.position == p, "exact destination")
	for id: String in ["left", "right", "shelf", "colleague", "fridge", "table", "mentor"]:
		check(m.go(Vector2.ZERO, id), id)
		var serial := m.route_id
		m.go(Vector2.ZERO, id)
		check(serial == m.route_id, "duplicate command")
		check(m.advance(10.0) == "", "delay arrival")
		var expected := "" if id in ["left", "right"] else id
		check(m.advance(0.016) == expected and not m.moving, "arrival " + id)
		check(m.advance(0.016) == "", "only once")
	m.go(Vector2.ZERO, "shelf")
	for obstacle: Vector2 in [Vector2(152, 401), Vector2(5, 550), Vector2(370, 665), Vector2.INF]:
		check(not m.go(obstacle) and not m.moving, "unreachable")
	for interrupt: String in ["stop", "retarget", "pause"]:
		race(interrupt)
	print("Navigation failures: ", failures)
	quit(1 if failures else 0)

func race(kind: String) -> void:
	var m := Motion.new()
	check(m.go(Vector2.ZERO, "mentor"), "mentor")
	var obsolete := m.route_id
	check(m.advance(10.0) == "" and m.position == m.destination, "arrival pending")
	var spot := m.position
	if kind == "retarget":
		check(m.go(Vector2(214, 660)), "retarget")
	else:
		m.stop()
	check(m.consume_arrival(obsolete) == "", "reject stale arrival")
	check(m.advance(10.0) == "" and m.advance(0.016) == "", "no stale action")
	check(m.position == (Vector2(214, 660) if kind == "retarget" else spot), kind)
	check(m.go(Vector2.ZERO, "mentor"), "explicit mentor again")
	check(m.advance(10.0) == "" and m.advance(0.016) == "mentor" and m.advance(0.016) == "", "one arrival")
