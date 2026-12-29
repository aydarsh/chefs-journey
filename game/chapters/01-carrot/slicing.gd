extends RefCounted

# A completed batch is already durable. Only the reveal and pointer live here.
const DURATION := 0.9
var elapsed := DURATION
var held := ""
var pointer := Vector2.ZERO

func reset() -> void:
	elapsed = DURATION
	held = ""

func begin(hud: Control) -> void:
	held = ""
	elapsed = 0.0
	hud.queue_redraw()

func busy() -> bool:
	return elapsed < DURATION

func advance(hud: Control, delta: float) -> void:
	if not busy():
		return
	elapsed = minf(elapsed + delta, DURATION)
	if busy():
		hud.queue_redraw()
	else:
		# Make the drop targets available only after the knife has left.
		hud.show_state(hud.state,hud.modal,hud.walking,hud.hint,hud.backup)

func drag(hud: Control, key: String, pos: Vector2) -> void:
	held = key
	pointer = pos
	hud.queue_redraw()

func drop(hud: Control, key: String, start: Vector2, pos: Vector2, travel: float) -> String:
	if key.begins_with("pick_"):
		if travel<=14 and hud.zones[key].has_point(pos):
			return key
		return key if hud.zones.board_drop.has_point(pos) else ""
	if key!="portions":
		return ""
	var target: String = hud.hit(pos)
	if target.begins_with("bowl_"):
		return target
	# A short swipe aims at a bowl. A deliberate drop between bowls cancels.
	var delta := pos-start
	if delta.y>=52 and pos.y<hud.size.y*.712:
		var projected := start+delta*((hud.size.y*.78-start.y)/delta.y)
		target = hud.hit(projected)
		if target.begins_with("bowl_"):
			return target
	return ""
