extends RefCounted

const Attempt := preload("res://core/attempt.gd")
const CHAPTER := "pear_dessert"
const TASK := "pear"
const RESULTS := {
	"under":"Размял грушу ложкой. Спрятал пюре под яблоками в обеих мисках",
	"over":"Из одной груши сделал пюре и полил им обе порции яблок"
}
const PIECES := {"mash_0":1,"mash_1":2,"mash_2":4,"mash_3":8}
const APPLES := {"apple_0":1,"apple_1":2}
const POUR := {"pour_0":1,"pour_1":2}
const ACTIONS := ["accept","mash_0","mash_1","mash_2","mash_3","under","over","scoop","pour_0","pour_1","apple_0","apple_1","call"]
var state := {}

func start() -> Dictionary:
	state = Attempt.start(CHAPTER,TASK,{"mashed":0,"apples":0,"puree":0,"loaded":false})
	return state

static func validate(s: Dictionary) -> bool:
	if not Attempt.valid(s,CHAPTER,TASK,14):
		return false
	if not Attempt.integer(s.get("mashed"),0,15) or not Attempt.integer(s.get("apples"),0,3) or not Attempt.integer(s.get("puree"),0,3):
		return false
	if not s.get("loaded") is bool or (s.loaded and s.get("stage")!="puree"):
		return false
	if s.route=="":
		if s.puree!=0 or s.apples!=0:
			return false
		match s.get("stage"):
			"intro": return s.mashed==0
			"mash": return s.mashed<15
			"choice": return s.mashed==15
		return false
	if s.get("route") not in RESULTS or s.mashed!=15:
		return false
	match s.get("stage"):
		"puree": return s.puree<3 and s.apples==(0 if s.route=="under" else 3)
		"apples": return s.apples<3 and s.puree==(3 if s.route=="under" else 0)
		"ready","taste": return s.puree==3 and s.apples==3
	return false

func restore(s: Dictionary) -> bool:
	if not validate(s):
		return false
	state = Attempt.restore(s,["mashed","apples","puree"])
	return true

static func repeated_bowl(s: Dictionary, action: String) -> bool:
	return s.stage=="puree" and s.loaded and action in POUR and (int(s.puree) & int(POUR[action]))!=0

static func ready(s: Dictionary) -> bool:
	return s.get("task")==TASK and s.get("stage")=="taste"

static func candidate(s: Dictionary, action: String) -> Dictionary:
	if not validate(s):
		return {}
	var next := s.duplicate(true)
	var stage: String = s.get("stage","")
	if stage=="intro" and action=="accept":
		next.stage = "mash"
	elif stage=="mash" and action in PIECES and not (int(s.mashed) & int(PIECES[action])):
		next.mashed = int(s.mashed) | int(PIECES[action])
		if next.mashed==15:
			next.stage = "choice"
	elif stage=="choice" and action in RESULTS:
		next.route = action
		next.stage = "puree" if action=="under" else "apples"
	elif stage=="apples" and action in APPLES and not (int(s.apples) & int(APPLES[action])):
		next.apples = int(s.apples) | int(APPLES[action])
		if next.apples==3:
			next.stage = "ready" if s.route=="under" else "puree"
	elif stage=="puree" and action=="scoop" and not s.loaded:
		next.loaded = true
	elif stage=="puree" and s.loaded and action in POUR and not repeated_bowl(s,action):
		next.loaded = false
		next.puree = int(s.puree) | int(POUR[action])
		if next.puree==3:
			next.stage = "ready" if s.route=="over" else "apples"
	elif stage=="ready" and action=="call":
		next.stage = "taste"
	else:
		return {}
	next.revision += 1
	return next

func at_point(p: Vector2, facing: int) -> Dictionary:
	return Attempt.at_point(state,p,facing)

static func follows(old: Dictionary, data: Dictionary) -> bool:
	return validate(data) and (old.is_empty() or validate(old)) and Attempt.follows(old,data,ACTIONS,candidate)
