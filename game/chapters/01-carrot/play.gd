extends RefCounted

var held := ""
var start := Vector2.ZERO
var revision := -1
var attempt := ""
var travel := 0.0

func cancel() -> void:
	held = ""

func input_event(app, event: InputEvent) -> bool:
	var s: Dictionary = app.rules.state
	if app.modal!="" or app.hud.modal!="" or not s.has("first") or s.step in ["kitchen","note","board","handoff"]:
		cancel()
		return false
	if event.is_action_pressed("ui_cancel"):
		cancel()
		app.act("back")
		return true
	var touch := event is InputEventScreenTouch or event is InputEventScreenDrag
	if not touch and (OS.get_name()=="Android" or event.device==InputEvent.DEVICE_ID_EMULATION or not (event is InputEventMouseMotion or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT))):
		return true
	if touch and event.index!=0:
		cancel()
		return true
	var point: Vector2 = (event.position-app.hud.position)/app.hud.scale
	var key: String = app.hud.hit(point)
	var drag := event is InputEventScreenDrag or event is InputEventMouseMotion
	if not drag and event.pressed:
		start = point
		travel = 0.0
		revision = s.revision
		attempt = s.attempt_id
		held = key
		return true
	if held=="":
		return true
	var delta := point-start
	travel = maxf(travel,delta.length())
	var swipe := (held=="move_dill" and delta.x>=18 and absf(delta.y)<minf(delta.x,58)) or (held in ["drawer","open_drawer"] and delta.y>=18 and absf(delta.x)<minf(delta.y,58))
	if revision!=s.revision or attempt!=s.attempt_id or (event is InputEventScreenTouch and event.canceled) or (key!=held and not swipe):
		cancel()
	elif not drag:
		var action := held
		cancel()
		if (key==action and travel<18) or swipe:
			app.act(action)
	return true

func handle(app, action: String) -> bool:
	if app.modal=="diary" and action in ["restart_first","replay"]:
		app.start_first(action=="replay")
		return true
	var s: Dictionary = app.rules.state
	if not s.has("first") or app.modal!="" or app.hud.modal!="":
		return false
	if action in ["exit","music","submit"] or s.step=="note":
		return false
	if s.step=="kitchen":
		if action!="call_mentor":
			return false
		if app.motion.moving:
			app.motion.stop()
			app.rules.move_to(app.checkpoint_position(),app.motion.facing)
		if not s.tray.is_empty():
			app.persist()
			if app.modal=="":
				app.room.mentor_turn = 0.0
			app.refresh()
			return true
	elif action!="back" and not app.hud.zones.has(action):
		return true
	cancel()
	app.board_input.reset()
	if app.transition(action):
		app.message = ""
		app.persist()
		if action=="check_together" and app.modal=="":
			var hud: Control = app.hud
			hud.set_meta("lift_dill",0.0)
			hud.create_tween().set_trans(Tween.TRANS_SINE).tween_method(func(t: float):
				hud.set_meta("lift_dill",t)
				hud.queue_redraw(),0.0,1.0,.62)
		if action=="cut" and app.modal=="":
			app.hud.slicing.begin(app.hud)
		app.refresh()
	return true
