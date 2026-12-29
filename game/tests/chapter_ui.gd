extends "res://tests/ui_support.gd"

const Slot := Storage
const First = preload("res://chapters/01-carrot/attempt.gd")

func launch(slot, dims: Vector2, factor: float):
	var app = Scene.instantiate()
	app.store = slot
	root.add_child(app)
	app.hud.scale = Vector2.ONE*2
	app.hud.position = Vector2(0,68)
	app.layout(dims,factor)
	press(app,"dessert")
	return app

func inspect(app, expected := "") -> void:
	var probe := Probe.new()
	probe.size = app.hud.size
	probe.factor = app.hud.factor
	probe.profile = app.store.profile
	probe.show_state(app.hud.state,app.modal,app.motion.moving,app.message,false)
	for message in probe.clipped:
		check(false,message+" "+str(probe.size))
	if expected!="":
		check(probe.labels.count(expected)==1,"missing %s in %s" % [expected,probe.labels])
	check_controls(app.hud,[])
	for name in app.hud.art_zones:
		var r: Rect2 = app.hud.art_zones[name]
		check(minf(r.size.x,r.size.y)>=48 and app.hud.hit(r.get_center())==name,"art "+name)
	probe.free()

func action(app, key: String) -> void:
	inspect(app)
	# Speed through the pauses between deliberate, distinct choices.
	app.delivery_guard_until = 0
	press(app,key)
	app._process(.8)

func kitchen(app, p: Vector2, dest: String) -> void:
	var spot: Vector2 = p*app.hud.size/Vector2(390,844)
	check(app.hud.hit(spot)=="","covered kitchen "+str(p))
	finger(app,spot,true)
	finger(app,spot,false)
	check(app.motion.approaching(dest),"approach "+dest+" "+app.modal+" "+app.message)
	inspect(app)
	for i in 200:
		if not app.motion.moving:
			break
		app._process(1.0/40)
	check(not app.motion.moving,"arrival")
	if dest=="table":
		check(app.motion.position==Vector2(194,620),"approach from below")
