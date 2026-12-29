extends RefCounted

const TAP_SLOP := 12.0
const MISS := "Переложи морковь в правую миску."
var held := ""
var origin := Vector2.ZERO
var pointer := Vector2.ZERO
var _token := []
var _touch := false
var _dragging := false
var _hud: Control

func cancel() -> void:
	if held!="":
		held = ""
		_token.clear()
		if is_instance_valid(_hud):
			_hud.queue_redraw()
		_hud = null

func _snapshot(app) -> Array:
	var h = app.hud
	return [app.modal,h.modal,h.state.get("attempt_id"),h.state.get("revision"),
		h.size,h.position,h.scale,h.factor]

func advance(app, delta: float) -> void:
	if held!="" and _snapshot(app)!=_token:
		cancel()
	app.hud.when_panels.advance(app.hud,delta)

func read(app, event: InputEvent) -> bool:
	var h = app.hud
	if app.modal!="when_table" or h.modal!=app.modal or event.is_action_pressed("ui_cancel"):
		cancel()
		return false
	var touch := event is InputEventScreenTouch or event is InputEventScreenDrag
	var motion := event is InputEventScreenDrag or event is InputEventMouseMotion
	if touch:
		if event.index!=0:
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
		cancel()
		return true
	var p: Vector2 = (event.position-h.position)/h.scale
	if not motion and event.pressed:
		if held!="":
			cancel()
			return true
		var key: String = h.hit(p)
		if not key.begins_with("pile_"):
			return key in ["sample","bowl"]
		held = key
		_hud = h
		_touch = touch
		_dragging = false
		origin = p
		pointer = p
		_token = _snapshot(app)
		h.queue_redraw()
		return true
	if held=="":
		return false
	if _snapshot(app)!=_token:
		cancel()
		return true
	pointer = p
	_dragging = _dragging or p.distance_to(origin)>=TAP_SLOP
	if motion:
		h.queue_redraw()
		return true
	var hit: String = h.hit(p)
	var transfer := hit=="bowl" or (not _dragging and hit==held)
	cancel()
	if transfer:
		app.act("move")
	else:
		if h.state.bowl==2:
			app.message = "Миска полна. Нажми «Отложить»." if h.state.stage=="stopped" else "Миска полна. Нажми «Хватит»."
		else:
			app.message = MISS
		app.refresh()
	return true
