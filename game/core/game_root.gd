extends Control

const Rules = preload("res://chapters/01-carrot/attempt.gd")
const Host = preload("res://platform/android_host.gd")
const Kitchen = preload("res://ui/kitchen_view.gd")
const Overlay = preload("res://ui/overlay_host.gd")
const Navigation = preload("res://core/kitchen_navigation.gd")
const ChapterSession = preload("res://core/chapter_session.gd")
var router := preload("res://core/chapter_router.gd").new()
var finale := preload("res://core/sauce_label_session.gd").new()
var shared := preload("res://chapters/02-pear/session.gd").new()
var third := preload("res://chapters/03-portion/session.gd").new()
var rules := Rules.new()
var retry_job: Callable
var failure_origin := ""
var submit_base: Dictionary
var submit_expected: Dictionary
var verifying := false
var warned := ""
var delivery_recovered := false
var delivery_point := Vector2.ZERO
var delivery_guard_until := 0
var next_system_back_ms := 0
const LocalSave = preload("res://platform/local_save.gd")

var store := LocalSave.new()
var motion := preload("res://core/motion_state.gd").new()
var room := Kitchen.new()
var hud := Overlay.new()
var board_input := preload("res://chapters/01-carrot/board_input.gd").new()
var modal := ""
var message := ""
var committed: Dictionary
var pending: Dictionary
var previous_modal := ""

func _ready() -> void:
	get_tree().quit_on_go_back = false
	room.motion = motion
	add_child(room)
	add_child(hud)
	read_start()
	resized.connect(resize)
	resize()

func current_session() -> ChapterSession:
	for session in [shared,third,finale]:
		if session.active or session.operation!="":
			return session
	return null

func read_start() -> void:
	for session in [shared,third,finale]:
		session.active = false
		session.reading = false
		session.clear_pending()
	modal = ""
	router.attach()
	var data := store.load_profile()
	if not data.is_empty() and rules.restore(data):
		var pos := Vector2(data.position[0],data.position[1])
		if not Navigation.new().clear_segment(pos,pos):
			rules = Rules.new()
			modal = "damaged"
		else:
			modal = "recovered" if store.recovered else entry_panel()
	elif store.unreadable:
		modal = "damaged"
	committed = rules.state
	sync_position()

func entry_panel() -> String:
	if rules.state.attempt_id!="":
		return "continue"
	return "tasks" if store.profile.get("start_screen")=="tasks" or rules.state.return_to=="tasks" or not rules.state.diary.is_empty() else ""

func resize() -> void:
	var info := Host.metrics(size)
	hud.position = info.area.position
	hud.scale = Vector2.ONE*info.density
	layout(info.area.size/info.density,info.font)

func layout(dp: Vector2, factor: float) -> void:
	board_input.reset()
	hud.chapter_list.cancel()
	hud.size = dp
	hud.factor = factor
	room.scale = hud.scale*dp/Kitchen.ART
	room.position = hud.position
	refresh()

func refresh() -> void:
	hud.profile = store.profile
	hud.problem = "pending" if verifying or (modal=="error" and store.unreadable) else store.problem
	if delivery_recovered:
		hud.problem = "delivery_recovered"
		hud.show_state(rules.state,"warning",false,"",false)
		return
	if store.problem.is_empty():
		warned = ""
	elif store.problem in ["archive","mirror"] and warned!=store.problem and modal not in ["submit_error","damaged","error"]:
		hud.show_state(rules.state,"warning",false,"",false)
		return
	var session := current_session()
	var data := rules.state
	if session!=null and session.active and modal!="error":
		data = session.view(self)
	hud.show_state(data,modal,motion.moving,message,store.recovered)

func sync_position() -> void:
	motion.stop()
	var session := current_session()
	var current := rules.state
	if session!=null and session.active:
		if session.reading:
			return
		current = session.rules.state
	motion.position = Vector2(current.position[0],current.position[1])
	motion.facing = current.facing

func save_first(state: Dictionary) -> bool:
	# A failed reply can follow publication. Only the exact proposed profile
	# confirms success. Never replay a command against an unexpected revision.
	var base := store.profile
	if store.save(state):
		return true
	var expected := LocalSave.Profile.with_first(base,state)
	var disk := store.load_profile()
	if store.unreadable:
		return false
	if not store.recovered and not expected.is_empty() and disk==state and store.profile==expected:
		return true
	if store.recovered or store.profile!=base:
		# The error panel must reread the profile instead of retrying a write.
		store.unreadable = true
	return false

func persist() -> void:
	if rules.state==committed:
		return
	if save_first(rules.state):
		committed = rules.state
	else:
		var candidate := rules.state
		rules.restore(committed)
		save_error(retry_first.bind(candidate))

func retry_first(candidate: Dictionary) -> void:
	if rules.restore(candidate):
		persist()
		sync_position()

func save_error(job: Callable) -> void:
	failure_origin = modal
	retry_job = job
	modal = "error"
	sync_position()

func submit_tray(cancel: bool = false) -> void:
	if modal=="":
		var candidate := Rules.new()
		if not candidate.restore(committed) or not candidate.apply("submit",committed.attempt_id,committed.revision):
			return
		pending = candidate.state
		verifying = false
		submit_base = store.profile.duplicate(true)
		submit_expected = store.candidate_one(pending)
	var disk := store.load_profile()
	var unchanged := not store.unreadable and not store.recovered and disk==committed and store.profile==submit_base
	if cancel and unchanged:
		verifying = false
		pending = {}
		modal = ""
		refresh()
		return
	if not cancel and not verifying and unchanged:
		store.save(pending)
		var mirror_issue := store.problem=="mirror"
		disk = store.load_profile()
		if mirror_issue and store.problem.is_empty():
			store.problem = "mirror"
	var confirmed := not store.unreadable and disk==pending and store.profile==submit_expected
	if confirmed and store.recovered:
		confirmed = store.repair()
	if confirmed and rules.restore(disk):
		verifying = false
		committed = rules.state
		pending = {}
		modal = ""
	else:
		verifying = store.unreadable or store.recovered or store.profile!=submit_base or disk!=committed
		modal = "submit_error"
	refresh()

func _notification(what: int) -> void:
	if not is_node_ready():
		return
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		# Collapse duplicate Android requests without delaying the on-screen arrow.
		var now := Time.get_ticks_msec()
		if now < next_system_back_ms:
			return
		next_system_back_ms = now + 100
		act("back")
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		hud.chapter_list.cancel()
		board_input.reset()
		if motion.moving:
			act("stop")
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		resize()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		act("back")
		return
	if modal in ["tasks","continue"] and hud.modal==modal:
		var choice := hud.chapter_list.read(event,hud)
		if choice!="":
			var spot: Vector2 = (event.position-hud.position)/hud.scale
			if Time.get_ticks_msec()<delivery_guard_until and spot.distance_to(delivery_point)<32:
				return
			if choice in ["reset_carrot","reset_dessert"]:
				delivery_point = spot
				delivery_guard_until = Time.get_ticks_msec()+400
			act(choice)
		return
	if hud.live and hud.modal==modal and ((rules.state.step in ["board","note"] and modal=="") or (rules.state.step=="handoff" and modal in ["","submit_error"])):
		var intent := board_input.read(event,hud,rules.state)
		if intent!="":
			act(intent)
		return
	if event is InputEventScreenTouch:
		if not event.pressed or event.canceled or event.index != 0:
			return
	elif event is InputEventMouseButton and OS.get_name()!="Android":
		if not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
			return
	else:
		return
	var point: Vector2 = (event.position-hud.position)/hud.scale
	# A second tap can land on the newly revealed diary button, including
	# after a retry in a different part of the screen.
	if Time.get_ticks_msec()<delivery_guard_until and (point.distance_to(delivery_point)<32 or modal.ends_with("_done")):
		return
	var action := hud.hit(point)
	if not hud.live and action!="" and action!="music":
		delivery_point = point
		delivery_guard_until = Time.get_ticks_msec()+400
	if action != "":
		act(action)
	elif modal=="" and hud.modal=="" and (not hud.live or rules.state.step=="kitchen"):
		var floor_point := point*Kitchen.ART/hud.size
		walk(floor_point,room.target(floor_point))

func checkpoint_position() -> Vector2:
	return Navigation.saved_position(motion.position)

func walk(point: Vector2, target: String) -> void:
	var session := current_session()
	if session!=null:
		session.walk(self,point,target)
		refresh()
		return
	if modal!="" or rules.state.step!="kitchen":
		return
	message = ""
	var previous_route := motion.route_id
	if not motion.go(point,target):
		message = "Сюда не пройти"
	if motion.route_id != previous_route:
		rules.move_to(checkpoint_position(),motion.facing)
		persist()
	refresh()

func act(action: String) -> void:
	board_input.reset()
	if hud.modal=="warning":
		if action in ["ack","back"]:
			if delivery_recovered:
				delivery_recovered = false
			else:
				warned = store.problem
			refresh()
		return
	if modal=="damaged":
		if action=="retry_read":
			read_start()
			refresh()
		elif action=="back":
			get_tree().quit()
		return
	var session := current_session()
	if session!=null:
		if modal=="error":
			session.resolve(self,action)
		else:
			session.act(self,action)
		refresh()
		return
	if modal=="error":
		if store.unreadable:
			# Publication may have succeeded. Never replay a destructive command.
			if action=="retry":
				retry_job = Callable()
				read_start()
				if store.unreadable:
					modal = "error"
				refresh()
			return
		if action in ["retry","back"]:
			var job := retry_job
			retry_job = Callable()
			modal = failure_origin
			if action=="retry" and job.is_valid():
				job.call()
			refresh()
		return
	if modal in ["exit","reset"]:
		exit_action(action)
		refresh()
		return
	if action in ["leave","reset","retry_read"]:
		return
	if modal in ["continue","tasks"]:
		list_action(action)
		refresh()
		return
	if modal=="" and rules.state.step=="intro" and action in ["exit","back"]:
		exit_action("leave")
		refresh()
		return
	# Keep the current hint under the confirmation until the player decides.
	var confirming: bool = action=="exit" or (action=="back" and rules.state.step=="kitchen")
	if not confirming:
		message = ""
	# Reading a previous result never creates a new attempt or writes a save.
	if modal=="recovered":
		if action in ["tasks","back"]:
			# Restore the confirmed primary before any chapter can start a write.
			# A failed repair needs a fresh read, never a delivery retry.
			modal = entry_panel() if store.repair() else "damaged"
			refresh()
		return
	if modal=="old_diary":
		if action=="back":
			modal = "continue"
			refresh()
		return
	if action=="diary" and modal=="" and not rules.state.diary.is_empty():
		modal = "old_diary" if rules.state.attempt_id!="" else "diary"
		refresh()
		return
	if modal=="diary":
		if action in ["tasks","back"]:
			modal = "tasks"
			refresh()
			return
		if action!="replay":
			return
		start_first(true)
		return
	elif modal=="" and rules.state.step=="complete":
		if action=="back":
			modal = "tasks"
			refresh()
		return
	if modal=="submit_error":
		if action=="retry":
			submit_tray()
		elif action in ["cancel_submit","back"]:
			submit_tray(true)
		return
	if action=="submit":
		if modal=="" and rules.state.step=="handoff":
			submit_tray()
		return
	if action=="back":
		if motion.moving:
			action = "stop"
		elif rules.state.step=="kitchen":
			action = "exit"
	if motion.moving and action=="mentor":
		walk(Vector2.ZERO,action)
		return
	if motion.moving:
		motion.stop()
		rules.move_to(checkpoint_position(),motion.facing)
	match action:
		"start":
			if rules.state.step=="intro":
				start_first()
			return
		"exit":
			previous_modal = modal
			modal = "exit"
		"mentor","colleague","table","shelf","fridge":
			walk(Vector2.ZERO,action)
			return
		"stop":
			pass
		_:
			transition(action)
	persist()
	refresh()

func transition(action: String) -> bool:
	return rules.apply(action,rules.state.attempt_id,rules.state.revision)

func _process(delta: float) -> void:
	if not motion.moving:
		return
	var arrival := motion.advance(delta)
	room.queue_redraw()
	if motion.moving:
		return
	var session := current_session()
	if session!=null:
		session.arrive(self,arrival)
	else:
		rules.move_to(checkpoint_position(),motion.facing)
		if arrival in ["mentor","colleague","shelf","fridge","table"] and not transition(arrival):
			message = "Сначала к наставнику"
		persist()
	refresh()

func enter() -> void:
	router.attach()
	board_input.reset()
	modal = ""
	previous_modal = ""
	message = ""
	sync_position()

func list_action(action: String) -> void:
	match action:
		"spoon","label","spoon_page","label_page":
			finale.choose(self,action.get_slice("_",0),action.ends_with("_page"))
		"carrot","carrot_diary","reset_carrot":
			third.choose(self,action)
		"back": get_tree().quit()
		"diary":
			if not rules.state.diary.is_empty():
				modal = "old_diary" if rules.state.attempt_id!="" else "diary"
		"dessert","dessert_page","reset_dessert":
			shared.choose(self,action)
		"continue":
			if rules.state.attempt_id!="":
				if store.select_chapter(LocalSave.Profile.FIRST):
					enter()
				else:
					save_error(list_action.bind(action))
		"start","replay":
			if rules.state.attempt_id=="":
				start_first(action=="replay")
		"exit":
			if rules.state.attempt_id!="":
				previous_modal = modal
				modal = "reset"

func start_first(assigned := false) -> void:
	var next := Rules.new()
	if not next.restore(committed):
		return
	next.new_attempt()
	if assigned:
		next.begin_first(true)
	next.state.position = [194.0,697.0]
	store.operation = "start"
	var saved := save_first(next.state)
	store.operation = ""
	if saved:
		rules = next
		committed = rules.state
		enter()
	else:
		save_error(start_first.bind(assigned))
	refresh()

func exit_action(action: String) -> void:
	if action in ["back","stay"]:
		if modal=="reset" and previous_modal!="continue":
			modal = "exit"
		else:
			modal = previous_modal
			previous_modal = ""
	elif action=="reset" and modal=="exit":
		modal = "reset"
	elif action=="leave":
		var reset := modal=="reset"
		store.operation = "reset" if reset else "leave"
		var next := Rules.new()
		next.restore(committed)
		if reset or next.state.step=="intro":
			next.abandon(true)
		var saved := save_first(next.state)
		store.operation = ""
		if not saved:
			save_error(exit_action.bind(action))
			return
		rules = next
		committed = rules.state
		enter()
		modal = entry_panel()
