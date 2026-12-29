extends RefCounted

const ITEMS := ["onion","potato","carrot"]
const SHAPES := ["shape_rings","shape_wedges","shape_rounds"]
const ENDINGS := {
	"": "Заметил рыжий кончик.",
	"colleague": "У мойки подсказали про укроп.",
	"fridge": "Выручила записка из холодильника.",
}
const RESULT := "Нашёл овощи для супа. Лук нарезал кольцами, картофель дольками, морковь кружочками. "
const STEPS := ["kitchen","question","answer","note","shelf","fridge","colleague","table","board","handoff","help_onion","help_potato"]

static func valid_page(value: Variant) -> bool:
	if not value is String:
		return false
	for suffix in ENDINGS.values():
		if value == RESULT + suffix:
			return true
	return false

static func initial() -> Dictionary:
	return {"fridge_stage":"unseen","drawer":false,"hint":"","unloaded":[],"placed":false,"shape":"","wrong":false}

static func fridge_stage(f: Dictionary) -> String:
	return f.fridge_stage

static func can_check(s: Dictionary) -> bool:
	return s.branch!="" and "carrot" not in s.collection and fridge_stage(s.first)!="unseen" and s.first.hint!="colleague"

static func valid(s: Dictionary) -> bool:
	if not s.get("first") is Dictionary or s.step not in STEPS:
		return false
	var f: Dictionary = s.first
	if f.size()!=initial().size() or not f.get("unloaded") is Array or f.get("hint") not in ENDINGS:
		return false
	if f.get("fridge_stage") not in ["unseen","empty","note"]:
		return false
	if f.fridge_stage=="unseen" and s.hinted or f.hint=="fridge" and f.fridge_stage!="note":
		return false
	if f.fridge_stage=="note" and not s.hinted and "carrot" not in s.collection:
		return false
	if not f.get("drawer") is bool or not f.get("placed") is bool or not f.get("wrong") is bool:
		return false
	if f.get("shape") not in [""]+SHAPES or s.hinted!=(f.hint!=""):
		return false
	if s.branch=="" and (f!=initial() or s.step not in ["kitchen","question","colleague"]):
		return false
	if s.step=="answer" and (s.hinted or s.drawer_open or not s.collection.is_empty()):
		return false
	if f.drawer and (s.step!="table" or "potato" in s.collection):
		return false
	if f.placed and s.collection.size()!=3:
		return false
	if not f.placed and not f.unloaded.is_empty():
		return false
	var seen := []
	for id in f.unloaded:
		if id not in ITEMS or id in seen:
			return false
		seen.append(id)
	if (s.step=="board" or not s.cuts.is_empty()) and f.unloaded.size()!=3:
		return false
	if s.active=="":
		return f.shape=="" and not f.wrong
	var count: int = s.cuts[s.active]
	return (not f.wrong or count==3) and (count==0 or f.shape==SHAPES[ITEMS.find(s.active)])

# Work on a private candidate. Only GameRules publishes a revision.
static func change(s: Dictionary, action: String) -> bool:
	var f: Dictionary = s.first
	var assigned: bool = s.branch!=""
	match [s.step,action]:
		["kitchen","mentor"], ["kitchen","call_mentor"]:
			s.step = "handoff" if not s.tray.is_empty() else "question"
		["question","a"], ["question","b"] when not assigned:
			s.branch = action
			s.step = "answer" if action=="a" else "kitchen"
		["answer","back"]:
			s.branch = ""
			s.step = "question"
		["question","help_onion"], ["question","help_potato"] when assigned:
			s.step = action
		["question","open"], ["kitchen","open"], ["answer","open"] when assigned:
			s.step = "note"
		["note","close"]:
			s.step = "kitchen"
		["kitchen","colleague"], ["kitchen","shelf"], ["kitchen","fridge"], ["kitchen","table"]:
			if not assigned and action!="colleague":
				return false
			s.step = action
		["fridge","open_drawer"] when assigned and fridge_stage(f)=="unseen":
			f.fridge_stage = "empty"
		["fridge","inspect_fridge"] when assigned and fridge_stage(f)=="empty":
			f.fridge_stage = "note"
			if "carrot" not in s.collection and f.hint=="":
				f.hint = "fridge"
				s.hinted = true
		["colleague","check_together"] when can_check(s):
			f.hint = "colleague"
			s.hinted = true
			s.drawer_open = true
			s.step = "shelf"
		["shelf","move_dill"] when not s.drawer_open and "carrot" not in s.collection:
			s.drawer_open = true
		["shelf","release_dill"] when s.drawer_open and "carrot" not in s.collection:
			s.drawer_open = false
		["shelf","take_onion"], ["shelf","grab"], ["table","take_potato"]:
			var id := "carrot" if action=="grab" else action.trim_prefix("take_")
			if id in s.collection or (id=="carrot" and not s.drawer_open) or (id=="potato" and not f.drawer):
				return false
			s.collection.append(id)
			s.collection.sort()
			f.drawer = false
			f.placed = id=="potato" and s.collection.size()==3
		["table","drawer"] when "potato" not in s.collection:
			f.drawer = not f.drawer
		["table","place"] when s.collection.size()==3 and not f.placed:
			f.placed = true
		["table","board"] when f.unloaded.size()==3 and s.tray.is_empty():
			s.step = "board"
		["table","take_tray"], ["board","take_tray"] when s.bowls.size()==3 and s.tray.is_empty():
			s.tray = s.bowls.duplicate()
			s.step = "kitchen"
		[_, "back"] when s.step!="kitchen":
			f.drawer = false
			s.step = "kitchen"
		["table",_] when action.begins_with("unload_") and f.placed:
			var id := action.trim_prefix("unload_")
			if id not in s.collection or id in f.unloaded:
				return false
			f.unloaded.append(id)
		["board",_]:
			return board(s,action)
		_:
			return false
	return true

static func board(s: Dictionary, action: String) -> bool:
	var f: Dictionary = s.first
	var item: String = s.active
	if item=="" and action.begins_with("pick_"):
		var id := action.trim_prefix("pick_")
		if id not in ITEMS or id in s.bowls:
			return false
		s.active = id
		s.cuts[id] = 0
		return true
	if item=="":
		return false
	var count: int = s.cuts[item]
	if count==0 and action in SHAPES:
		f.shape = action
	elif count==0 and action=="change_shape" and f.shape!="":
		f.shape = ""
	elif count==0 and action=="cut" and f.shape==SHAPES[ITEMS.find(item)]:
		s.cuts[item] = 3
	elif count==3 and action.begins_with("bowl_") and action.trim_prefix("bowl_") in ITEMS:
		f.wrong = action!="bowl_"+item
		if not f.wrong:
			s.bowls.append(item)
			s.active = ""
			f.shape = ""
	else:
		return false
	return true
