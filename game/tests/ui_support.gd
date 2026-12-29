extends SceneTree

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	push_error("Missing test scenario")
	quit(1)

func check_controls(hud: Control, keys: Array) -> void:
	var seen: Array[Rect2] = []
	for key in keys:
		check(hud.zones.has(key),"missing " + key)
	for key in hud.zones:
		var r: Rect2 = hud.zones[key]
		check(r.size.x>=48 and r.size.y>=48 and Rect2(Vector2.ZERO,hud.size).encloses(r),key)
		var expected: String = "" if key=="leave" and not hud.exit_drawn else key
		check(hud.hit(r.get_center())==expected,"hit "+key)
		for other in seen:
			check(not r.intersects(other),"overlap "+key)
		seen.append(r)

func finger(app: Control, point: Vector2, down: bool, index: int=0, cancel: bool=false) -> void:
	var event := InputEventScreenTouch.new()
	event.position = app.hud.get_global_transform() * point
	event.index = index
	event.pressed = down
	event.canceled = cancel
	app._input(event)

func drag(app: Control, point: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.position = app.hud.get_global_transform() * point
	app._input(event)

func press(app: Control, name: String) -> void:
	check(app.hud.zones.has(name),"zone "+name)
	if app.hud.zones.has(name):
		var pos: Vector2 = app.hud.zones[name].get_center()
		finger(app,pos,true)
		finger(app,pos,false)

# Measure at device scale as well as dp. A headless display does not draw text.
class Probe extends "res://ui/overlay_host.gd":
	var labels := []
	var clipped: Array[String] = []
	var measured := 0
	var button_fill := Color.TRANSPARENT
	var min_contrast := 100.0

	func button(key: String, title: String, rect: Rect2, bg: Color=TEAL) -> void:
		button_fill = bg
		super.button(key,title,rect,bg)
		button_fill = Color.TRANSPARENT


	func words(value: String, r: Rect2, color: Color=INK, sp: int=16, left: bool=false) -> void:
		if measuring and button_fill.a>0:
			var bg := button_fill.srgb_to_linear().get_luminance()
			var fg := color.srgb_to_linear().get_luminance()
			var ratio := (maxf(bg,fg)+0.05)/(minf(bg,fg)+0.05)
			min_contrast = minf(min_contrast,ratio)
			if ratio<4.5:
				clipped.append("contrast "+value+" "+str(ratio))
		if measuring:
			labels.append(value)
			for density in [1.0,2.0,2.625,3.0]:
				var bounds := font.get_multiline_string_size(value,HORIZONTAL_ALIGNMENT_CENTER,r.size.x*density,ceili(density*sp*factor))
				if bounds.y>r.size.y*density+2 or bounds.x>r.size.x*density+2 or sp<16:
					clipped.append("%s %s %.2f %s %s" % [modal,value,density,bounds/density,r.size])
				measured+=1
		super.words(value,r,color,sp,left)


const Scene := preload("res://main.tscn")
const Storage = preload("res://platform/local_save.gd")
const Fixtures = preload("res://tests/chapter_fixtures.gd")

func boot(slot: RefCounted, dims: Vector2) -> Control:
	var app = Scene.instantiate()
	app.store = slot
	root.add_child(app)
	app.hud.scale = Vector2(2,2)
	app.hud.position = Vector2(0,68)
	app.layout(dims,1.3)
	return app
