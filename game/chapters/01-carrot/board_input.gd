extends RefCounted

# One pointer owns the gesture until release. No unfinished gesture is saved.
var key := ""
var rect: Rect2
var start: Vector2
var revision: int
var attempt: String
var line: int
var fingers := {}
var cut_zone := Rect2()
var furthest := 0.0
var held_by: Control

func _release() -> void:
	key = ""
	if is_instance_valid(held_by):
		held_by.slicing.drag(held_by,"",Vector2.ZERO)
	held_by = null

func reset() -> void:
	_release()
	fingers.clear()

func read(event: InputEvent, hud: Control, state: Dictionary) -> String:
	var touch := event is InputEventScreenTouch
	var drag := event is InputEventScreenDrag
	if not touch and not drag:
		if OS.get_name()=="Android" or event.device==InputEvent.DEVICE_ID_EMULATION:
			return ""
		drag = event is InputEventMouseMotion
		if not drag and not (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT):
			return ""
	var pos: Vector2 = (event.position-hud.position)/hud.scale
	var idx: int = event.index if touch or event is InputEventScreenDrag else 0
	if not drag:
		if event.pressed:
			fingers[idx] = true
			_release()
			if fingers.size()==1 and idx==0:
				key = hud.hit(pos)
				if key=="board_drop":
					key = ""
				if key=="portions" or (key.begins_with("pick_") and hud.zones.has("board_drop")):
					held_by = hud
				rect = hud.zones.get(key,Rect2())
				cut_zone = hud.zones.get("cut",Rect2())
				# A stroke may start above the marker or below the vegetable.
				# Only taps on the actual guide, including its number, count.
				if key=="" and cut_zone.has_area() and cut_zone.grow_individual(6,22,6,48).has_point(pos):
					key = "cut"
				if key=="cut":
					if hud.live and state.get("step")=="board":
						held_by = hud
					rect = cut_zone.grow_individual(10,32,10,64)
				furthest = 0.0
				start = pos
				revision = state.revision
				attempt = state.attempt_id
				line = state.cuts.get(state.active,0)
			return ""
		fingers.erase(idx)
		if touch and event.canceled:
			_release()
	if key=="" or idx!=0 or state.revision!=revision or attempt!=state.attempt_id or line!=state.cuts.get(state.active,0):
		_release()
		return ""
	furthest = maxf(furthest,pos.distance_to(start))
	if held_by!=null:
		if not hud.zones.has(key) or (key=="cut" and not rect.has_point(pos)):
			_release()
			return ""
		if drag:
			if furthest>8:
				hud.slicing.drag(hud,key,pos)
			return ""
		if key!="cut":
			var drop: String = hud.slicing.drop(hud,key,start,pos,furthest)
			_release()
			return drop
		hud.slicing.drag(hud,"",Vector2.ZERO)
		held_by = null
	if not rect.has_point(pos):
		key = ""
	if drag:
		return ""
	var action := key
	key = ""
	var delta := pos-start
	if action!="cut":
		return action
	if furthest<=14:
		return "cut" if cut_zone.has_point(start) and cut_zone.has_point(pos) else ""
	# Require vertical travel over the guide, not just in the extra margins.
	var top := maxf(minf(start.y,pos.y),cut_zone.position.y)
	var bottom := minf(maxf(start.y,pos.y),cut_zone.end.y)
	if bottom-top<12 or absf(delta.x)>absf(delta.y)*0.75:
		return ""
	return "cut"
