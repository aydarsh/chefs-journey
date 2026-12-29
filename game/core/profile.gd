extends RefCounted

const Rules := preload("res://chapters/01-carrot/attempt.gd")
const Catalog := preload("res://chapters/01-carrot/catalog.gd")
const Attempt := preload("res://core/attempt.gd")
const Pear := preload("res://chapters/02-pear/rules.gd")
const When := preload("res://chapters/03-portion/rules.gd")
const Trace := preload("res://chapters/04-sauce/rules.gd")
const Morning := preload("res://chapters/05-label/rules.gd")

const SCHEMA := Rules.SCHEMA
const FIRST := Catalog.CHAPTER
const SECOND := Pear.CHAPTER
const THIRD := When.CHAPTER
const FOURTH := Trace.CHAPTER
const FIFTH := Morning.CHAPTER
const CHAPTERS := [FIRST,SECOND,THIRD,FOURTH,FIFTH]
const MODELS := {SECOND:Pear,THIRD:When,FOURTH:Trace,FIFTH:Morning}
const ENVELOPE := ["schema","task_version","chapter","completed","unlocked","diary","last_operation"]

static func valid_revision(value: Variant) -> bool:
	return Attempt.integer(value,1,Attempt.MAX_REVISION)

static func entry(state: Dictionary) -> Dictionary:
	var record := {"task_version":Catalog.VERSION,"attempt":{},"page":{},"last_operation":state.get("last_operation","")}
	if not record.last_operation.is_empty():
		record.page = {"key":record.last_operation,"task_version":Catalog.VERSION,"result":state.diary[FIRST]}
	if state.attempt_id.is_empty():
		record["idle"] = {"step":state.step,"revision":state.revision,"return_to":state.return_to,"hinted":state.hinted}
	else:
		record.attempt = state.duplicate(true)
		for field in ENVELOPE:
			record.attempt.erase(field)
	return record

static func initial(state: Dictionary) -> Dictionary:
	var intro: bool = state.step=="intro" and state.return_to=="intro" and state.diary.is_empty()
	var chapters := {FIRST:entry(state)}
	for id in MODELS:
		chapters[id] = {"task_version":1,"attempt":{},"page":{},"last_operation":""}
	return {
		"schema":SCHEMA, "revision":int(state.revision)+1,
		"start_screen":"intro" if intro else "tasks", "selected_chapter_id":FIRST,
		"chapters":chapters
	}

static func _valid_record(record: Dictionary) -> bool:
	return (record.get("task_version") in [1,1.0] and record.get("attempt") is Dictionary
		and record.get("page") is Dictionary and record.get("last_operation") is String)

# Rebuild the first chapter's view of the profile. Re-encoding below catches
# missing fields that would otherwise inherit a default from a fresh game.
static func project(record: Dictionary) -> Dictionary:
	if not _valid_record(record):
		return {}
	var game := Rules.new()
	var state := game.state.duplicate(true)
	if record.attempt.is_empty():
		var idle: Variant = record.get("idle")
		if not idle is Dictionary or idle.get("step") not in ["intro","complete"]:
			return {}
		state.merge(idle,true)
		if state.step=="complete":
			state.stage = "complete"
	else:
		state.merge(record.attempt,true)
	if not record.last_operation.is_empty():
		if not Rules.First.valid_page(record.page.get("result")):
			return {}
		Rules._record(state,record.last_operation,record.page.result)
	if not game.restore(state):
		return {}
	# Restore normalizes JSON numbers. Match field sets before replacing the
	# numeric values, so no missing or extra fields can slip into a snapshot.
	var canonical := entry(game.state)
	if record.size()!=canonical.size() or not record.has_all(canonical.keys()):
		return {}
	var key := "idle" if record.attempt.is_empty() else "attempt"
	if record[key].size()!=canonical[key].size() or not record[key].has_all(canonical[key].keys()):
		return {}
	if not record.page.is_empty():
		if record.page.get("task_version") not in [1,1.0]:
			return {}
		record.page.task_version = 1
	if record.page!=canonical.page:
		return {}
	record.merge(canonical,true)
	return game.state

static func _valid_page(page: Dictionary, id: String) -> bool:
	var model = MODELS[id]
	if page.size()!=5 or page.get("task_version") not in [1,1.0] or page.get("task") not in [model.TASK]:
		return false
	if page.get("route") not in model.RESULTS or page.get("result") not in [model.RESULTS[page.route]]:
		return false
	if not page.get("key") is String:
		return false
	var parts: PackedStringArray = page.key.split(":")
	if parts.size()!=5 or parts[0]!=id or not Attempt.valid_id(parts[1]) or parts[3]!="deliver" or parts[4]!=page.route:
		return false
	var revision := parts[2].to_int()
	if not valid_revision(revision) or str(revision)!=parts[2]:
		return false
	page.task_version = 1
	return true

static func validate(data: Dictionary) -> bool:
	if data.size()!=5 or data.get("schema") not in [SCHEMA,float(SCHEMA)] or not valid_revision(data.get("revision")):
		return false
	if data.get("start_screen") not in ["intro","tasks"] or data.get("selected_chapter_id") not in CHAPTERS:
		return false
	if not data.get("chapters") is Dictionary or data.chapters.size()!=CHAPTERS.size():
		return false
	var unlocked := true
	var owners := {}
	for id in CHAPTERS:
		var record: Variant = data.chapters.get(id)
		if not record is Dictionary or not _valid_record(record):
			return false
		if not unlocked and (id==data.selected_chapter_id or not record.attempt.is_empty() or not record.page.is_empty()):
			return false
		if id==FIRST:
			var first := project(record)
			if first.is_empty():
				return false
			if data.start_screen=="intro" and (first.step!="intro" or first.return_to!="intro" or not first.diary.is_empty()):
				return false
		else:
			if record.size()!=4 or record.page.get("key","") not in [record.last_operation]:
				return false
			record.task_version = 1
			if not record.page.is_empty() and not _valid_page(record.page,id):
				return false
			if not record.attempt.is_empty():
				var model = MODELS[id].new()
				if not model.restore(record.attempt):
					return false
				record.attempt = model.state
		unlocked = not record.page.is_empty()
		if unlocked:
			var owner: String = record.last_operation.split(":")[1]
			if owners.has(owner):
				return false
			owners[owner] = true
		if not record.attempt.is_empty():
			if owners.has(record.attempt.attempt_id):
				return false
			owners[record.attempt.attempt_id] = true
	data.schema = SCHEMA
	data.revision = int(data.revision)
	return true

static func with_first(profile: Dictionary, state: Dictionary) -> Dictionary:
	var game := Rules.new()
	if not game.restore(state):
		return {}
	var next := initial(game.state)
	if not profile.is_empty():
		for id in MODELS:
			next.chapters[id] = profile.chapters[id].duplicate(true)
		next.revision = int(profile.revision)+1
	return next

static func select(profile: Dictionary, id: String) -> Dictionary:
	if profile.is_empty():
		return {}
	var index := CHAPTERS.find(id)
	if index<0 and id!="":
		return {}
	if index>0 and profile.chapters[CHAPTERS[index-1]].page.is_empty():
		return {}
	var next := profile.duplicate(true)
	next.revision = int(profile.revision)+1
	next.start_screen = "tasks"
	if id!="":
		next.selected_chapter_id = id
	return next

static func with_attempt(profile: Dictionary, id: String, data: Dictionary) -> Dictionary:
	if id not in MODELS:
		return {}
	var next := select(profile,id)
	if next.is_empty():
		return {}
	var record: Dictionary = next.chapters[id]
	if data.is_empty():
		if record.attempt.is_empty():
			return {}
	elif not MODELS[id].follows(record.attempt,data):
		return {}
	record.attempt = data.duplicate(true)
	return next if validate(next) else {}

# Derive both the diary and the operation key from the committed attempt.
static func delivery(base: Dictionary, id: String) -> Dictionary:
	if id not in MODELS or base.is_empty():
		return {}
	var s: Dictionary = base.chapters[id].attempt
	var model = MODELS[id]
	if not model.ready(s) or not model.validate(s):
		return {}
	var next := select(base,id)
	if next.is_empty():
		return {}
	var record: Dictionary = next.chapters[id]
	record.last_operation = "%s:%s:%d:deliver:%s" % [id,s.attempt_id,s.revision,s.route]
	record.page = {"task":model.TASK,"task_version":1,"key":record.last_operation,
		"route":s.route,"result":model.RESULTS[s.route]}
	record.attempt = {}
	return next
