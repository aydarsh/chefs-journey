extends SceneTree

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ",message)

func _initialize() -> void:
	var room := preload("res://ui/kitchen_view.gd").new()
	var walk := preload("res://core/motion_state.gd").new()
	room.motion = walk
	room.live = true
	walk.service_bench = Vector2(194,620)
	var s := {"attempt_id":"first","revision":1,"step":"kitchen","branch":"","collection":[],
		"drawer_open":false,"tray":[],"first":{"placed":false}}
	room.tick(0,s,true)
	var bubble := Vector2(176,211)
	check(room.target(bubble)=="mentor","conversation sign")
	check(room.target(Vector2(147,186))=="","floor beside sign")
	check(room.npc_feet("mentor").y>=282,"hat below wall")
	for id in ["mentor","colleague"]:
		check(room.target(room.npc_center(id))==id,"tap "+id)
		check(room.target(room.npc_feet(id)-Vector2(0,104))==id,"hat "+id)
	if room._scene.has_method("hand_angles"):
		for t in [[0,0,0,0],[3,30,105,180],[11,59,359.5,354],[12,0,0,0],[22,10,305,60]]:
			check(room._scene.call("hand_angles",t[0],t[1])==Vector2(t[2],t[3]),"clock "+str(t))
	else:
		check(false,"wall clock")
	for loaded in [false,true]:
		room.has_tray = loaded
		for point in [Vector2(195,122),Vector2(180,110),Vector2(290,85),Vector2(109,140)]:
			check(room.target(point)=="","wall is scenery "+str(point))
		check(walk.go(bubble,"mentor"),"path to mentor")
		for frame in 220:
			room.tick(.016,s,false)
			if walk.advance(.016)=="mentor":
				break
		check(not walk.moving and walk.position.x>room.npc_feet("mentor").x+65,"arrive beside mentor")
		s.branch = "b"
		room.tick(0,s,true)
		check(room.target(bubble)=="","sign disappeared")
		check(walk.go(Vector2.ZERO,"table") and walk.destination==walk.service_bench,"work from below")
		walk.advance(10)
		walk.advance(1)
	for id in ["fridge","table","shelf","colleague"]:
		check(walk.go(Vector2.ZERO,id),"route to "+id)
		walk.stop()
	room.free()
	print("first kitchen failures=",failures)
	quit(1 if failures else 0)
