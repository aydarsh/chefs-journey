extends RefCounted

const Art = preload("res://ui/props.gd")
const FIRST_ROOM = preload("res://assets/kitchen/background.png")
const SIGN := Vector2(176,211)
const AXIS := Vector2(659,186.5)
var morning := preload("res://chapters/05-label/art.gd").new()
var angles := Vector2.INF
var _remaining := 0.0

func hand_angles(hour: int, minute: int) -> Vector2:
	return Vector2((hour%12)*30 + minute*.5,minute*6)

func sync_clock(delta: float) -> bool:
	_remaining -= delta
	if _remaining>0:
		return false
	_remaining = 1.0
	var local := Time.get_time_dict_from_system(false)
	var next := hand_angles(local.hour,local.minute)
	if angles==next:
		return false
	angles = next
	return true

func first_target(room, p: Vector2) -> String:
	if state.get("branch","")=="" and p.distance_to(SIGN)<=25:
		return "mentor"
	for id in room.staff.IDS:
		var local: Vector2 = p - room.npc_feet(id)
		var width := 21 if local.y>-24 else 31
		if local.y>=-113 and local.y<=2 and absf(local.x)<=width:
			return id
	for id in ["shelf","table","fridge"]:
		if room.OBJECTS[id].has_point(p):
			return id
	return ""

func shared_target(room, p: Vector2) -> String:
	if state.get("stage")=="intro" and p.distance_to(SIGN)<=25:
		return "mentor"
	for id in room.staff.IDS:
		var local: Vector2 = p-room.npc_feet(id)
		if Rect2(-32,-114,64,117).has_point(local):
			return id
	if state.get("task")=="morning" and room.OBJECTS.fridge.has_point(p):
		return "fridge"
	return "table" if TABLE.has_point(p) else ""

func draw_sign(room) -> void:
	if state.get("branch","")!="" or state.get("step")!="kitchen":
		return
	room.draw_circle(SIGN+Vector2(0,3),25,Color("11363640"),true,-1,true)
	room.draw_circle(SIGN,25,Color.WHITE,true,-1,true)
	for x in [-6,0,6]:
		room.draw_circle(SIGN+Vector2(x,0),2.3,Color("113841"),true,-1,true)

func _wall(room) -> void:
	# All wall details share the illustration's native pixel coordinates.
	room.draw_set_transform(Vector2.ZERO,0,room.ART/FIRST_ROOM.get_size())
	room.draw_texture(FIRST_ROOM,Vector2.ZERO)
	room.draw_texture_rect(Art.DIVIDER,Rect2(278,148,285,88),false)
	if not angles.is_finite():
		sync_clock(1)
	for i in 2:
		var end := AXIS+Vector2.UP.rotated(deg_to_rad(angles[i]))*(29 if i==0 else 35)
		var color := Color("123841") if i==0 else Color("00786c")
		var width := 7 if i==0 else 5
		room.draw_line(AXIS,end,color,width,true)
		room.draw_circle(end,width*.5,color,true,-1,true)
	room.draw_circle(AXIS,7,Color("143d40"),true,-1,true)
	room.draw_circle(AXIS,4,Color("ed9c23"),true,-1,true)
	room.draw_set_transform(Vector2.ZERO)

const TABLE := Rect2(115,373,160,152)
var state := {}
var clock := 0.0
var _attempt := ""

func update(data: Dictionary, delta: float) -> void:
	state = data
	if _attempt!=data.attempt_id:
		_attempt = data.attempt_id
		clock = 0.0
		_remaining = 0.0
	clock += delta

func pose(room, actor) -> void:
	if room.shared:
		if state.get("task")=="morning" and actor.id=="student" and state.stage=="parcel":
			actor.parcel = "morning"
			actor.morning_art = morning
		if actor.id!="colleague":
			return
		if state.get("task") in ["pear","when","trace","morning"]:
			actor.washing = room.staff.sorting(room.motion)
			actor.work_phase = clock*4.6
		return
	if actor.id=="student":
		if room.has_tray:
			actor.parcel = "soup"
		elif state.get("branch","")!="" and state.has("first") and not state.first.placed:
			actor.parcel = "basket"
			actor.produce = room.collected
	elif actor.id=="colleague" and room.staff.feet.colleague.distance_to(room.staff.SINK)<1:
		actor.washing = not room.motion.approaching("colleague")
		actor.work_phase = clock*4.6

func draw(room) -> void:
	if room.shared:
		_wall(room)
		if state.get("task")=="morning":
			morning.table(room,state)
		elif state.get("task")=="trace":
			preload("res://chapters/04-sauce/art.gd").kitchen(room,state)
		elif state.get("task")=="when":
			preload("res://chapters/03-portion/art.gd").kitchen(room,state)
		elif state.get("task")=="pear":
			preload("res://chapters/02-pear/art.gd").kitchen(room,state)
	else:
		_search(room)

func _search(room) -> void:
	_wall(room)
	room.draw_texture_rect(room.WORKTOP,Rect2(115.5,373.5,159,111),false)
	var first: Dictionary = state.get("first",{})
	var opened: bool = first.get("drawer",false)
	Art.potato_drawer(room,Rect2(128,464,134,70) if opened else Rect2(130,487,130,28),opened,false)
	Art.rack(room,Rect2(314,253,77,184),room.collected,state.get("drawer_open",false))
	if room.has_tray:
		return
	var waiting: bool = state.get("branch","")==""
	var placed: bool = first.get("placed",false)
	if waiting or placed:
		var left: Array = room.collected.duplicate()
		for item in first.get("unloaded",[]):
			left.erase(item)
		Art.basket(room,Rect2(120,377,44,45),left)
	for i in 3:
		var id: String = ["onion","potato","carrot"][i]
		var box := Rect2(165+35*i,384,34,35) if waiting or placed else Rect2(122+49*i,380,46,42)
		if id in state.get("bowls",[]):
			Art.soup_bowl(room,box,i)
		elif id in first.get("unloaded",[]):
			Art.vegetable(room,box,id)
		else:
			Art.prop(room,box,"bowl")
