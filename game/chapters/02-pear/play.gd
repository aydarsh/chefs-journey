extends RefCounted

const Art := preload("res://chapters/02-pear/art.gd")
const Pear := preload("res://chapters/02-pear/rules.gd")
const EDGE_SLOP := 16.0
const HALF_STROKE := 20.0

# Carrying between the plate and the apples does not count towards a stroke.
var held := ""
var origin := Vector2.ZERO
var pointer := Vector2.ZERO
var _token := []

func cancel(hud) -> void:
	if held!="":
		held = ""
		_token.clear()
		hud.queue_redraw()

func _snapshot(app) -> Array:
	var h = app.hud
	return [app.modal,h.modal,h.state.get("attempt_id"),h.state.get("revision"),h.size,h.scale,h.position]

func tick(app, delta: float) -> void:
	if held!="" and _snapshot(app)!=_token:
		cancel(app.hud)
	app.hud.pear_panels.advance(app.hud,delta)

func _pour(app, p: Vector2, released: bool) -> void:
	var h = app.hud
	if held=="carry":
		for i in 2:
			if Art.fan(h.size,i).has_point(p):
				held = "pour_"+str(i)
				origin = p
				break
	var action := ""
	if held.begins_with("pour_"):
		var fan := Art.fan(h.size,Pear.POUR[held]-1)
		if not fan.grow(EDGE_SLOP).has_point(p):
			cancel(h)
			return
		var center := fan.get_center().x
		# A player can land near the middle and slide to either starting edge.
		if fan.has_point(p) and absf(p.x-center)>=HALF_STROKE and absf(origin.x-center)<HALF_STROKE:
			origin = p
		var distance := p-origin
		var crossed := minf(origin.x,p.x)<=center-HALF_STROKE and maxf(origin.x,p.x)>=center+HALF_STROKE
		var valid := crossed and absf(distance.y)<=absf(distance.x)*.6
		if valid or (int(h.state.puree)&int(Pear.POUR[held]))!=0:
			action = held
	pointer = p
	h.queue_redraw()
	if not released:
		return
	cancel(h)
	# Preserve the two existing save checkpoints. A failed scoop must
	# never spend a spoon or bypass the retry dialog.
	if not h.state.loaded:
		app.act("scoop")
	if action!="" and app.modal=="pear_table" and h.state.loaded:
		app.act(action)

func input_event(app, event: InputEvent) -> bool:
	var h = app.hud
	if app.modal!="pear_table" or h.modal!=app.modal or event.is_action_pressed("ui_cancel"):
		cancel(h)
		return false
	var touch := event is InputEventScreenTouch
	var mouse := event is InputEventMouseButton
	var motion := event is InputEventScreenDrag or event is InputEventMouseMotion
	if not (touch or mouse or motion):
		return false
	if touch or event is InputEventScreenDrag:
		if event.index!=0 or (touch and event.canceled):
			cancel(h)
			return true
	elif OS.get_name()=="Android" or event.device==InputEvent.DEVICE_ID_EMULATION or (mouse and event.button_index!=MOUSE_BUTTON_LEFT):
		return true
	var p: Vector2 = (event.position-h.position)/h.scale
	var hit: String = h.hit(p)
	if not motion and event.pressed:
		cancel(h)
		var over: bool = h.state.stage=="puree" and h.state.route=="over"
		if over and (hit=="scoop" or Art.on_spoon(h,p)):
			hit = "carry"
		elif not h.art_zones.has(hit):
			return false
		held = hit
		origin = p
		pointer = p
		_token = _snapshot(app)
		h.queue_redraw()
		return true
	if held=="":
		return false
	if _snapshot(app)!=_token:
		cancel(h)
		return true
	if held=="carry" or (held.begins_with("pour_") and h.state.route=="over"):
		_pour(app,p,not motion)
		return true
	if hit!=held or p.distance_to(origin)>14:
		cancel(h)
		return true
	pointer = p
	h.queue_redraw()
	if not motion:
		var action := held
		cancel(h)
		app.act(action)
	return true
