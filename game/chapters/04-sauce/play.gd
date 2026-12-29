extends RefCounted

const SAMPLE := 1.6
const DURATIONS := {"original":3.0,"thick":2.5,"thin":.65,"match_sample":SAMPLE,"done":SAMPLE}
const DIP := .18
const STROKE := .64
const LIFT := .22
const SWEEP := DIP+STROKE+LIFT
# A confirmed change plays once. The durable state already describes the last frame.
const SWAP := .9
const SCOOP := 1.95
const STIR := 1.5
const POUR := {"small":1.65,"more":1.65,"large":2.05,"apply":2.40}
var motion := ""
var elapsed := 0.0
var _pending := {}
var selected := ""
var feedback := ""
var _correct := false
var _pair := []
var held := ""
var pointer := Vector2.ZERO
var origin := Vector2.ZERO
var entered := false
var _progress := 0.0
var _touch := false
var _token := []
var _hud: Control

func committed(before: Dictionary, after: Dictionary) -> void:
	if before.stage!=after.stage:
		_pending = after

func busy() -> bool:
	return motion!=""

func stir_start() -> float:
	if motion in ["sample","thicken"]:
		return SCOOP
	return POUR.get(motion,0.0)+(SWAP if motion=="apply" else 0.0)

func stirring() -> bool:
	return busy() and motion!="sample" and elapsed>=stir_start()

func release() -> void:
	held = ""
	entered = false
	_progress = 0.0
	_token.clear()
	if is_instance_valid(_hud):
		_hud.queue_redraw()

func cancel() -> void:
	release()
	selected = ""
	feedback = ""
	_correct = false
	motion = ""
	_pending = {}
	elapsed = 0
	# Focus loss may have no subsequent layout pass. Remove stale action zones now.
	if is_instance_valid(_hud) and _hud.modal in ["trace_table","trace_done"]:
		_hud.show_state(_hud.state,_hud.modal,_hud.walking,_hud.hint,_hud.backup)

func transition(h, data: Dictionary, dialog: String) -> void:
	if dialog!=h.modal or data!=h.state:
		var animate := not _pending.is_empty() and _pending==data
		_hud = null
		cancel()
		_pair.clear()
		if dialog in ["trace_table","trace_done"]:
			_hud = h
			if animate:
				motion = {"choice":"sample","thick":"small","thin":"large","carry":"apply",
					"match_sample":"more" if data.route=="gradual" else "thicken"}[data.stage]
			if data.marks==3:
				_pair = [data.attempt_id,data.revision,data.stage]

func _snapshot(app) -> Array:
	var h = app.hud
	var actual: Dictionary = app.finale.rules.state
	return [app.modal,h.modal,h.state.get("attempt_id"),h.state.get("revision"),
		actual.get("attempt_id"),actual.get("revision"),
		h.size,h.position,h.scale,h.factor]

func duration(stage: String) -> float:
	return maxf(SAMPLE,DURATIONS[stage])+(SWEEP if stage=="done" else 0.0)

func comparing(s: Dictionary) -> bool:
	return (s.stage=="done" or s.marks==3) and elapsed<duration(s.stage)

func _finished(s: Dictionary) -> bool:
	return s.marks==3 and _pair==[s.attempt_id,s.revision,s.stage] and not comparing(s)

func asking(s: Dictionary) -> bool:
	return not _correct and _finished(s)

func answered(s: Dictionary) -> bool:
	return _correct and _finished(s)

func answer(s: Dictionary, action: String) -> void:
	if not asking(s):
		return
	feedback = ""
	if action=="compare_again":
		elapsed = 0
		return
	var span: float = DURATIONS[s.stage]
	var expected := "guess_equal"
	if span!=SAMPLE:
		expected = "guess_right" if span>SAMPLE else "guess_left"
	_correct = action==expected
	if not _correct:
		feedback = {
			"guess_left":"Слева след держался дольше.",
			"guess_right":"Справа след держался дольше.",
			"guess_equal":"Следы исчезли вместе."
		}[expected]+" Попробуй ещё раз."

func advance(app, delta: float) -> void:
	var h = app.hud
	if held!="" and _snapshot(app)!=_token:
		cancel()
	if h.modal not in ["trace_table","trace_done"] or h.modal!=app.modal:
		return
	if busy():
		var was_mixing := stirring()
		elapsed += delta
		if elapsed>=stir_start()+(SWAP if motion=="sample" else STIR):
			motion = ""
			elapsed = 0.0
		elif was_mixing==stirring():
			h.queue_redraw()
			return
		h.show_state(h.state,h.modal,h.walking,h.hint,h.backup)
		return
	if not comparing(h.state):
		return
	elapsed = minf(duration(h.state.stage),elapsed+delta)
	if comparing(h.state):
		h.queue_redraw()
	else:
		# Measure the newly visible action even if there is no drawing surface.
		h.show_state(h.state,h.modal,h.walking,h.hint,h.backup)

func depth(s: Dictionary, side: String) -> float:
	var right := side=="right"
	var top := .64 if right and s.stage=="thick" else 1.0
	if s.stage=="done":
		if elapsed<SWEEP:
			return smoothstep(DIP,DIP+STROKE,elapsed)
	elif not (int(s.marks) & (2 if right else 1)):
		return top*progress() if held==side else 0.0
	var time := elapsed-(SWEEP if s.stage=="done" else 0.0)
	var span: float = DURATIONS[s.stage] if right else SAMPLE
	return top*(1.0-clampf(time/span,0,1))

func progress() -> float:
	return _progress

func _inside(area: Rect2, point: Vector2) -> bool:
	return ((point-area.get_center())/(area.size*.5)).length_squared()<=1.0

# Clip the whole segment to the sauce ellipse, even if a fast swipe
# jumps from the spoon to beyond the rim in a single release event.
func _move(point: Vector2) -> void:
	var start := pointer
	pointer = point
	if _progress>=1.0 or start==point:
		return
	var area: Rect2 = _hud.art_zones[held]
	var radius := area.size*.5
	var a := (start-area.get_center())/radius
	var v := (point-start)/radius
	var t := -a.dot(v)/v.length_squared()
	var gap := 1.0-(a+v*t).length_squared()
	if gap<=0:
		return
	var half := sqrt(gap/v.length_squared())
	var first := maxf(0,t-half)
	var last := minf(1,t+half)
	if last<=first:
		return
	if not entered:
		origin = start.lerp(point,first)
		entered = true
	var threshold := maxf(12,_hud.art_zones["bowl_"+held].size.x*.16)
	_progress = minf(1.0,origin.distance_to(start.lerp(point,last))/threshold)
	if last<1 and _progress<1.0:
		entered = false
		_progress = 0.0

func _press(app, p: Vector2, touch: bool) -> void:
	var h = app.hud
	selected = ""
	feedback = "Начни с ложки или с соуса."
	h.queue_redraw()
	for side in ["left","right"]:
		if not _inside(h.art_zones[side],p) and not h.art_zones["spoon_"+side].has_point(p):
			continue
		if int(h.state.marks) & (1 if side=="left" else 2):
			feedback = "Теперь проведи в другой миске."
			return
		selected = side
		feedback = "Проведи по соусу."
		held = side
		_touch = touch
		_token = _snapshot(app)
		pointer = p
		origin = p
		entered = _inside(h.art_zones[side],p)
		return

func read(app, event: InputEvent) -> bool:
	var h = app.hud
	if h.modal not in ["trace_table","trace_done"] or h.modal!=app.modal or event.is_action_pressed("ui_cancel"):
		release()
		return false
	var touch := event is InputEventScreenTouch or event is InputEventScreenDrag
	var motion := event is InputEventScreenDrag or event is InputEventMouseMotion
	if touch:
		if event.index!=0:
			if held!="":
				cancel()
			return true
	elif event is InputEventMouseButton or event is InputEventMouseMotion:
		if OS.get_name()=="Android" or event.device==InputEvent.DEVICE_ID_EMULATION:
			return true
		if event is InputEventMouseButton and event.button_index!=MOUSE_BUTTON_LEFT:
			return true
	else:
		return false
	if held!="" and _touch!=touch:
		return true
	if not motion and event.canceled:
		if held!="":
			cancel()
		return true
	var p: Vector2 = (event.position-h.position)/h.scale
	if not motion and event.pressed:
		if held!="":
			cancel()
			return true
		for rect: Rect2 in h.zones.values():
			if rect.has_point(p):
				return false
		if not busy() and h.modal=="trace_table" and h.state.stage in DURATIONS and h.state.marks!=3:
			_press(app,p,touch)
		# The rectangular art bounds are never tap actions.
		return true
	if held=="":
		return true
	if _snapshot(app)!=_token:
		cancel()
		return true
	_move(p)
	if motion:
		h.queue_redraw()
	else:
		var side := held
		var valid := progress()>=1.0
		release()
		if valid:
			app.act(side)
	return true
