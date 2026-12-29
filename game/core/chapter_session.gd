extends RefCounted

const Profile = preload("res://core/profile.gd")

# A chapter owns one attempt or displays the last confirmed page.
var chapter := ""
var rules
var active := false
var reading := false
var from_list := false
var underneath := ""
var paused := ""
var destination := ""

var operation := ""
var base := {}
var expected := {}
var target := ""

func restore_attempt(attempt: Dictionary) -> void:
	rules.restore(attempt)

func view(h) -> Dictionary:
	if not reading:
		return rules.state
	var record: Dictionary = h.store.profile.chapters[chapter]
	var page: Dictionary = record.page.duplicate()
	page.merge({"chapter":chapter,"step":"kitchen","stage":"done","in_progress":not record.attempt.is_empty()})
	return page

func open(h, diary: bool, reset := false) -> void:
	var previous: String = Profile.CHAPTERS[Profile.CHAPTERS.find(chapter)-1]
	var chapters: Dictionary = h.store.profile.get("chapters",{})
	if operation!="" or chapters.get(previous,{}).get("page",{}).is_empty():
		return
	var attempt: Dictionary = h.store.chapter_attempt(chapter)
	if diary or reset:
		if (diary and chapters[chapter].page.is_empty()) or (reset and attempt.is_empty()):
			return
		active = true
		reading = diary
		from_list = reset
		if reset:
			restore_attempt(attempt)
		h.enter()
		h.modal = rules.TASK+"_diary" if diary else "reset"
		return
	if attempt.is_empty():
		write(h,Profile.MODELS[chapter].new().start(),"","start")
		return
	# A staged result is only a proposal. Offer to retry the exact delivery.
	var refused: Dictionary = h.store.refused_delivery(chapter)
	if refused.is_empty():
		write(h,attempt,"","start")
		return
	restore_attempt(attempt)
	active = true
	reading = false
	from_list = false
	h.enter()
	base = h.store.profile.duplicate(true)
	expected = refused
	operation = "finish"
	target = rules.TASK+"_done"
	h.verifying = false
	h.failure_origin = "morning_shelf" if chapter=="label" else rules.TASK+"_table"
	h.modal = "error"

func write(h, data: Dictionary, panel: String, kind := "step") -> void:
	if operation!="" or (data.is_empty() and kind not in ["reset","finish"]):
		return
	expected = h.store.candidate_finish(chapter) if kind=="finish" else h.store.candidate_chapter(chapter,data)
	if expected.is_empty():
		return
	base = h.store.profile.duplicate(true)
	target = panel
	operation = kind
	h.failure_origin = h.modal
	commit(h)

func commit(h) -> void:
	if h.store.profile!=base:
		h.verifying = true
		h.modal = "error"
		return
	h.store.operation = operation
	var ok: bool = h.store.finish(chapter) if operation=="finish" else h.store.save_chapter(chapter,expected.chapters[chapter].attempt)
	h.store.operation = ""
	if ok and h.store.profile==expected:
		apply_result(h)
		return
	h.motion.stop()
	h.modal = "error"
	if active and not reading:
		h.sync_position()
	verify(h)

# A lost reply can follow publication. Only the original primary permits
# another write. A third snapshot must never trigger a second submission.
func verify(h) -> void:
	h.verifying = true
	h.store.load_profile()
	if h.store.unreadable:
		return
	if h.store.profile==expected:
		if h.store.recovered:
			if not h.store.repair():
				return
			h.delivery_recovered = true
		apply_result(h)
	elif not h.store.recovered and h.store.profile==base:
		h.verifying = false

func resolve(h, action: String) -> void:
	if operation=="":
		return
	if h.verifying:
		if action=="retry":
			verify(h)
	elif action=="back":
		h.modal = h.failure_origin
		clear_pending()
	elif action=="retry":
		commit(h)

func clear_pending() -> void:
	operation = ""
	base = {}
	expected = {}

func apply_result(h) -> void:
	var kind := operation
	h.verifying = false
	clear_pending()
	if kind in ["leave","reset"]:
		menu(h)
		return
	reading = kind=="finish"
	if not reading:
		restore_attempt(h.store.chapter_attempt(chapter))
	if kind=="start":
		active = true
		from_list = false
		underneath = ""
		h.enter()
	elif not reading:
		h.sync_position()
	h.modal = target

func menu(h) -> void:
	active = false
	reading = false
	from_list = false
	h.enter()
	h.modal = h.entry_panel()

func stop_walk(h, panel: String) -> void:
	h.router.arrival.clear()
	h.motion.stop()
	var next: Dictionary = rules.at_point(h.checkpoint_position(),h.motion.facing)
	if next==rules.state:
		h.modal = panel
	else:
		write(h,next,panel)

func walk(h, point: Vector2, dest: String) -> void:
	if not active or reading or operation!="" or h.modal!="":
		return
	if dest=="note":
		h.act("note")
		return
	if dest not in ["","mentor","table","colleague"] and not (chapter=="label" and dest=="fridge"):
		return
	if h.motion.approaching(dest) and (dest!="" or h.motion.destination==point):
		return
	if h.motion.moving:
		stop_walk(h,"")
		if h.modal!="":
			return
	h.message = ""
	if h.motion.go(point,dest):
		destination = dest
		h.router.expect(rules.state,h.motion.route_id)
	else:
		h.message = "Сюда не пройти"

func arrive(h, dest: String) -> void:
	if not active or reading or h.modal!="" or h.motion.moving or dest!=destination:
		return
	if not h.router.consume(rules.state,h.motion.route_id):
		return
	var panel := ""
	if dest=="mentor":
		panel = rules.TASK+"_mentor"
	elif dest=="colleague":
		panel = "colleague"
	elif dest!="":
		if rules.state.stage=="intro":
			h.message = "Сначала поговори с наставником"
		else:
			panel = station(h,dest)
	stop_walk(h,panel)

func station(_h, _dest: String) -> String:
	return rules.TASK+"_table"

func act(h, action: String) -> void:
	if not active or operation!="":
		return
	var panel: String = h.modal
	h.message = ""
	if reading:
		page_action(h,panel,action)
		return
	if panel in ["exit","reset"]:
		if action in ["stay","back"]:
			if from_list:
				menu(h)
			else:
				h.modal = "exit" if panel=="reset" else paused
		elif action=="reset" and panel=="exit":
			h.modal = "reset"
		elif action=="leave":
			write(h,{} if panel=="reset" else rules.state,"","reset" if panel=="reset" else "leave")
		return
	if h.motion.moving:
		if action in ["back","stop","exit"]:
			paused = ""
			stop_walk(h,"exit" if action=="exit" else "")
			return
		if action!="note" and not (chapter=="pear_dessert" and action=="mentor"):
			return
		stop_walk(h,"")
		if h.modal!="":
			return
	var note: String = rules.TASK+"_note"
	if action=="exit" or (action=="back" and panel==""):
		paused = panel
		h.modal = "exit"
	elif action in ["back","close"]:
		h.modal = underneath if panel==note else ""
	elif action=="note" and panel!=note and rules.state.stage!="intro":
		underneath = panel
		h.modal = note
	else:
		chapter_action(h,panel,action)

func page_action(_h, _panel: String, _action: String) -> void:
	pass

func chapter_action(_h, _panel: String, _action: String) -> void:
	pass
