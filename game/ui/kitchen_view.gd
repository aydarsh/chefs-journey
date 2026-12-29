extends Control

var finale := {}
var shared := false
const BOARD = preload("res://chapters/01-carrot/cutting_board.gd")
const Actor = preload("res://characters/kitchen_actor.gd")
const WORKTOP = preload("res://assets/kitchen/worktop.svg")
const measuring := false # Shared produce painter also runs in measuring HUDs.
const ART := Vector2(390,844)
const OBJECTS := {
	"mentor": Rect2(109,115,80,150),
	"colleague": Rect2(56,221,94,149),
	"shelf": Rect2(315,251,75,185),
	"table": Rect2(115,373,160,152),
	"fridge": Rect2(0,542,89,198)
}

var motion: RefCounted
var staff := preload("res://characters/kitchen_staff.gd").new()
var at_board := false
var mentor_turn := -1.0:
	set(value):
		if value>=0.0 and mentor_turn<0.0:
			_actors.mentor.turn_start = staff.facing.mentor
		if value>=.5 and motion!=null:
			staff.facing.mentor = 1 if motion.position.x>=staff.feet.mentor.x else -1
		mentor_turn = value
		queue_redraw()
var _scene := preload("res://ui/kitchen_scene.gd").new()
var _actors := {"student":Actor.new("student"), "mentor":Actor.new("mentor"), "colleague":Actor.new("colleague")}
var _attempt := ""
var _elapsed := 0.0
var live := false:
	set(value):
		live = value
		if motion != null:
			motion.staff = staff
var collected: Array = []
var has_tray := false

func tick(delta: float, data: Dictionary, paused: bool) -> void:
	staff.shared = shared
	if not data.has("attempt_id"):
		return
	if data.attempt_id != _attempt:
		_attempt = data.attempt_id
		for actor in _actors.values():
			actor.reset()
	_elapsed = 0.0 if paused else delta
	_scene.update(data,_elapsed)
	if _scene.sync_clock(delta) or not paused:
		queue_redraw()
	if staff.tick(delta,data,paused,motion):
		queue_redraw()
	elif not paused:
		for actor in _actors.values():
			if actor.amount > 0.0:
				queue_redraw()
				break

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_RESUMED,NOTIFICATION_APPLICATION_FOCUS_IN]:
		_scene.sync_clock(1.0)
		queue_redraw()

func npc_feet(id: String) -> Vector2:
	return staff.feet[id]

func npc_center(id: String) -> Vector2:
	return npc_feet(id) - Vector2(0,57)

func target(p: Vector2) -> String:
	return _scene.shared_target(self,p) if shared else _scene.first_target(self,p)

func _draw() -> void:
	_scene.draw(self)
	draw_walk_scene()
	if live or (shared and _scene.state.get("stage")=="intro"):
		_scene.draw_sign(self)

func draw_walk_scene() -> void:
	if motion.moving:
		draw_circle(motion.destination,18,Color.WHITE)
		draw_circle(motion.destination,14,Color("00786c"),false,5)
	var positions := {"student":motion.position,"mentor":staff.feet.mentor,"colleague":staff.feet.colleague}
	var actors := positions.keys()
	actors.sort_custom(func(a,b): return positions[a].y < positions[b].y)
	for id in actors:
		BOARD._oval(self,positions[id]+Vector2(0,2),Vector2(28,6),Color("11363635"))
	for id in actors:
		_draw_actor(id,positions[id])

func _draw_actor(id: String, feet: Vector2) -> void:
	var actor: Actor = _actors[id]
	var facing: int
	if id == "student":
		facing = motion.facing
		actor.back = at_board and (not motion.moving or motion.at_station())
	else:
		facing = staff.facing[id]
		actor.basket_time = staff.basket_time
	actor.first_kitchen = live
	actor.parcel = ""
	actor.washing = false
	_scene.pose(self,actor)
	if live and id=="mentor" and mentor_turn>=0.0:
		actor.turn = mentor_turn
		facing = 1 if motion.position.x>=feet.x else -1
	else:
		actor.turn = -1.0
	actor.advance(feet,facing,_elapsed)
	actor.draw(self,feet,facing,.78)

func has_load() -> bool:
	return has_tray or (finale.get("task")=="morning" and finale.get("stage")=="parcel")
