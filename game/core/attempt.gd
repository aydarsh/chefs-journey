extends RefCounted

const Navigation := preload("res://core/kitchen_navigation.gd")
const SPAWN := Vector2(194,727)
const MAX_REVISION := 9007199254740990

static func start(chapter: String, task: String, fields: Dictionary) -> Dictionary:
	return {
		"chapter":chapter, "task":task, "task_version":1, "step":"kitchen",
		"attempt_id":Crypto.new().generate_random_bytes(16).hex_encode(),
		"revision":1, "position":[SPAWN.x,SPAWN.y], "facing":1, "stage":"intro", "route":""
	}.merged(fields)

static func integer(value: Variant, low: int, high: int) -> bool:
	return typeof(value) in [TYPE_INT,TYPE_FLOAT] and value>=low and value<=high and value==int(value)

static func valid_id(id: Variant) -> bool:
	return id is String and id.length()==32 and id.is_valid_hex_number() and id==id.to_lower() and id[0] not in ["-","+"]

static func safe(position: Variant, facing: Variant) -> bool:
	if facing not in [-1,1,-1.0,1.0] or not position is Array or position.size()!=2:
		return false
	for value in position:
		if typeof(value) not in [TYPE_INT,TYPE_FLOAT]:
			return false
	var p := Vector2(position[0],position[1])
	return p.is_finite() and Navigation.new().clear_segment(p,p)

static func valid(s: Dictionary, chapter: String, task: String, size: int) -> bool:
	return (s.size()==size and s.get("chapter") in [chapter] and s.get("task") in [task]
		and s.get("step") in ["kitchen"] and s.get("stage") is String and s.get("route") is String
		and valid_id(s.get("attempt_id")) and integer(s.get("task_version"),1,1)
		and integer(s.get("revision"),1,MAX_REVISION) and safe(s.get("position"),s.get("facing")))

# JSON numbers arrive as floats. Restore counters and Vector2 precision before comparing snapshots.
static func restore(s: Dictionary, counters: Array = []) -> Dictionary:
	var next := s.duplicate(true)
	for key in ["task_version","revision","facing"] + counters:
		next[key] = int(s[key])
	var p := Vector2(s.position[0],s.position[1])
	next.position = [p.x,p.y]
	return next

static func at_point(state: Dictionary, p: Vector2, facing: int) -> Dictionary:
	if not safe([p.x,p.y],facing):
		return {}
	var next := state.duplicate(true)
	# A touch transformed into art coordinates may not round-trip through JSON.
	# Pick a safe adjacent pixel, including along furniture edges.
	var point := p.round()
	if not safe([point.x,point.y],facing):
		for candidate: Vector2 in [p.floor(),p.ceil(),Vector2(floorf(p.x),ceilf(p.y)),Vector2(ceilf(p.x),floorf(p.y))]:
			if safe([candidate.x,candidate.y],facing):
				point = candidate
				break
		if not safe([point.x,point.y],facing):
			return {}
	next.position = [point.x,point.y]
	next.facing = facing
	if state != next:
		next.revision += 1
	return next

# An attempt moves by exactly one action or one change of position.
static func follows(old: Dictionary, data: Dictionary, actions: Array, candidate: Callable) -> bool:
	if old.is_empty():
		return data.stage=="intro" and data.revision==1 and data.position==[SPAWN.x,SPAWN.y] and data.facing==1
	if old==data:
		return true
	if data.attempt_id!=old.attempt_id or data.revision!=old.revision+1:
		return false
	if old.position!=data.position or old.facing!=data.facing:
		return at_point(old,Vector2(data.position[0],data.position[1]),int(data.facing))==data
	for action in actions:
		if candidate.call(old,action)==data:
			return true
	return false
