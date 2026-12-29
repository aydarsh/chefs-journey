extends "res://core/chapter_session.gd"

const Morning = preload("res://chapters/05-label/rules.gd")
const Trace = preload("res://chapters/04-sauce/rules.gd")
var morning_play := preload("res://chapters/05-label/play.gd").new()
var trace_play := preload("res://chapters/04-sauce/play.gd").new()
var pending_animation := ""

func playing_trace() -> bool:
	return active and not reading and chapter=="spoon"

func playing_morning() -> bool:
	return active and not reading and chapter=="label"

func restore_attempt(attempt: Dictionary) -> void:
	if rules==null or chapter!=attempt.chapter:
		chapter = attempt.chapter
		rules = Trace.new() if chapter=="spoon" else Morning.new()
	super.restore_attempt(attempt)

func view(h) -> Dictionary:
	var page := super.view(h)
	if reading:
		if chapter=="spoon":
			page.marks = 0
		elif h.modal=="morning_done":
			# The close-up keeps the parcel in its final place. The diary
			# records only the method, independently of the shelf layout.
			page.slot = rules.state.slot
	return page

func cancel_morning(h) -> void:
	morning_play.cancel()
	if playing_morning() and h.modal=="morning_table" and rules.state.stage=="parcel":
		h.modal = ""

func tick(h, delta: float) -> void:
	if playing_morning() or h.modal=="morning_done":
		if morning_play.advance(h.hud,delta)=="label" and h.modal=="morning_table":
			h.modal = ""
			h.refresh()
	elif playing_trace() or h.modal=="trace_done":
		trace_play.advance(h,delta)

func choose(h, id: String, diary := false) -> void:
	if operation!="" or id not in ["spoon","label"]:
		return
	chapter = id
	rules = Trace.new() if chapter=="spoon" else Morning.new()
	trace_play.cancel()
	morning_play.cancel()
	open(h,diary)

func clear_pending() -> void:
	super.clear_pending()
	pending_animation = ""

func apply_result(h) -> void:
	var recognized := false
	if operation=="step":
		var next: Dictionary = expected.chapters[chapter].attempt
		if playing_morning():
			recognized = next.stage=="found" and rules.state.stage in ["shelf","blocked"]
			if pending_animation!="":
				morning_play.committed(rules.state,next,pending_animation)
		elif playing_trace() and target=="trace_table":
			trace_play.committed(rules.state,next)
	super.apply_result(h)
	if recognized:
		# Save the correction before submitting. A resumed movement at this
		# checkpoint must never submit it again.
		write(h,{},"morning_done","finish")
		if h.modal=="error":
			morning_play.cancel()

func menu(h) -> void:
	trace_play.cancel()
	morning_play.cancel()
	super.menu(h)
	h.hud.chapter_list.to_end()

func station(h, dest: String) -> String:
	if playing_trace():
		return super.station(h,dest)
	if rules.state.stage in ["wrap","sealed"]:
		if dest=="table":
			return "morning_table"
		h.message = "Упакуй лопатку"
	elif dest=="fridge":
		return "morning_shelf"
	else:
		h.message = "Коснись холодильника"
	return ""

func act(h, action: String) -> void:
	trace_play.release()
	if morning_play.busy():
		if reading or action not in ["back","close"]:
			return
		cancel_morning(h)
		h.modal = ""
		return
	super.act(h,action)

func page_action(h, panel: String, action: String) -> void:
	if action in ["menu","back"]:
		menu(h)
	elif panel=="trace_done" and action=="open_trace" and not trace_play.comparing(h.hud.state):
		h.modal = "trace_diary"
	elif panel=="morning_done" and action=="open_morning":
		h.modal = "morning_diary"
	elif panel in ["trace_diary","morning_diary"] and action=="replay_final" and h.store.chapter_attempt(chapter).is_empty():
		choose(h,chapter)

func chapter_action(h, panel: String, action: String) -> void:
	var s: Dictionary = rules.state
	if playing_morning():
		morning_action(h,panel,action)
	elif action=="accept" and panel=="trace_mentor":
		write(h,Trace.candidate(s,action),"")
	elif panel=="trace_table" and action!="accept":
		if trace_play.busy() or h.hud.modal!=panel or h.hud.state!=s:
			return
		if action in ["guess_left","guess_right","guess_equal","compare_again"]:
			trace_play.answer(s,action)
			return
		if action in ["sample","more","thicken","apply"] and not trace_play.answered(s):
			return
		if action=="give" and s.stage=="carry":
			write(h,{},"trace_done","finish")
		else:
			write(h,Trace.candidate(s,action),panel)

func morning_action(h, panel: String, action: String) -> void:
	var s: Dictionary = rules.state
	if h.hud.modal!=panel or h.hud.state!=s:
		return
	if not h.hud.zones.has(action) and not h.hud.art_zones.has(action):
		return
	action = action.trim_suffix("_spot")
	match panel:
		"morning_mentor":
			if action=="accept":
				write(h,Morning.candidate(s,action),"")
			return
		"morning_table":
			if action not in ["seal","label"]:
				return
		"morning_shelf":
			if action=="finish" and s.stage=="found":
				write(h,{},"morning_done","finish")
				return
			if action not in ["narrow","wide","call","turn","copy"]:
				return
		_: return
	pending_animation = action
	write(h,Morning.candidate(s,action),panel)
