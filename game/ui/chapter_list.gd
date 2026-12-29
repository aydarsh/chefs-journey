extends RefCounted

const HEADER := 56.0
const SLOP := 10.0
var offset := 0.0
var limit := 0.0
var pending_end := false
var tracking := false
var dragging := false
var origin := Vector2.ZERO
var initial := 0.0
var pressed := ""
var touch := false

func cancel() -> void:
	tracking = false
	dragging = false
	pressed = ""

func to_end() -> void:
	cancel()
	pending_end = true

func measure(content: float, height: float) -> void:
	limit = maxf(0,content+HEADER-height)
	offset = limit if pending_end else clampf(offset,0,limit)
	pending_end = false

func scroll(h, value: float) -> void:
	var next := clampf(value,0,limit)
	if offset != next:
		offset = next
		h.show_state(h.state,h.modal,h.walking,h.hint,h.backup)

func read(event: InputEvent, h) -> String:
	var finger := event is InputEventScreenTouch or event is InputEventScreenDrag
	if finger:
		if event.index!=0:
			return ""
	elif event is InputEventMouseButton or event is InputEventMouseMotion:
		if OS.get_name()=="Android" or event.device==InputEvent.DEVICE_ID_EMULATION:
			return ""
	else:
		return ""
	var p: Vector2 = (event.position-h.position)/h.scale
	var inside := Rect2(Vector2.ZERO,h.size).has_point(p)
	if event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and event.pressed and inside:
			cancel()
			scroll(h,offset+(84 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -84)*event.factor)
			return ""
		if event.button_index!=MOUSE_BUTTON_LEFT:
			return ""
	if tracking and touch!=finger:
		return ""
	var motion := event is InputEventScreenDrag or event is InputEventMouseMotion
	if not motion:
		if event.canceled:
			cancel()
			return ""
		if event.pressed:
			cancel()
			if inside:
				tracking = true
				touch = finger
				origin = p
				initial = offset
				pressed = h.hit(p)
			return ""
	if not tracking:
		return ""
	if origin.distance_to(p)>SLOP:
		dragging = true
	if dragging:
		scroll(h,initial+origin.y-p.y)
	if motion:
		return ""
	var action := pressed if not dragging and pressed==h.hit(p) else ""
	cancel()
	return action
