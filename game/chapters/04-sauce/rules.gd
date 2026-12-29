extends RefCounted

const Attempt := preload("res://core/attempt.gd")
const CHAPTER := "spoon"
const TASK := "trace"
const RESULTS := {
	"gradual":"Добавлял кефир понемногу. Чесночный соус стал таким же густым, как образец.",
	"corrected":"Исправил пробу соусом из своей порции. Подобрал долю кефира для чесночного соуса."
}
const PAIRS := ["original","thick","thin","match_sample"]
const ACTIONS := ["accept","left","right","sample","small","large","more","thicken","apply"]
var state := {}

func start() -> Dictionary:
	state = Attempt.start(CHAPTER,TASK,{"marks":0})
	return state

static func validate(s: Dictionary) -> bool:
	if not Attempt.valid(s,CHAPTER,TASK,11):
		return false
	if not Attempt.integer(s.get("marks"),0,3):
		return false
	if s.marks!=0 and s.get("stage") not in PAIRS:
		return false
	match s.get("stage"):
		"intro","original","choice": return s.route==""
		"thick": return s.route=="gradual"
		"thin": return s.route=="corrected"
		"match_sample","carry": return s.route in RESULTS
	return false

func restore(s: Dictionary) -> bool:
	if not validate(s):
		return false
	state = Attempt.restore(s,["marks"])
	return true

func at_point(p: Vector2, facing: int) -> Dictionary:
	return Attempt.at_point(state,p,facing)

static func ready(s: Dictionary) -> bool:
	return s.get("task")==TASK and s.get("stage")=="carry"

static func candidate(s: Dictionary, action: String) -> Dictionary:
	if not validate(s):
		return {}
	var next := s.duplicate(true)
	next.marks = 0
	match action:
		"accept" when s.stage=="intro": next.stage = "original"
		"left","right" when s.stage in PAIRS:
			var bit := 1 if action=="left" else 2
			if int(s.marks) & bit:
				return {}
			next.marks = int(s.marks) | bit
		"sample" when s.stage=="original" and s.marks==3: next.stage = "choice"
		"small","large" when s.stage=="choice":
			next.stage = "thick" if action=="small" else "thin"
			next.route = "gradual" if action=="small" else "corrected"
		"more" when s.stage=="thick" and s.marks==3: next.stage = "match_sample"
		"thicken" when s.stage=="thin" and s.marks==3: next.stage = "match_sample"
		"apply" when s.stage=="match_sample" and s.marks==3: next.stage = "carry"
		_: return {}
	next.revision += 1
	return next if validate(next) else {}

static func follows(old: Dictionary, data: Dictionary) -> bool:
	return validate(data) and (old.is_empty() or validate(old)) and Attempt.follows(old,data,ACTIONS,candidate)
