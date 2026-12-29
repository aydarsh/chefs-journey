extends RefCounted

const First := preload("res://chapters/01-carrot/rules.gd")
const Catalog = preload("res://chapters/01-carrot/catalog.gd")
const Attempt := preload("res://core/attempt.gd")
const SPAWN := Attempt.SPAWN
const SCHEMA := 1

var state: Dictionary = _snapshot("", 0, "intro", "", SPAWN, 1)

# Derived facts have one source of truth for transitions and validation.
static func _snapshot(id: String, revision: int, step: String, branch: String, pos: Vector2, facing: int, collection: Array = [], search: Dictionary = {}) -> Dictionary:
	var result := {
		"schema": SCHEMA, "task_version": Catalog.VERSION, "chapter": Catalog.CHAPTER,
		"unlocked": [Catalog.TASK], "completed": [], "diary": {},
		"attempt_id": id, "revision": revision, "step": step, "branch": branch,
		"stage": "cut" if not search.get("cuts", {}).is_empty() else ("collect" if branch else "intro"),
		"assignment": Catalog.TASK if branch else "",
		"question": "ask_" + branch if branch else "",
		"answer": "reply_" + branch if branch else "",
		"return_to": "kitchen" if step == "note" else step,
		"position": [pos.x, pos.y], "facing": facing,
		"hinted": search.get("hinted", false),
		"drawer_open": search.get("drawer_open", false),
		"collection": collection.duplicate(), "active": search.get("active", ""),
		"cuts": search.get("cuts", {}).duplicate(), "bowls": search.get("bowls", []).duplicate(), "tray": search.get("tray", []).duplicate(),
	}

	if not id.is_empty():
		result.first = search.first.duplicate(true) if search.has("first") else First.initial()
	if search.has("last_operation"):
		_record(result, search.last_operation,search.diary.get(Catalog.CHAPTER,""))
	return result

static func _record(profile: Dictionary, operation: String, page: String) -> void:
	profile.completed = [Catalog.TASK]
	profile.diary[Catalog.CHAPTER] = page
	profile.last_operation = operation

static func _completion(id: String, revision: int, hinted: bool) -> Dictionary:
	var done := _snapshot("",revision+1,"complete","",SPAWN,1)
	done.stage = "complete"
	done.hinted = hinted
	var page: String = First.RESULT + First.ENDINGS["colleague" if hinted else ""]
	_record(done, "%s:%s:%d:submit" % [Catalog.CHAPTER,id,revision],page)
	return done

func new_attempt(id: String = "") -> void:
	if id.is_empty():
		id = Crypto.new().generate_random_bytes(16).hex_encode()
	state = _fresh(id, "kitchen")

func abandon(to_menu: bool = false) -> void:
	state = _fresh("", "intro")
	if to_menu:
		state.return_to = "tasks"

func _fresh(id: String, step: String) -> Dictionary:
	var fresh := _snapshot(id, 0 if step == "intro" else 1, step, "", SPAWN, 1)
	if state.has("last_operation"):
		fresh.revision = state.revision + 1
		_record(fresh, state.last_operation,state.diary[Catalog.CHAPTER])
	return fresh

func begin_first(assigned: bool = false) -> void:
	if assigned and state.step=="kitchen" and state.branch=="":
		state = _snapshot(state.attempt_id,state.revision,"kitchen","b",SPAWN,1,[],state)

func move_to(pos: Vector2, facing: int) -> void:
	if state.step != "kitchen" or facing not in [-1, 1] or not pos.is_finite():
		return
	if state.position != [pos.x, pos.y] or state.facing != facing:
		state = _snapshot(state.attempt_id, state.revision + 1, "kitchen", state.branch, pos, facing, state.collection, state)

func apply(action: String, attempt_id: String, revision: int) -> bool:
	if attempt_id != state.attempt_id or revision != state.revision:
		return false
	if state.attempt_id.is_empty():
		return false
	if state.step=="handoff" and action=="submit" and state.tray.size()==3:
		var page: String = First.RESULT + First.ENDINGS[state.first.hint]
		state = _completion(attempt_id,revision,state.hinted)
		state.diary[Catalog.CHAPTER] = page
		return true
	var next := state.duplicate(true)
	if not First.change(next,action):
		return false
	var point := Vector2(state.position[0],state.position[1])
	state = _snapshot(attempt_id,revision+1,next.step,next.branch,point,state.facing,next.collection,next)
	return true

func restore(data: Dictionary) -> bool:
	if not data.get("attempt_id") is String or not data.get("diary") is Dictionary:
		return false
	if data.get("schema") not in [SCHEMA,float(SCHEMA)] or data.get("task_version") not in [Catalog.VERSION,float(Catalog.VERSION)]:
		return false
	if not Attempt.integer(data.get("revision"),0,Attempt.MAX_REVISION) or not Attempt.safe(data.get("position"),data.get("facing")):
		return false
	if data.get("step") not in First.STEPS + ["intro","complete"] or data.get("branch") not in ["","a","b"]:
		return false
	if not data.get("hinted") is bool or not data.get("drawer_open") is bool:
		return false
	data = data.duplicate(true)
	for field in ["schema","task_version","revision","facing"]:
		data[field] = int(data[field])
	var pos := Vector2(data.position[0],data.position[1])
	data.position = [pos.x,pos.y]
	if data.has("last_operation") and not _valid_history(data):
		return false
	var expected := _snapshot("",0,"intro","",SPAWN,1)
	match data.step:
		"complete":
			if not data.has("last_operation"):
				return false
			var page: String = data.diary[Catalog.CHAPTER]
			if data.hinted==(page==First.RESULT+First.ENDINGS[""]):
				return false
			expected = _completion(data.last_operation.split(":")[1],data.revision-1,data.hinted)
			expected.diary[Catalog.CHAPTER] = page
		"intro":
			if data.get("return_to") in ["tasks"]:
				expected.return_to = "tasks"
			if data.has("last_operation"):
				expected.revision = data.revision
				_record(expected,data.last_operation,data.diary[Catalog.CHAPTER])
		_:
			if data.attempt_id.is_empty() or ":" in data.attempt_id or data.revision<1:
				return false
			if not data.get("collection") is Array or not _valid_board(data) or not First.valid(data):
				return false
			if "carrot" in data.collection and not data.drawer_open:
				return false
			expected = _snapshot(data.attempt_id,data.revision,data.step,data.branch,pos,data.facing,[],data)
			if data.branch!="":
				for item in ["carrot","onion","potato"]:
					if item in data.collection:
						expected.collection.append(item)
	if data!=expected:
		return false
	state = expected
	return true

static func _valid_history(data: Dictionary) -> bool:
	if not data.last_operation is String or not First.valid_page(data.diary.get(Catalog.CHAPTER)):
		return false
	var parts: PackedStringArray = data.last_operation.split(":")
	if parts.size()!=4 or parts[0]!=Catalog.CHAPTER or parts[3]!="submit":
		return false
	if parts[1].is_empty() or parts[1]==data.attempt_id:
		return false
	var prior := parts[2].to_int()
	if str(prior)!=parts[2] or prior<1:
		return false
	return prior==data.revision-1 if data.step=="complete" else prior<data.revision-1

# Every cut belongs to either a filled bowl or the one locked vegetable.
static func _valid_board(data: Dictionary) -> bool:
	if not data.get("active") is String or not data.get("cuts") is Dictionary or not data.get("bowls") is Array:
		return false
	if not data.get("tray") is Array or (data.step=="handoff" and data.tray.is_empty()):
		return false
	if not data.tray.is_empty():
		if data.tray.size()!=3 or data.tray!=data.bowls or data.step in ["board","question","answer"]:
			return false
	if data.step=="board" or not data.cuts.is_empty():
		if data.collection!=["carrot","onion","potato"] or data.branch=="":
			return false
	var counts := {}
	for item in data.bowls:
		if item not in First.ITEMS or item in counts:
			return false
		counts[item] = 3
	if data.active!="":
		if data.active not in First.ITEMS or data.active in counts:
			return false
		counts[data.active] = data.cuts.get(data.active)
	if counts.size()!=data.cuts.size():
		return false
	for item in counts:
		var n: Variant = data.cuts.get(item)
		if n not in [0,3,0.0,3.0] or n!=counts[item]:
			return false
		data.cuts[item] = int(n)
	return true
