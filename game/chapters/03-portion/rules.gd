extends RefCounted

const Attempt := preload("res://core/attempt.gd")
const CHAPTER := "carrot"
const TASK := "when"
const ACTIONS := ["accept","more","move","enough","little","aside"]
const RESULTS := {
	"early":"Попросил ещё моркови и отмерил порцию для борща.",
	"exact":"Вовремя остановил наставника и отмерил морковь для борща.",
	"extra":"Отмерил морковь для борща и отложил лишнее."
}
# After the stop, the amount on the board can still change. Keep the
# original decision even when all three routes reach the same final bowl.
const STOPPED := {
	"early":[[1,0],[0,1],[1,1],[0,2]],
	"exact":[[2,0],[1,1],[0,2]],
	"extra":[[3,0],[2,1],[1,2],[0,2]]
}
var state := {}

func start() -> Dictionary:
	state = Attempt.start(CHAPTER,TASK,{"board":0,"bowl":0})
	return state

static func validate(s: Dictionary) -> bool:
	if not Attempt.valid(s,CHAPTER,TASK,12):
		return false
	if not Attempt.integer(s.get("board"),0,3) or not Attempt.integer(s.get("bowl"),0,2):
		return false
	match s.get("stage"):
		"intro": return s.route=="" and s.board+s.bowl==0
		"work": return s.route=="" and int(s.board+s.bowl) in [1,2,3]
		"stopped": return s.route in STOPPED and [int(s.board),int(s.bowl)] in STOPPED[s.route]
	return false

func restore(s: Dictionary) -> bool:
	if not validate(s):
		return false
	state = Attempt.restore(s,["board","bowl"])
	return true

func at_point(p: Vector2, facing: int) -> Dictionary:
	return Attempt.at_point(state,p,facing)

static func ready(s: Dictionary) -> bool:
	return s.get("task")==TASK and s.get("stage")=="stopped" and s.get("board")==0 and s.get("bowl")==2

static func candidate(s: Dictionary, action: String) -> Dictionary:
	if not validate(s):
		return {}
	var next := s.duplicate(true)
	var total := int(s.board+s.bowl)
	match action:
		"accept" when s.stage=="intro":
			next.stage = "work"
			next.board = 1
		"more" when s.stage=="work" and total<3:
			next.board += 1
		"move" when s.board>0 and s.bowl<2:
			next.board -= 1
			next.bowl += 1
		"enough" when s.stage=="work":
			next.stage = "stopped"
			next.route = ["early","exact","extra"][total-1]
		"little" when s.route=="early" and s.board==0 and s.bowl==1:
			next.board = 1
		"aside" when s.route=="extra" and s.board==1 and s.bowl==2:
			next.board = 0
		_: return {}
	next.revision += 1
	return next

static func follows(old: Dictionary, data: Dictionary) -> bool:
	return validate(data) and (old.is_empty() or validate(old)) and Attempt.follows(old,data,ACTIONS,candidate)
