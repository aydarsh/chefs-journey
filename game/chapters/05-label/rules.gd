extends RefCounted

const Attempt := preload("res://core/attempt.gd")
const CHAPTER := "label"
const TASK := "morning"
const RESULTS := {
	"turn":"Упаковал говяжью лопатку и повернул свёрток надписью к проходу.",
	"copy":"Упаковал говяжью лопатку и наклеил вторую этикетку на торец."
}
const ACTIONS := ["accept","seal","label","narrow","wide","call","turn","copy"]
var state := {}

func start() -> Dictionary:
	state = Attempt.start(CHAPTER,TASK,{"slot":""})
	return state

static func validate(s: Dictionary) -> bool:
	if not Attempt.valid(s,CHAPTER,TASK,11):
		return false
	if s.get("slot") not in ["","narrow","wide"] or s.get("route") not in ["","turn","copy"]:
		return false
	if s.slot=="":
		return s.route=="" and s.get("stage") in ["intro","wrap","sealed","parcel"]
	if s.route=="":
		return s.get("stage") in ["shelf","blocked"]
	return (s.route=="copy" or s.slot=="wide") and s.get("stage") in ["shelf","found"]

func restore(s: Dictionary) -> bool:
	if not validate(s):
		return false
	state = Attempt.restore(s)
	return true

func at_point(p: Vector2, facing: int) -> Dictionary:
	return Attempt.at_point(state,p,facing)

static func ready(s: Dictionary) -> bool:
	return s.get("task")==TASK and s.get("stage")=="found"

static func candidate(s: Dictionary, action: String) -> Dictionary:
	if not validate(s):
		return {}
	var next := s.duplicate(true)
	var hidden: bool = s.stage in ["shelf","blocked"] and s.route==""
	match action:
		"accept" when s.stage=="intro": next.stage = "wrap"
		"seal" when s.stage=="wrap": next.stage = "sealed"
		"label" when s.stage=="sealed": next.stage = "parcel"
		"narrow","wide" when s.stage=="parcel":
			next.slot = action
			next.stage = "shelf"
		"call" when s.stage=="shelf": next.stage = "blocked" if hidden else "found"
		"wide" when hidden and s.slot=="narrow":
			next.slot = "wide"
		"turn","copy" when hidden and (action=="copy" or s.slot=="wide"):
			next.route = action
			# After an early call the mentor is already watching.
			if s.stage=="blocked":
				next.stage = "found"
		_: return {}
	next.revision += 1
	return next if validate(next) else {}

static func follows(old: Dictionary, data: Dictionary) -> bool:
	return validate(data) and (old.is_empty() or validate(old)) and Attempt.follows(old,data,ACTIONS,candidate)
